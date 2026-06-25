// ============================================================
//  File    : sqrt_16bit_tb_layered.sv
//  Project : 16-bit Binary Square Rooter – Layered SV Testbench
//  Course  : EEE468 – VLSI Laboratory, BUET
//  Group   : Section G2, Group 08
// ------------------------------------------------------------
//  Description:
//    A complete, self-contained layered SystemVerilog
//    verification environment containing:
//
//      • sqrt_if          – clocked interface with driver and
//                           monitor clocking blocks
//      • transaction      – randomised stimulus/response packet
//      • generator        – produces randomised transactions
//      • driver           – pushes stimulus through the interface
//      • monitor          – observes and captures DUT output
//      • scoreboard       – self-checking golden reference
//      • functional_cov   – covergroups (input/output/cross)
//      • environment      – wires all components together
//      • test (top-level) – sets transaction count and starts run
//      • testbench        – instantiates DUT and test
//
//  To run (Cadence Xcelium example):
//    xrun -sv sqrt_16bit.v sqrt_16bit_tb_layered.sv \
//         -access +r -timescale 1ns/1ps
//
//  To run (ModelSim/Questa example):
//    vlog -sv sqrt_16bit.v sqrt_16bit_tb_layered.sv
//    vsim -c testbench -do "run -all; quit"
// ============================================================

