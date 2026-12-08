module lfsr #(
    parameter WIDTH = 8,
    parameter [WIDTH-1:0] TAPS = 0 //Tap mask: 1 = include in XOR feedback
) 
(
    input wire clk,
    input wire rst_n, //Asynchronous active-low reset
    input wire en, //Enable shifting
    input wire load, //Load initial state
    input wire [WIDTH-1:0] init_state, //Initial value (must be non-zero)
    output reg [WIDTH-1:0] state,
    output wire [WIDTH-1:0] random_out
);
    wire [WIDTH:0] xor_chain;
    wire feedback_val;

    genvar pos;
    generate
        assign xor_chain[0] = 1'b0;
        for (pos = 0; pos < WIDTH; pos = pos + 1) begin : xor_loop
            assign xor_chain[pos+1] = TAPS[pos] ? (xor_chain[pos] ^ state[pos]) : (xor_chain[pos] ^ 1'b0);
        end
        assign feedback_val = xor_chain[WIDTH];
    endgenerate

    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            state <= {WIDTH{1'b1}};
        end
        else if(load) begin
            if(init_state == {WIDTH{1'b0}})
                state <= {WIDTH{1'b1}};
            else
                state <= init_state;
        end
        else if(en) begin
            state <= {feedback_val, state[WIDTH-1:1]};
        end
    end

    assign random_out = state;

endmodule