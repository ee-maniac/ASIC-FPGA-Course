`include "defines.vh"

`timescale 1ns/1ns
`default_nettype none

module tb_counter_display;
    reg       clk;
    reg       rst_n; //Asynchronous active low reset
    reg       up_down; //1 = count up, 0 = count down
    reg       en; //1 = count, 0 = fix current value
    reg       load; //1 = override counting on the next edge of the clk
    reg [3:0] load_value; //Count overwrite
    wire [6:0] display; //Seven segment values

    counter_display uut(.*); //Instantiate the unit under test

    always #5 clk = ~clk; //Clock generation

    integer i, j, k;
    
    parameter [16*7-1:0] patterns = {
        7'b0000001, //0
        7'b1001111, //1
        7'b0010010, //2
        7'b0000110, //3
        7'b1001100, //4
        7'b0100100, //5
        7'b0100000, //6
        7'b0001111, //7
        7'b0000000, //8
        7'b0000100, //9
        7'b0001000, //10
        7'b1100000, //11
        7'b0110001, //12
        7'b1000010, //13
        7'b0110000, //14
        7'b0111000  //15
    };
    reg [6:0] display_patterns [0:15];
    initial begin
        for(i = 0; i < 16; i = i + 1)
            display_patterns[15 - i] = patterns[i*7 +: 7]; //Patterns are loaded from the last(15) to the first(0)
    end

    initial begin

        //VCD dump
        $dumpfile("tb_counter_display.vcd");
        $dumpvars(0, tb_counter_display);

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

//*****************************************Test upward counting*****************************************

        en = 1'b1; //Resume counting
        up_down = 1'b1; //Count upward

        j = 0;
        k = 0;
        for(i = 0; i < 20; i = i + 1) begin
            if(display !== display_patterns[j]) begin
                $error("Mismatch at count = %d", j);
                k = k + 1;
            end

            #10; //Wait a cycle for counting
            j = j + 1;
            if(j == 16) //When counter wraps around
                j = 0;
        end
        if(k == 0)
            $display("The counter successfuly counted upwards from 0 to 15 and then wraped arround!");
        else
            $display("The counter DID NOT sucessfuly count upwards! %2d errors while counting", k);

        en = 1'b0; //Stop counting

//******************************************************************************************************

        //Reset uut
        rst_n = 1'b0;
        #10;
        rst_n = 1'b1;
        #10;

//****************************************Test downward counting****************************************

        en = 1'b1; //Resume counting
        up_down = 1'b0; //Count downward

        j = 0;
        k = 0;
        for(i = 0; i < 20; i = i + 1) begin
            if(display !== display_patterns[j]) begin
                $error("Mismatch at count = %d", j);
                k = k + 1;
            end

            #10; //Wait a cycle for counting
            j = j - 1;
            if(j == -1) //When counter wraps around
                j = 15;
        end
        if(k == 0)
            $display("The counter successfuly counted downwards from 0 wrapping to 15!");
        else
            $display("The counter DID NOT sucessfuly count downwards! %2d errors while counting", k);

        en = 1'b0; //Stop counting

//******************************************************************************************************

        //Reset uut
        rst_n = 1'b0;
        #10;
        rst_n = 1'b1;
        #10;

//****************************************Test loading****************************************

        en = 1'b1; //Resume counting
        load = 1'b1; //Overwrite counter
        load_value = 4'b1000; //8
        up_down = 1'b1; //Count upward

        #10; //Clock edge: load 8
        load = 1'b0; //Disable overwrite
        #10; //Clock edge: 8 > 9

        if(display == display_patterns[9])
            $display("Successfully loaded the counter and counted upwards(after reset)!");
        else
            $error("Failed loading after reset");

        load = 1'b1; //Overwrite counter
        load_value = 4'b0100; //4
        up_down = 1'b0; //Count downward

        #10; //Clock edge: load 4
        load = 1'b0; //Disable overwrite
        #10; //Clock edge: 4 > 3

        if(display == display_patterns[3])
            $display("Successfully loaded the counter and counted downwards(mid counting)!");
        else
            $error("Failed loading mid counting");

        en = 1'b0; //Stop counting

//******************************************************************************************************

        //Reset uut
        rst_n = 1'b0;
        #10;
        rst_n = 1'b1;
        #10;

//****************************************Test enable and disable behaviour****************************************
        en = 1'b0; //Stop counting
        up_down = 1'b1; //Count upwards
        #10; //Clock edge: nothing happens

        if(display == display_patterns[0])
            $display("The counter did not move as expected!");
        else
            $error("The counter moved while disabled!");

        en = 1'b1; //Resume counting
        #10; //Clock edge: 0 > 1
        #10; //Clock edge: 1 > 2
        en = 1'b0; //Stop counting
        #10; //Clock edge: nothing happens
        #10; //Clock edge: nothing happens

        if(display == display_patterns[2])
            $display("The counter successfully stopped mid counting!");
        else
            $error("The counter moved while disabled!");

        #20 $stop;
    end

endmodule