// ============================================================
//  Module  : sqrt_16bit
//  Project : 16-bit Binary Square Rooter
//  Course  : EEE468 – VLSI Laboratory, BUET
//  Group   : Section G2, Group 08
// ------------------------------------------------------------
//  Description:
//    Computes the integer square root of a 16-bit unsigned
//    input using the shift-and-subtract (digit-by-digit)
//    algorithm — analogous to binary long division.
//
//    Algorithm registers:
//      op  – remainder (starts as the input N)
//      res – partial result accumulator
//      one – sliding bit-mask tracker (starts at 2^14)
//
//    At each of the 8 iterations:
//      T = res + one
//      if op >= T  →  op = op - T;  res = (res >> 1) + one
//      else        →  res = res >> 1
//      one = one >> 2
//
//    The lower 8 bits of res after 8 iterations give ⌊√N⌋.
//
//  I/O:
//    clk   – rising-edge clock
//    rst_n – active-low synchronous reset
//    din   – 16-bit unsigned input  (range 0 … 65535)
//    dout  –  8-bit unsigned output (range 0 … 255)
//
//  Timing: result is available 1 clock cycle after din.
// ============================================================

module sqrt_16bit (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [15:0] din,
    output reg  [ 7:0] dout
);

    // Internal working registers (16-bit wide to avoid overflow
    // when computing res + one during intermediate iterations)
    reg [15:0] res;
    reg [15:0] op;
    reg [15:0] one;

    integer i;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            dout <= 8'b0;
        end
        else begin
            // ---- Initialise ----
            op  = din;
            res = 16'd0;
            one = 16'h4000;   // 2^14 = 16384

            // ---- 8 shift-and-subtract iterations ----
            for (i = 0; i < 8; i = i + 1) begin
                if (op >= (res + one)) begin
                    op  = op  - (res + one);
                    res = (res >> 1) + one;
                end
                else begin
                    res = res >> 1;
                end
                one = one >> 2;
            end

            // ---- Capture lower 8 bits as the result ----
            dout <= res[7:0];
        end
    end

endmodule
