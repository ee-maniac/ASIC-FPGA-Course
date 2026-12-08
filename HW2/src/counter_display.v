`include "defines.vh"

module counter_display (
    input wire        clk,
    input wire        rst_n, //Asynchronous active low reset
    input wire        up_down, //1 = count up, 0 = count down
    input wire        en, //1 = count, 0 = fix current value
    input wire        load, //1 = override counting on the next edge of the clk
    input wire  [3:0] load_value, //Count overwrite
    output wire [6:0] display //Seven segment values
);
    wire [3:0] count; //Counter value
    wire [6:0] seg; //active low segments a,b,c,d,e,f,g - standard decoding

    `ifdef FAULTY_COUNTER
        up_down_counter_BAD counter(.*);
    `else
        up_down_counter counter(.*);
    `endif

    `ifdef PROCEDURAL_DECODER
        seven_seg_decoder_procedural led_display(.bin(count), .seg(seg));
    `else
        seven_seg_decoder led_display(.bin(count), .seg(seg));
    `endif

    assign display = seg;

endmodule