module reg_4bit (
    input wire        clk,
    input wire        rst_n, //Asynchronous active-low reset
    input wire        rw, //1 = Write, 0 = Read
    input wire  [3:0] data_in,
    output reg  [3:0] data_out
);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin //Reset all data_out if rst_n = 0
            data_out <= 4'b0000;
        end
        else if(rw) begin //Write data_in to data_out if rw = 1 and rst_n = 1
                    data_out <= data_in;
             end
    end

endmodule