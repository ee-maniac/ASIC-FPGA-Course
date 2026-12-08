module register_file_struct (
    input wire       clk,
    input wire       rst_n, //Asynchronous active-low reset
    input wire       rw, //1 = Write, 0 = Read
    input wire [1:0] addr,
    inout wire [3:0] data //Bidirectional data bus
);

    wire [3:0] reg_data_in  [0:3]; //Sits between buffers and registers
    wire [3:0] reg_data_out [0:3]; //Captures the data output of four 4-bit registers
    wire [3:0] chosen_reg_data_out;
    wire [3:0] decoded_addr;

    decoder_2to4 decoder(.*); //Decodes the address

    //No write if addr contains x or z because decoded_addr is all 0
    reg_4bit register1(.clk(clk), .rst_n(rst_n), .rw(decoded_addr[0] & rw), .data_in(reg_data_in[0]), .data_out(reg_data_out[0]));
    reg_4bit register2(.clk(clk), .rst_n(rst_n), .rw(decoded_addr[1] & rw), .data_in(reg_data_in[1]), .data_out(reg_data_out[1]));
    reg_4bit register3(.clk(clk), .rst_n(rst_n), .rw(decoded_addr[2] & rw), .data_in(reg_data_in[2]), .data_out(reg_data_out[2]));
    reg_4bit register4(.clk(clk), .rst_n(rst_n), .rw(decoded_addr[3] & rw), .data_in(reg_data_in[3]), .data_out(reg_data_out[3]));

    //Connects data to registers through buffers
    tri_buf_4bit to_reg1(.en(decoded_addr[0] & rw), .in(data), .out(reg_data_in[0]));
    tri_buf_4bit to_reg2(.en(decoded_addr[1] & rw), .in(data), .out(reg_data_in[1]));
    tri_buf_4bit to_reg3(.en(decoded_addr[2] & rw), .in(data), .out(reg_data_in[2]));
    tri_buf_4bit to_reg4(.en(decoded_addr[3] & rw), .in(data), .out(reg_data_in[3]));

    //If addr is bad, all x is chosen
    mux4_4bit multiplexer(.in0(reg_data_out[0]), .in1(reg_data_out[1]), .in2(reg_data_out[2]), .in3(reg_data_out[3]), .selector(addr), .out(chosen_reg_data_out));

    //If rw = 0 and rst_n = 1, write chosen_reg_data_out to data. If rw = 1 or rst_n = 0, drive data high z
    tri_buf_4bit out_buf(.en(rst_n && !rw), .in(chosen_reg_data_out), .out(data));

endmodule