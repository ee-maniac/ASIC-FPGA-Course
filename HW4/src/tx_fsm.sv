module tx_fsm #(
    parameter DATA_WIDTH = 4
)
(
    input logic clk,
    input logic reset_n,
    input logic start, //Pulse to start transmission
    input logic signed [DATA_WIDTH-1:0] data_in, //parallel signed data
    output logic serial_out
);

    typedef enum logic [2:0] {
        IDLE  = 3'b000, //0
        START = 3'b001, //1
        BIT0  = 3'b100, //4
        BIT1  = 3'b101, //5
        BIT2  = 3'b110, //6
        BIT3  = 3'b111, //7
        STOP  = 3'b010  //2
    } state_t;

    state_t current_state, next_state;

    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n)
            current_state <= IDLE;
        else
            current_state <= next_state;
    end

    always_comb begin
        case (current_state)
            IDLE : serial_out = 1'b1;
            START: serial_out = 1'b0;
            BIT0 : serial_out = data_in[0];
            BIT1 : serial_out = data_in[1];
            BIT2 : serial_out = data_in[2];
            BIT3 : serial_out = data_in[3];
            STOP : serial_out = 1'b1;
            default: serial_out = 1'b1;
        endcase
    end

    always_comb begin
        case (current_state)
            IDLE:
                if (start == 1'b1) 
                    next_state = START;
                else             
                    next_state = IDLE;

            START:
                next_state = BIT0;

            BIT0:
                next_state = BIT1;

            BIT1:
                next_state = BIT2;

            BIT2:
                next_state = BIT3;

            BIT3:
                next_state = STOP;

            STOP:
                next_state = IDLE;

            default: next_state = IDLE;
        endcase
    end

endmodule