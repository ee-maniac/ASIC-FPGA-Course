`include "./defines.vh"

`timescale 1ns/1ns
`default_nettype none

module test_sequence;
    reg       clk;
    reg       rst_n; //Asynchronous active low reset
    reg       up_down; //1 = count up, 0 = count down
    reg       en; //1 = count, 0 = fix current value
    reg       load; //1 = override counting on the next edge of the clk
    reg [3:0] load_value; //Count overwrite
    wire [6:0] display; //Seven segment values

    counter_display uut(.*); //Instantiate the unit under test

    always #5 clk = ~clk; //Clock generation

    initial begin

        //VCD dump
        $dumpfile("test_sequence.vcd");
        $dumpvars(0, test_sequence);

        //Monitoring
        $monitor("Time=%0t | up_down=%b en=%b load=%b load_value=%d count=%d display=%b", $time, up_down, en, load, load_value, uut.count, display);

        //Initialize
        clk = 1'b1;
        rst_n = 1'b0;
        up_down = 1'b0;
        en = 1'b0;
        load = 1'b0;
        load_value = 4'b0000;

        //Reset uut
        #10;
        rst_n = 1'b1;
        #10;

        `ifdef FAULTY_COUNTER
            $display("Warning, the faulty counter module is used for this simulation!");
        `endif

        `ifdef PROCEDURAL_DECODER
            $display("Warning, the procedural seven segment decoder module is used for this simulation!");
        `endif

//*****************************************Test sequence*****************************************

        en = 1'b1; //Resume counting
        up_down = 1'b1; //Count upward
        load = 1'b1;
        load_value = 4'b0101;
        #10; //On clock edge load 5
        load = 1'b0;

        #10; //5->6
        #10; //6->7

        up_down = 1'b0; //Count downward
        #10; //7->6
        en = 1'b0; //Stop counting

//******************************************************************************************************

        #20 $stop;
    end

endmodule