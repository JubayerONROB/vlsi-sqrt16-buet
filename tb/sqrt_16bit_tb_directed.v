// ============================================================
//  Module  : sqrt_16bit_tb_directed
//  Project : 16-bit Binary Square Rooter – Directed Testbench
//  Course  : EEE468 – VLSI Laboratory, BUET
//  Group   : Section G2, Group 08
// ------------------------------------------------------------
//  Description:
//    Directed testbench that drives corner cases and a set of
//    representative values to the sqrt_16bit DUT.  The golden
//    reference is computed with $rtoi($sqrt(...)) so results
//    are compared automatically and a PASS / FAIL status is
//    printed for every vector.
//
//    Test groups:
//      1. Corner cases  : 0, 1, max (65535)
//      2. Perfect squares
//      3. Representative mid-range values
//      4. Randomised subset (100 values, seeded)
// ============================================================

`timescale 1ns/1ps

module sqrt_16bit_tb_directed;

    // --------------------------------------------------------
    // Signals
    // --------------------------------------------------------
    reg        clk;
    reg        rst_n;
    reg [15:0] din;
    wire [7:0] dout;

    // Verification helpers
    integer    i;
    integer    expected_root;
    integer    error_count;
    reg [7:0]  expected;

    // --------------------------------------------------------
    // DUT instantiation
    // --------------------------------------------------------
    sqrt_16bit DUT (
        .clk   (clk),
        .rst_n (rst_n),
        .din   (din),
        .dout  (dout)
    );

    // --------------------------------------------------------
    // Clock – 100 MHz  (period = 10 ns)
    // --------------------------------------------------------
    initial clk = 0;
    always #5 clk = ~clk;

    // --------------------------------------------------------
    // Task: drive one input and check the output
    // --------------------------------------------------------
    task check_sqrt;
        input [15:0] value_in;
        begin
            din = value_in;
            @(posedge clk);
            #1;   // slight delay for register to update
            expected = $rtoi($sqrt(real'(value_in)));

            if (dout !== expected) begin
                $display("  [FAIL]  INPUT=%0d | EXP=%0d | GOT=%0d",
                          value_in, expected, dout);
                error_count = error_count + 1;
            end
            else begin
                $display("  [PASS]  INPUT=%0d | EXP=%0d | GOT=%0d",
                          value_in, expected, dout);
            end
        end
    endtask

    // --------------------------------------------------------
    // Stimulus
    // --------------------------------------------------------
    initial begin
        // Initialise
        error_count = 0;
        rst_n       = 0;
        din         = 16'h0000;

        // Apply reset for 3 cycles
        repeat(3) @(posedge clk);
        rst_n = 1;
        @(posedge clk);

        $display("--------------------------------------------------");
        $display("   Starting 16-bit Square Root Directed Test");
        $display("   INPUT  | EXP | GOT | STATUS");
        $display("--------------------------------------------------");

        // ---- 1. Corner cases ----
        $display("-- Corner Cases --");
        check_sqrt(16'd0);       // sqrt(0)   = 0
        check_sqrt(16'd1);       // sqrt(1)   = 1
        check_sqrt(16'd2);       // sqrt(2)   = 1
        check_sqrt(16'd3);       // sqrt(3)   = 1
        check_sqrt(16'd4);       // sqrt(4)   = 2
        check_sqrt(16'd65535);   // max input, sqrt ≈ 255.99 → 255
        check_sqrt(16'd65025);   // 255^2     = 65025 → sqrt = 255

        // ---- 2. Perfect squares ----
        $display("-- Perfect Squares --");
        check_sqrt(16'd0);       // 0^2
        check_sqrt(16'd1);       // 1^2
        check_sqrt(16'd4);       // 2^2
        check_sqrt(16'd9);       // 3^2
        check_sqrt(16'd16);      // 4^2
        check_sqrt(16'd25);      // 5^2
        check_sqrt(16'd36);      // 6^2
        check_sqrt(16'd49);      // 7^2
        check_sqrt(16'd64);      // 8^2
        check_sqrt(16'd81);      // 9^2
        check_sqrt(16'd100);     // 10^2
        check_sqrt(16'd121);     // 11^2
        check_sqrt(16'd144);     // 12^2
        check_sqrt(16'd225);     // 15^2
        check_sqrt(16'd256);     // 16^2
        check_sqrt(16'd1024);    // 32^2
        check_sqrt(16'd4096);    // 64^2
        check_sqrt(16'd16384);   // 128^2
        check_sqrt(16'd40000);   // 200^2
        check_sqrt(16'd65025);   // 255^2

        // ---- 3. Representative mid-range ----
        $display("-- Representative Mid-Range Values --");
        check_sqrt(16'd150);     // worked example from report → 12
        check_sqrt(16'd200);
        check_sqrt(16'd500);
        check_sqrt(16'd1000);
        check_sqrt(16'd5000);
        check_sqrt(16'd10000);
        check_sqrt(16'd20000);
        check_sqrt(16'd30000);
        check_sqrt(16'd50000);
        check_sqrt(16'd60000);
        check_sqrt(16'h9FB7);    // waveform example → 0xCA = 202

        // ---- 4. Alternating-bit patterns (stuck-at stress) ----
        $display("-- Bit-Pattern Corner Cases --");
        check_sqrt(16'hAAAA);    // alternating 1010…
        check_sqrt(16'h5555);    // alternating 0101…
        check_sqrt(16'h0F0F);
        check_sqrt(16'hFF00);
        check_sqrt(16'h00FF);
        check_sqrt(16'h8000);    // MSB only
        check_sqrt(16'h0001);    // LSB only

        // ---- 5. Randomised subset (fixed seed) ----
        $display("-- Randomised Vectors (seeded) --");
        $srandom(32'hDEAD_BEEF);
        for (i = 0; i < 100; i = i + 1) begin
            check_sqrt($urandom_range(0, 65535));
        end

        // ---- Final report ----
        $display("--------------------------------------------------");
        if (error_count == 0)
            $display("  TEST PASSED: All cases correct.");
        else
            $display("  TEST FAILED: %0d error(s) found.", error_count);
        $display("--------------------------------------------------");
        $finish;
    end

    // --------------------------------------------------------
    // Waveform dump
    // --------------------------------------------------------
    initial begin
        $dumpfile("sqrt_wave_directed.vcd");
        $dumpvars(0, sqrt_16bit_tb_directed);
    end

endmodule
