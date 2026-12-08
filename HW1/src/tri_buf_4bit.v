module tri_buf_4bit (
    input wire        en,
    input wire  [3:0] in,
    output wire [3:0] out
);

    assign out = (en) ? in : 4'bzzzz; //If enabled, write in to out; otherwise drive out high z

endmodule