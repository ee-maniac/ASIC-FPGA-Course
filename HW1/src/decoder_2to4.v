module decoder_2to4 (
    input wire  [1:0] addr,
    output wire [3:0] decoded_addr
);

    //If addr contains x or z, output all 0; otherwise decode it
    assign decoded_addr = (^addr === 1'bx) ? 4'b0000 : ((addr[1]) ? (addr[0] ? 4'b1000 : 4'b0100) : (addr[0] ? 4'b0010 : 4'b0001));

endmodule