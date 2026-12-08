module mux4_4bit (
    input  [3:0] in0, in1, in2, in3,
    input  [1:0] selector,
    output reg [3:0] out
);

    always @(*) begin
        case (selector)
            2'b00: out = in0;
            2'b01: out = in1;
            2'b10: out = in2;
            2'b11: out = in3;
            default: out = 4'bxxxx; //If addr is not good
        endcase
    end

endmodule