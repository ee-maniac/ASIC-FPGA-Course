`timescale 1ns/1ps
`default_nettype none

module tb_transceiver;
    logic clk; 
    logic reset_n;
    logic start;
    logic signed [3:0] data_in;
    logic serial_out;

    logic serial_in;
    logic signed [3:0] data_out;
    logic data_valid;

    assign serial_in = serial_out;

    tx_fsm tx_fsm(.*);
    rx_fsm rx_fsm(.*);

    always #10 clk = ~clk; //Clock generation

    task automatic transceiver_data_test;
        logic signed [3:0] message_list [0:9];

        begin
            //Initialize message list
            message_list[0] = 4'd0; //0
            message_list[1] = -4'd2; //-2
            message_list[2] = 4'd1; //1
            message_list[3] = -4'd1; //-1
            message_list[4] = 4'd3; //3
            message_list[5] = -4'd3; //-3
            message_list[6] = 4'd7; //7
            message_list[7] = -4'd7; //-7
            message_list[8] = 4'd5; //5
            message_list[9] = -4'd8; //-8

            $display("Reseting signals and UUTs");
            reset_n = 1'b0;
            start = 1'b0;
            data_in = 4'b0000;

            //Reset uut
            #20;
            reset_n = 1'b1;
            #60;
            $display("Signals and uut reset complete");
    
            $display("Starting data transmission and reception consistency test");
            foreach (message_list[i]) begin
                data_in = message_list[i];
                start = 1'b1;
                #20; //Hold start for 1 cycle
                start = 1'b0;

                @(posedge data_valid); //Wait until data_valid is asserted

                if (data_out == message_list[i])
                    $display("PASS: Sent %0d, received %0d", message_list[i], data_out);
                else
                    $display("FAIL: Sent %0d, received %0d", message_list[i], data_out);

                #60; //Wait 3 cycles
            end
        end
    endtask

    initial begin

        //VCD dump
        $dumpfile("tb_transceiver.vcd");
        $dumpvars(0, tb_transceiver);

        //Monitoring
        $monitor("Time=%0t | reset_n=%b start=%b data_in=%b serial_out(serial_in)=%b data_out=%b data_valid=%b",
            $time, reset_n, start, data_in, serial_out, data_out, data_valid);

        clk = 1'b1;

        //Run the test
        transceiver_data_test();

        $display("Finito");
        #20 $stop;
    end

endmodule