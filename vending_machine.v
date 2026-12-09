// Sequential vending machine controller.
//
// A synchronous Moore FSM (IDLE -> READY -> DISPENSE) coordinates three
// datapath blocks:
//   * credit_counter - 3-bit register/counter holding the coin balance
//   * price_lookup   - maps the latched item selection to its price
//   * comparator     - balance >= price decides the READY state
//
// Coins (+1 / +2) accumulate while IDLE or READY. Once the balance covers
// the selected item's price the machine is READY; pressing buy dispenses
// for exactly one clock cycle (disp + lock asserted, inputs ignored) and
// deducts the price, keeping any leftover credit for the next purchase.
// clr cancels and refunds (clears) the balance unless a vend is in flight.
module vending_machine (
    input  wire       clk,
    input  wire       rst,       // synchronous reset, active high
    input  wire       coin1,     // +1 credit pulse
    input  wire       coin2,     // +2 credit pulse
    input  wire [1:0] sel,       // item selection (4 items)
    input  wire       buy,       // vend request (honoured in READY)
    input  wire       clr,       // cancel / refund
    output wire       disp,      // item release pulse (1 cycle)
    output wire       lock,      // busy: inputs locked out while dispensing
    output wire [2:0] balance,   // current credit, 0-7
    output wire [1:0] state      // FSM state, for display/debug
);
    localparam [1:0] IDLE     = 2'b00,
                     READY    = 2'b01,
                     DISPENSE = 2'b10;

    reg [1:0] state_r;
    reg [1:0] sel_latched;       // selection register: frozen during DISPENSE

    wire [2:0] price;
    price_lookup u_price (
        .sel   (sel_latched),
        .price (price)
    );

    // Coin handling: both coin lines in one cycle add up (+3).
    wire [1:0] coin_value = {1'b0, coin1} + {coin2, 1'b0};
    wire       accept_coin = (state_r != DISPENSE) && !clr && (coin_value != 2'd0);

    credit_counter u_credit (
        .clk     (clk),
        .rst     (rst),
        .clear   (clr && state_r != DISPENSE),
        .deduct  (state_r == DISPENSE),
        .price   (price),
        .add_en  (accept_coin),
        .add_amt (coin_value),
        .balance (balance)
    );

    // Balance after this cycle's coin (saturating, mirrors credit_counter),
    // so READY is entered on the same edge the covering coin lands.
    wire [3:0] balance_next_raw = {1'b0, balance}
                                + (accept_coin ? {2'b00, coin_value} : 4'd0);
    wire [2:0] balance_next = (balance_next_raw > 4'd7) ? 3'd7
                                                        : balance_next_raw[2:0];
    // Price of the item being selected right now (selection latches this edge).
    wire [2:0] price_now;
    price_lookup u_price_now (
        .sel   (sel),
        .price (price_now)
    );
    wire can_afford = (balance_next >= price_now);

    always @(posedge clk) begin
        if (rst) begin
            state_r     <= IDLE;
            sel_latched <= 2'd0;
        end else begin
            // Latch the selection whenever the machine is not dispensing,
            // so releasing the selector mid-vend cannot change the item.
            if (state_r != DISPENSE)
                sel_latched <= sel;

            case (state_r)
                IDLE: begin
                    if (!clr && can_afford)
                        state_r <= READY;
                end
                READY: begin
                    if (clr)
                        state_r <= IDLE;
                    else if (buy)
                        state_r <= DISPENSE;
                    else if (!can_afford)
                        state_r <= IDLE;   // selection changed to a pricier item
                end
                DISPENSE: state_r <= IDLE;
                default:  state_r <= IDLE;
            endcase
        end
    end

    assign disp  = (state_r == DISPENSE);
    assign lock  = (state_r == DISPENSE);
    assign state = state_r;
endmodule