`timescale 1ns/1ps

// ============================================================
//  Interface
// ============================================================
interface sqrt_if (input logic clk);
    logic [15:0] din;
    logic [ 7:0] dout;
    logic        rst_n;

    // Driver clocking block (outputs from TB perspective)
    clocking drv_cb @(posedge clk);
        default input #1 output #1;
        output din, rst_n;
        input  dout;
    endclocking

    // Monitor clocking block (purely observes)
    clocking mon_cb @(posedge clk);
        default input #1 output #1;
        input din, dout;
    endclocking
endinterface

// ============================================================
//  Transaction
// ============================================================
class transaction;
    rand bit [15:0] din;
    bit      [ 7:0] dout;

    constraint c_full_range {
        din inside {[16'h0000 : 16'hFFFF]};
    }
endclass

// ============================================================
//  Generator  – produces N randomised transactions
// ============================================================
class generator;
    transaction   trans;
    mailbox #(transaction) gen2driv;
    int repeat_count;

    function new(mailbox #(transaction) gen2driv);
        this.gen2driv = gen2driv;
    endfunction

    task main();
        repeat (repeat_count) begin
            trans = new();
            if (!trans.randomize())
                $fatal(1, "[GEN] Randomisation failed");
            gen2driv.put(trans);
        end
    endtask
endclass

// ============================================================
//  Driver  – drives stimulus onto the interface
// ============================================================
class driver;
    virtual sqrt_if        vif;
    mailbox #(transaction) gen2driv;

    function new(virtual sqrt_if vif, mailbox #(transaction) gen2driv);
        this.vif      = vif;
        this.gen2driv = gen2driv;
    endfunction

    task main();
        transaction trans;
        // Issue reset
        vif.drv_cb.rst_n <= 1'b0;
        vif.drv_cb.din   <= 16'h0000;
        repeat(3) @(vif.drv_cb);
        vif.drv_cb.rst_n <= 1'b1;
        @(vif.drv_cb);

        forever begin
            gen2driv.get(trans);
            @(vif.drv_cb);
            vif.drv_cb.din <= trans.din;
        end
    endtask
endclass

// ============================================================
//  Monitor  – observes the interface and forwards to scoreboard
// ============================================================
class monitor;
    virtual sqrt_if        vif;
    mailbox #(transaction) mon2scb;

    function new(virtual sqrt_if vif, mailbox #(transaction) mon2scb);
        this.vif     = vif;
        this.mon2scb = mon2scb;
    endfunction

    task main();
        transaction  trans;
        logic [15:0] prev_din;
        bit          valid_data = 0;

        forever begin
            @(vif.mon_cb);
            if (valid_data) begin
                trans      = new();
                trans.din  = prev_din;
                trans.dout = vif.mon_cb.dout;
                mon2scb.put(trans);
            end
            prev_din   = vif.mon_cb.din;
            valid_data = 1;
        end
    endtask
endclass

// ============================================================
//  Functional Coverage
// ============================================================
class functional_cov;
    transaction trans;

    // --- Input coverage ---
    covergroup cg_input;
        option.per_instance = 1;
        cp_in : coverpoint trans.din {
            bins zero          = {16'h0000};
            bins small_nums    = {[16'h0001 : 16'h00FF]};
            bins mid_nums      = {[16'h0100 : 16'h7FFF]};
            bins large_nums    = {[16'h8000 : 16'hFFFE]};
            bins max_val       = {16'hFFFF};
            bins checkerboard  = {16'hAAAA, 16'h5555};
            bins walk_1[]      = {16'h0001, 16'h0002, 16'h0004, 16'h0008,
                                  16'h0010, 16'h0020, 16'h0040, 16'h0080,
                                  16'h0100, 16'h0200, 16'h0400, 16'h0800,
                                  16'h1000, 16'h2000, 16'h4000, 16'h8000};
            bins walk_0[]      = {16'hFFFE, 16'hFFFD, 16'hFFFB, 16'hFFF7,
                                  16'hFFEF, 16'hFFDF, 16'hFFBF, 16'hFF7F,
                                  16'hFEFF, 16'hFDFF, 16'hFBFF, 16'hF7FF,
                                  16'hEFFF, 16'hDFFF, 16'hBFFF, 16'h7FFF};
            bins others        = default;
        }
    endgroup

    // --- Output coverage ---
    covergroup cg_output;
        option.per_instance = 1;
        cp_out : coverpoint trans.dout {
            bins zero        = {8'h00};
            bins small_vals  = {[8'h01 : 8'h0F]};
            bins mid_vals    = {[8'h10 : 8'h7F]};
            bins large_vals  = {[8'h80 : 8'hFE]};
            bins max_val     = {8'hFF};
        }
    endgroup

    // --- Cross coverage (with ignore bins for impossibles) ---
    covergroup cg_cross;
        option.per_instance = 1;
        din_cp  : coverpoint trans.din  { bins zero = {0}; bins other = {[1:65535]}; }
        dout_cp : coverpoint trans.dout { bins zero = {0}; bins other = {[1:255]};   }
        in_out_cross : cross din_cp, dout_cp {
            // sqrt(0) cannot be > 0
            ignore_bins impossible_1 = binsof(din_cp.zero)  && binsof(dout_cp.other);
            // sqrt(x>0) cannot be 0
            ignore_bins impossible_2 = binsof(din_cp.other) && binsof(dout_cp.zero);
        }
    endgroup

    function new();
        cg_input  = new();
        cg_output = new();
        cg_cross  = new();
    endfunction

    function void sample(transaction t);
        this.trans = t;
        cg_input.sample();
        cg_output.sample();
        cg_cross.sample();
    endfunction

    function void report();
        $display("[COV] Input  coverage : %0.2f%%", cg_input.get_inst_coverage());
        $display("[COV] Output coverage : %0.2f%%", cg_output.get_inst_coverage());
        $display("[COV] Cross  coverage : %0.2f%%", cg_cross.get_inst_coverage());
    endfunction
endclass

// ============================================================
//  Scoreboard  – self-checking golden reference
// ============================================================
class scoreboard;
    mailbox #(transaction) mon2scb;
    int error_count          = 0;
    int transactions_verified = 0;
    functional_cov fcov;

    function new(mailbox #(transaction) mon2scb);
        this.mon2scb = mon2scb;
        fcov         = new();
    endfunction

    task main();
        transaction trans;
        int         expected;
        forever begin
            mon2scb.get(trans);
            expected = $rtoi($sqrt(real'(trans.din)));

            fcov.sample(trans);

            if (trans.dout !== expected[7:0]) begin
                $error("[FAIL] Input=%0d | Exp=%0d | Got=%0d",
                        trans.din, expected, trans.dout);
                error_count++;
            end
            else begin
                $display("[PASS] Input=%0d | Exp=%0d | Got=%0d",
                          trans.din, expected, trans.dout);
            end
            transactions_verified++;
        end
    endtask

    function void report();
        $display("-------------------------------------------");
        $display("[SCB] Transactions verified : %0d",
                  transactions_verified);
        $display("[SCB] Errors                : %0d", error_count);
        fcov.report();
        if (error_count == 0)
            $display("[SCB] STATUS : PASSED – No logic mismatches.");
        else
            $display("[SCB] STATUS : FAILED – %0d mismatch(es).", error_count);
        $display("-------------------------------------------");
    endfunction
endclass

// ============================================================
//  Environment  – wires generator → driver → DUT → monitor → scoreboard
// ============================================================
class environment;
    mailbox #(transaction) gen2driv;
    mailbox #(transaction) mon2scb;
    generator  gen;
    driver     drv;
    monitor    mon;
    scoreboard scb;
    virtual sqrt_if vif;

    function new(virtual sqrt_if vif);
        this.vif  = vif;
        gen2driv  = new();
        mon2scb   = new();
        gen       = new(gen2driv);
        drv       = new(vif, gen2driv);
        mon       = new(vif, mon2scb);
        scb       = new(mon2scb);
    endfunction

    task main(int count);
        gen.repeat_count = count;
        fork
            gen.main();
            drv.main();
            mon.main();
            scb.main();
        join_any

        // Wait until scoreboard has verified all expected transactions
        wait (scb.transactions_verified == count);

        $display("-------------------------------------------");
        $display("[ENV] All %0d tests completed.", count);
        scb.report();
        $finish;
    endtask
endclass

// ============================================================
//  Top-level test
// ============================================================
program test #(parameter COUNT = 100) (sqrt_if intf);
    environment env;

    initial begin
        env = new(intf);
        env.main(COUNT);
    end
endprogram

// ============================================================
//  Testbench module – clock, DUT, test program
// ============================================================
module testbench;
    // Clock
    bit clk;
    initial        clk = 0;
    always #5 clk = ~clk;   // 100 MHz

    // Interface
    sqrt_if intf (.clk(clk));

    // DUT
    sqrt_16bit DUT (
        .clk   (intf.clk),
        .rst_n (intf.rst_n),
        .din   (intf.din),
        .dout  (intf.dout)
    );

    // Test – change COUNT to run more/fewer transactions
    test #(.COUNT(100)) t1 (intf);

    // Waveform dump
    initial begin
        $dumpfile("sqrt_wave_layered.vcd");
        $dumpvars(0, testbench);
    end
endmodule
