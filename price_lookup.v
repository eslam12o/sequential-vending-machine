// Maps the 2-bit item selection to that item's price in credit units.
// Prices are parameters so a different product mix needs no logic changes.
module price_lookup #(
    parameter [2:0] PRICE0 = 3'd1,
    parameter [2:0] PRICE1 = 3'd2,
    parameter [2:0] PRICE2 = 3'd3,
    parameter [2:0] PRICE3 = 3'd4
) (
    input  wire [1:0] sel,
    output reg  [2:0] price
);
    always @* begin
        case (sel)
            2'd0:    price = PRICE0;
            2'd1:    price = PRICE1;
            2'd2:    price = PRICE2;
            default: price = PRICE3;
        endcase
    end
endmodule
