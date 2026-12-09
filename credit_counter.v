// 3-bit synchronous credit counter (balance 0-7).
//
// Adds coin value, deducts an item price, or clears, on the rising clock
// edge. Priority: reset > clear > deduct > add. The balance saturates at 7
// instead of wrapping, so overpaying can never erase a customer's credit.
module credit_counter (
    input  wire       clk,
    input  wire       rst,        // synchronous, active high
    input  wire       clear,      // cancel / refund: balance := 0
    input  wire       deduct,     // vend complete: balance := balance - price
    input  wire [2:0] price,      // amount to deduct
    input  wire       add_en,     // a coin was accepted this cycle
    input  wire [1:0] add_amt,    // coin value (1, 2, or 3 if both coins)
    output reg  [2:0] balance
);
    wire [3:0] sum = {1'b0, balance} + {2'b00, add_amt};

    always @(posedge clk) begin
        if (rst || clear)
            balance <= 3'd0;
        else if (deduct)
            balance <= balance - price;
        else if (add_en)
            balance <= (sum > 4'd7) ? 3'd7 : sum[2:0];
    end
endmodule
