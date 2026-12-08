`include "defines.vh"
`default_nettype none

module tb_timing_analysis;
    localparam PERIOD = 10;
    localparam SKEW = 0.3;
    localparam HOLD_DELAY = 0.6; //HOLD_DELAY > tH = 0.4 ns

    wire clk_master;
    wire clk_early;
    wire clk_late;

    clk_gen #(PERIOD, SKEW) clk_unit(.*);
    
    reg in;
    reg reset_n;
    wire [3:0] Q;
    
    shift_register uut(.*);

    task shift_register_timing_test;
        reg [6:0] sequence;
        integer i;

        begin
            sequence[0] = 1'b1;
            sequence[1] = 1'b0;
            sequence[2] = 1'b1;
            sequence[3] = 1'b1;
            sequence[4] = 1'b0;
            sequence[5] = 1'b0;
            sequence[6] = 1'b1;

            for (i = 0; i < 7; i = i + 1) begin
                in = sequence[i];
                @(posedge clk_early);
                #HOLD_DELAY;
            end
        end
    endtask

    initial begin

        //VCD dump
        $dumpfile("tb_timing_analysis.vcd");
        $dumpvars(0, tb_timing_analysis);

        //Monitoring
        $monitor("Time=%0t | PERIOD=%0f SKEW=%0f clk_master=%b reset_n=%b in=%b Q=%b", $time, PERIOD, SKEW, clk_master, reset_n, in, Q);

        //initialize
        in = 1'b0;
        reset_n = 1'b0;

        //reset uut
        #12
        reset_n = 1'b1;

        //Run the test
        shift_register_timing_test();

        #20 $stop;
    end
endmodule