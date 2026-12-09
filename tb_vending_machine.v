`timescale 1ns / 1ps
// Self-checking testbench for vending_machine.
// Prices: item0=1, item1=2, item2=3, item3=4 credit units.
module tb_vending_machine;
    reg        clk = 0, rst = 0, coin1 = 0, coin2 = 0, buy = 0, clr = 0;
    reg  [1:0] sel = 0;
    wire       disp, lock;
    wire [2:0] balance;
    wire [1:0] state;

    localparam [1:0] IDLE = 2'b00, READY = 2'b01, DISPENSE = 2'b10;
    integer errors = 0;

    vending_machine dut (
        .clk(clk), .rst(rst), .coin1(coin1), .coin2(coin2), .sel(sel),
        .buy(buy), .clr(clr), .disp(disp), .lock(lock),
        .balance(balance), .state(state)
    );

    always #5 clk = ~clk;

    // Advance one clock cycle (inputs are set before calling), then settle.
    task step;
        begin
            @(posedge clk); #1;
            coin1 = 0; coin2 = 0; buy = 0; clr = 0;
        end
    endtask

    task check(input [2:0] exp_balance, input [1:0] exp_state,
               input exp_disp, input [255:0] label);
        begin
            if (balance !== exp_balance || state !== exp_state ||
                disp !== exp_disp || lock !== exp_disp) begin
                errors = errors + 1;
                $display("FAIL %0s: balance=%0d (exp %0d) state=%b (exp %b) disp=%b lock=%b (exp %b)",
                         label, balance, exp_balance, state, exp_state,
                         disp, lock, exp_disp);
            end else begin
                $display("ok   %0s: balance=%0d state=%b disp=%b",
                         label, balance, state, disp);
            end
        end
    endtask

    initial begin
        // Reset
        rst = 1; step; check(0, IDLE, 0, "reset");
        rst = 0;

        // Item 3 costs 4: accumulate 2 + 1, buy too early, then top up.
        sel = 3;
        coin2 = 1; step; check(2, IDLE, 0, "coin2 -> 2");
        coin1 = 1; step; check(3, IDLE, 0, "coin1 -> 3");
        buy = 1;   step; check(3, IDLE, 0, "buy ignored while IDLE");
        coin1 = 1; step; check(4, READY, 0, "coin1 -> 4, READY");

        // Dispense: one cycle, coin + cancel during DISPENSE are locked out.
        buy = 1;   step; check(4, DISPENSE, 1, "buy -> DISPENSE");
        coin2 = 1; clr = 1; step; check(0, IDLE, 0, "price deducted, inputs locked out");

        // Both coins at once (+3) for item 0 (price 1): change is kept.
        sel = 0;
        coin1 = 1; coin2 = 1; step; check(3, READY, 0, "coin1+coin2 -> 3, READY");
        buy = 1;   step; check(3, DISPENSE, 1, "buy item0");
        step;            check(2, IDLE, 0, "leftover credit kept");
        sel = 3;   step; check(2, IDLE, 0, "cannot afford item3");
        clr = 1;   step; check(0, IDLE, 0, "cancel refunds balance");

        // Balance saturates at 7 instead of wrapping.
        coin2 = 1; step; check(2, IDLE, 0, "sat: 2");
        coin2 = 1; step; check(4, READY, 0, "sat: 4 READY");
        coin2 = 1; step; check(6, READY, 0, "sat: 6");
        coin2 = 1; step; check(7, READY, 0, "sat: capped at 7");
        clr = 1;   step; check(0, IDLE, 0, "cancel from READY");

        // Changing selection to a pricier item drops READY back to IDLE.
        sel = 0;
        coin2 = 1; step; check(2, READY, 0, "afford item0");
        sel = 3;   step; check(2, IDLE, 0, "pricier item -> IDLE");
        sel = 1;   step; check(2, READY, 0, "affordable item -> READY");
        buy = 1;   step; check(2, DISPENSE, 1, "buy item1");
        step;            check(0, IDLE, 0, "exact price deducted");

        if (errors == 0) $display("PASS: all vending machine checks passed");
        else             $display("FAIL: %0d check(s) failed", errors);
        $finish;
    end
endmodule
