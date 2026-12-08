`include "defines.vh"

`timescale 1ns/1ns
`default_nettype none

module tb_lfsr_top;
    reg  clk; 
    reg  rst_n;
    reg  en;
    reg  load;
    reg  [15:0] init_state;
    wire [15:0] random_out;

    localparam SEQ_LEN = 30;

    lfsr_top #(1) uut(.*);

    always #5 clk = ~clk; //Clock generation

    function is_valid_state;
        input [7:0] state;
        begin
            is_valid_state = (state != 8'b0000_0000);
        end
    endfunction

    task check_lfsr_sequence;

        input integer num_step;
        input [7:0] expected_sequence [0:SEQ_LEN-1];
        integer i; //Loop variable
        integer error_count; 

            begin
                error_count = 0;
    
                for (i = 0; i < num_step; i = i + 1) begin
                    if(random_out[7:0] !== expected_sequence[i]) begin
                        $display("FAIL: expected %b, got %b, sequence %d", expected_sequence[i], random_out[7:0], i);
                        error_count = error_count + 1;
                    end
                    else
                        $display("PASS: expected %b, got %b, sequence %d", expected_sequence[i], random_out[7:0], i);

                    assert(is_valid_state(random_out[7:0])) else $error("FAIL: LFSR is all zero, sequence %d!", i);

                    #10; //Wait a cycle
                end

                if(error_count == 0)
                    $display("Test PASSED successfully!");
                else
                    $display("Test FAILED!");
            end
    endtask

    task run_lfsr_test;

        integer num_step;
        reg [7:0] golden_seq [0:SEQ_LEN-1];

        begin
            num_step = SEQ_LEN;
            //Initialize golden sequence
            golden_seq[0]  = 8'b10101010;  // 170
            golden_seq[1]  = 8'b11010101;  // 213
            golden_seq[2]  = 8'b01101010;  // 106
            golden_seq[3]  = 8'b00110101;  // 53
            golden_seq[4]  = 8'b00011010;  // 26
            golden_seq[5]  = 8'b00001101;  // 13
            golden_seq[6]  = 8'b10000110;  // 134
            golden_seq[7]  = 8'b11000011;  // 195
            golden_seq[8]  = 8'b11100001;  // 225
            golden_seq[9]  = 8'b01110000;  // 112
            golden_seq[10] = 8'b00111000;  // 56
            golden_seq[11] = 8'b10011100;  // 156
            golden_seq[12] = 8'b11001110;  // 206
            golden_seq[13] = 8'b01100111;  // 103
            golden_seq[14] = 8'b10110011;  // 179
            golden_seq[15] = 8'b11011001;  // 217
            golden_seq[16] = 8'b11101100;  // 236
            golden_seq[17] = 8'b11110110;  // 246
            golden_seq[18] = 8'b11111011;  // 251
            golden_seq[19] = 8'b01111101;  // 125
            golden_seq[20] = 8'b10111110;  // 190
            golden_seq[21] = 8'b01011111;  // 95
            golden_seq[22] = 8'b00101111;  // 47
            golden_seq[23] = 8'b00010111;  // 23
            golden_seq[24] = 8'b10001011;  // 139
            golden_seq[25] = 8'b01000101;  // 69
            golden_seq[26] = 8'b00100010;  // 34
            golden_seq[27] = 8'b10010001;  // 145
            golden_seq[28] = 8'b01001000;  // 72
            golden_seq[29] = 8'b10100100;  // 164

            //Initialize
            $display("Reseting signals and uut");
            clk = 1'b1;
            rst_n = 1'b0;
            en = 1'b0;
            load = 1'b0;
            init_state = 16'b0000_0000_0000_0000;

            //Reset uut
            #10;
            rst_n = 1'b1;
            #10;
            $display("Signals and uut reset complete");

            $display("Loading LFSR initial state");
            load = 1'b1;
            init_state = 16'b0000_0000_1010_1010;
            #10 //Clock edge: 8'b1010_1010 > state
            load = 1'b0;
            $display("LFSR load complete");

            en = 1'b1;
            check_lfsr_sequence(num_step, golden_seq);
            en = 1'b0;
            $display("Finito");
        end
    endtask

    initial begin

        //VCD dump
        $dumpfile("tb_lfsr_top.vcd");
        $dumpvars(0, tb_lfsr_top);

        //Monitoring
        $monitor("Time=%0t | rst_n=%b en=%b load=%b init_state=%b random_out=%b", $time, rst_n, en, load, init_state[7:0], random_out[7:0]);

        `ifdef GENERATE_IF
            $display("Warning, GENERATE_IF statement is used for this simulation!");
        `else
            $display("Warning, GENERATE_CASE statement is used for this simulation!");
        `endif

        //Run the test
        run_lfsr_test();

        #20 $stop;
    end

endmodule