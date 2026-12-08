module register_file_rtl (
    input wire       clk,
    input wire       rst_n, //Asynchronous active-low reset
    input wire       rw, //1 = Write, 0 = Read
    input wire [1:0] addr,
    inout wire [3:0] data //Bidirectional data bus
);

    reg [3:0] mem [0:3]; //Four 4-bit register
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin //Reset all registers if rst_n = 0
            mem[0] <= 4'b0000;
            mem[1] <= 4'b0000;
            mem[2] <= 4'b0000;
            mem[3] <= 4'b0000;
        end
        else if(rw) begin //Write data to addr if rw = 1 and rst_n = 1
                if(!(^addr === 1'bx)) //Write if addr does not contain x or z
                    mem[addr] <= data;
             end
    end

    //If rw = 0 and rst_n = 1 and addr is good, write mem[addr] to data; otherwise write x. If rw = 1 or rst_n = 0, drive data high z
    assign data = (rst_n && !rw) ? ((^addr === 1'bx) ? 4'bxxxx : mem[addr]) : 4'bzzzz;

endmodule