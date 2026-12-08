module up_down_counter (
    input wire        clk,
    input wire        rst_n, //Asynchronous active low reset
    input wire        up_down, //1 = count up, 0 = count down
    input wire        en, //1 = count, 0 = fix current value
    input wire        load, //1 = override counting on the next edge of the clk
    input wire  [3:0] load_value, //Counter overwrite value
    output reg [3:0] count //Counter value
);

    //reg [3:0] next_count; //Comment ASAP
    
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) //Reset count if rst_n = 0
            count <= 4'b0000;
        else if(load) //Overwrite count if load = 1
                count <= load_value;
            else if(en) begin
                    if(up_down) begin //Count up if up_down = 1
                        count <= count + 1'b1;
                        //count <= next_count; //Comment ASAP
                        //next_count = count + 1'b1; //Comment ASAP
                    end
                    else begin
                        count <= count - 1'b1;
                        //count <= next_count; //Comment ASAP
                        //next_count = count - 1'b1; //Comment ASAP
                    end
            end
    end

endmodule