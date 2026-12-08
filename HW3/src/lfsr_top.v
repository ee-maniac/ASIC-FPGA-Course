module lfsr_top #(
    parameter LFSR_TYPE = 0
) 
(
    input wire clk, rst_n, en, load,
    input wire [15:0] init_state, // maximum width for all types
    output wire [15:0] random_out
);

    `ifdef GENERATE_IF
        generate
            if (LFSR_TYPE == 0) begin : lfsr_4bit
                wire [3:0] state_4b;
                wire [3:0] random_4b;
                lfsr #(4, 4'b1100) lfsr_4b(.*, .init_state(init_state[3:0]), .state(state_4b), .random_out(random_4b));
                assign random_out = {12'b0, random_4b};
            end
            else if (LFSR_TYPE == 1) begin : lfsr_8bit
                wire [7:0] state_8b;
                wire [7:0] random_8b;
                lfsr #(8, 8'b1011_1000) lfsr_8bit(.*, .init_state(init_state[7:0]), .state(state_8b), .random_out(random_8b));
                assign random_out = {8'b0, random_8b};
            end
            else if (LFSR_TYPE == 2) begin : lfsr_16bit
                wire [15:0] state;
                lfsr #(16, 16'b1011_0100_0000_0000) lfsr_16bit(.*);
            end
        endgenerate
    `else
        generate
            case (LFSR_TYPE)
                0: begin : lfsr_4bit
                    wire [3:0] state_4b;
                    wire [3:0] random_4b;
                    lfsr #(4, 4'b1100) lfsr_4b(.*, .init_state(init_state[3:0]), .state(state_4b), .random_out(random_4b));
                    assign random_out = {12'b0, random_4b};
                end
                1: begin : lfsr_8bit
                    wire [7:0] state_8b;
                    wire [7:0] random_8b;
                    lfsr #(8, 8'b1011_1000) lfsr_8bit(.*, .init_state(init_state[7:0]), .state(state_8b), .random_out(random_8b));
                    assign random_out = {8'b0, random_8b};
                end
                2: begin : lfsr_16bit
                    wire [15:0] state;
                    lfsr #(16, 16'b1011_0100_0000_0000) lfsr_16bit(.*);
                end
            endcase
        endgenerate
    `endif

endmodule