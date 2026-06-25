// ============================================================
//  File    : sqrt_16bit_tb_coverage.sv
//  Project : 16-bit Binary Square Rooter – Coverage Testbench
//  Course  : EEE468 – VLSI Laboratory, BUET
//  Group   : Section G2, Group 08
// ------------------------------------------------------------
//  Description:
//    Standalone functional-coverage testbench.
//    Uses cyclic randomisation (randc) to ensure unique
//    stimulus across transactions.  Drives until all defined
//    coverage bins are hit (or a max transaction count is
//    reached) and then prints a final coverage report.
//
//    Coverage groups:
//      cg_input   – magnitude-based bins + hardware fault
//                   patterns (walk-1, walk-0, checkerboard)
//      cg_output  – output value bins
//      cg_cross   – valid input/output combinations with
//                   ignore bins for mathematically impossible
//                   states
// ============================================================

`timescale 1ns/1ps

module sqrt_16bit_tb_coverage;

    // --------------------------------------------------------
    // DUT ports
    // --------------------------------------------------------
    reg        clk;
    reg        rst_n;
    reg [15:0] din;
    wire [7:0] dout;

    reg [15:0] prev_din;
    integer    expected;
    integer    error_count;

    // Maximum transactions to run before stopping
    parameter MAX_TRANS = 10000;

    // --------------------------------------------------------
    // DUT
    // --------------------------------------------------------
    sqrt_16bit DUT (
        .clk   (clk),
        .rst_n (rst_n),
        .din   (din),
        .dout  (dout)
    );

    // --------------------------------------------------------
    // Clock – 100 MHz
    // --------------------------------------------------------
    initial clk = 0;
    always  #5 clk = ~clk;

    // --------------------------------------------------------
    // Cyclic random generator class (no repeat until exhausted)
    // --------------------------------------------------------
    class CyclicGen;
        randc bit [15:0] val;
    endclass

    CyclicGen gen;

    // --------------------------------------------------------
    // Input coverage group – magnitude + fault patterns
    // --------------------------------------------------------
    covergroup cg_input;
        option.per_instance = 1;
        cp_in : coverpoint prev_din {
            // Magnitude-based bins
            bins zero      = {16'h0000};
            bins max_val   = {16'hFFFF};
            bins nibble_1  = {[16'h0001 : 16'h000F]};
            bins nibble_2  = {[16'h0010 : 16'h00FF]};
            bins nibble_3  = {[16'h0100 : 16'h0FFF]};
            bins nibble_4  = {[16'h1000 : 16'hFFFE]};

            // Hardware fault-pattern bins
            bins checkerboard = {16'hAAAA, 16'h5555};
            bins walk_1[]     = {16'h0001, 16'h0002, 16'h0004, 16'h0008,
                                 16'h0010, 16'h0020, 16'h0040, 16'h0080,
                                 16'h0100, 16'h0200, 16'h0400, 16'h0800,
                                 16'h1000, 16'h2000, 16'h4000, 16'h8000};
            bins walk_0[]     = {16'hFFFE, 16'hFFFD, 16'hFFFB, 16'hFFF7,
                                 16'hFFEF, 16'hFFDF, 16'hFFBF, 16'hFF7F,
                                 16'hFEFF, 16'hFDFF, 16'hFBFF, 16'hF7FF,
                                 16'hEFFF, 16'hDFFF, 16'hBFFF, 16'h7FFF};
            bins others       = default;
        }
    endgroup

    // --------------------------------------------------------
    // Output coverage group
    // --------------------------------------------------------
    covergroup cg_output;
        option.per_instance = 1;
        cp_out : coverpoint dout {
            bins zero        = {8'h00};
            bins small_vals  = {[8'h01 : 8'h0F]};
            bins mid_vals    = {[8'h10 : 8'h7F]};
            bins large_vals  = {[8'h80 : 8'hFE]};
            bins max_val     = {8'hFF};
        }
    endgroup

    // --------------------------------------------------------
    // Cross coverage group (with impossible-state ignore bins)
    // --------------------------------------------------------
    covergroup cg_cross;
        option.per_instance = 1;
        din_cp  : coverpoint prev_din {
            bins zero  = {0};
            bins other = {[1 : 65535]};
        }
        dout_cp : coverpoint dout {
            bins zero  = {0};
            bins other = {[1 : 255]};
        }
        in_out_cross : cross din_cp, dout_cp {
            ignore_bins impossible_1 =
                binsof(din_cp.zero) && binsof(dout_cp.other);
            ignore_bins impossible_2 =
                binsof(din_cp.other) && binsof(dout_cp.zero);
        }
    endgroup

    // Instantiate covergroups
    cg_input  cgi  = new();
    cg_output cgo  = new();
    cg_cross  cgx  = new();

    // --------------------------------------------------------
    // Helper: print verification report
    // --------------------------------------------------------
    task print_report;
        input integer total_sent;
        input integer unique_cnt;
        begin
            $display("=========================================");
            $display("  SQUARE ROOT VERIFICATION REPORT");
            $display("=========================================");
            $display("[TEST METRICS]");
            $display("  Total Transactions Sent : %0d",  total_sent);
            $display("  Unique Inputs Tested    : %0d / 65536 (%0.2f%%)",
                      unique_cnt,
                      100.0 * real'(unique_cnt) / 65536.0);
            $display("  Total Logic Mismatches  : %0d",  error_count);
            $display("  Status                  : %s",
                      (error_count == 0) ? "PASSED [NO ERRORS]"
                                         : "FAILED");
            $display("");
            $display("[FUNCTIONAL COVERAGE]");
            $display("  Input  Value Coverage : %0.2f%%",
                      cgi.get_inst_coverage());
            $display("  Output Value Coverage : %0.2f%%",
                      cgo.get_inst_coverage());
            $display("  Cross (In x Out) Cov  : %0.2f%%",
                      cgx.get_inst_coverage());
            $display("=========================================");
        end
    endtask

    // --------------------------------------------------------
    // Stimulus + verification
    // --------------------------------------------------------
    integer trans_count;
    integer unique_seen [bit [15:0]];

    initial begin
        // Initialise
        error_count  = 0;
        trans_count  = 0;
        rst_n        = 0;
        din          = 16'h0000;
        prev_din     = 16'h0000;
        gen          = new();

        // Reset
        repeat(3) @(posedge clk);
        rst_n = 1;
        @(posedge clk);

        // Main stimulus loop
        while (trans_count < MAX_TRANS) begin
            // Drive next unique-random value
            if (!gen.randomize())
                $fatal(1, "Randomisation failed at trans %0d", trans_count);

            din = gen.val;
            @(posedge clk);
            #1;

            // Sample coverage (prev_din is the value just processed)
            unique_seen[prev_din] = 1;
            cgi.sample();
            cgo.sample();
            cgx.sample();

            // Check against golden reference
            expected = $rtoi($sqrt(real'(prev_din)));
            if (dout !== expected[7:0]) begin
                $display("[FAIL] Input=%0d | Exp=%0d | Got=%0d",
                          prev_din, expected, dout);
                error_count++;
            end

            prev_din    = din;
            trans_count = trans_count + 1;

            // Early-exit once all bins reach 100 %
            if (cgi.get_inst_coverage() == 100.0 &&
                cgo.get_inst_coverage() == 100.0 &&
                cgx.get_inst_coverage() == 100.0) begin
                $display("[COV] 100%% coverage reached after %0d transactions.",
                          trans_count);
                disable fork;
                break;
            end
        end

        print_report(trans_count, unique_seen.size());
        $finish;
    end

    // --------------------------------------------------------
    // Waveform dump
    // --------------------------------------------------------
    initial begin
        $dumpfile("sqrt_wave_coverage.vcd");
        $dumpvars(0, sqrt_16bit_tb_coverage);
    end

endmodule
