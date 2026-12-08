`include "defines.svh"

module divider #(
    parameter TEMP_CNT_W = 17, //width of temp_cnt input
    parameter GATE_VAL   = 32768, //value of gate_width
    parameter GATE_W     = 16, //width of gate_width input
    parameter RATIO_W    = 20, //width of ratio output (Q4.16)
    parameter FRAC_BITS  = 16 //fractional bits in Q format (default 16)
)
(
    input wire clk,
    input wire rst_n,
    input wire start, //start computation (pulse)
    input wire [TEMP_CNT_W-1:0] temp_cnt, //numerator
    input wire [GATE_W-1:0] gate_width, //denominator
    output reg [RATIO_W-1:0] ratio, //Q4.16 output
    output reg done //high for 1 cycle when ratio is ready
);

    `ifdef DEBUG
        initial begin
            `ifdef FIXED_GATE_VAL
                $display("Using fixed power of two divider shifter!");
            `else
                $display("Using general purpose divider!");
            `endif
        end
    `endif

    `ifdef FIXED_GATE_VAL
        //power of two expected
        divider_shifter #(
            .TEMP_CNT_W (TEMP_CNT_W),
            .GATE_VAL   (GATE_VAL),
            .GATE_W     (GATE_W),
            .RATIO_W    (RATIO_W),
            .FRAC_BITS  (FRAC_BITS)
        ) fixed_div_inst (
            .clk        (clk),
            .rst_n      (rst_n),
            .start      (start),
            .temp_cnt   (temp_cnt),
            .gate_width (gate_width), //unused
            .ratio      (ratio),
            .done       (done)
        );
    `else
        //general purpose divider, does not need GATE_VAL
        divider_general #(
            .TEMP_CNT_W (TEMP_CNT_W),
            .GATE_W     (GATE_W),
            .RATIO_W    (RATIO_W),
            .FRAC_BITS  (FRAC_BITS)
        ) general_div_inst (
            .clk        (clk),
            .rst_n      (rst_n),
            .start      (start),
            .temp_cnt   (temp_cnt),
            .gate_width (gate_width),
            .ratio      (ratio),
            .done       (done)
        );
    `endif

endmodule