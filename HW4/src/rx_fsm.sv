module rx_fsm #(
    parameter DATA_WIDTH = 4
)
(
    input  logic clk,
    input  logic reset_n,
    input  logic serial_in,
    output logic signed [DATA_WIDTH-1:0] data_out,
    output logic data_valid
);

    typedef enum logic [2:0] {
        IDLE  = 3'b000, //0
        START = 3'b001, //1
        BIT0  = 3'b100, //4
        BIT1  = 3'b101, //5
        BIT2  = 3'b110, //6
        BIT3  = 3'b111, //7
        STOP  = 3'b010, //2
        DONE  = 3'b011  //3
    } state_t;

    state_t current_state, next_state;

    logic previous_serial_in; //Used for detecting start falling edge

    logic signed [DATA_WIDTH-1:0] shift_reg;

    always_ff @(posedge clk or negedge reset_n) begin //This always block is used for capturing serial_in values
        if (!reset_n)
            shift_reg <= {DATA_WIDTH{1'b0}};
        else begin
            case (next_state)
                BIT0: shift_reg[0] <= serial_in;
                BIT1: shift_reg[1] <= serial_in;
                BIT2: shift_reg[2] <= serial_in;
                BIT3: shift_reg[3] <= serial_in;
                default: shift_reg <= shift_reg;
            endcase
        end
    end

    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            current_state <= IDLE;
            previous_serial_in <= 1'b1;
        end
        else begin
            current_state <= next_state;
            previous_serial_in <= serial_in;
        end
    end

    always_comb begin
        case (current_state)
            DONE: data_valid = 1'b1; //data_valid is high only in this state, otherwise it is always low
            default: data_valid = 1'b0;
        endcase
    end

    always_comb begin
        case (current_state)
            IDLE:
                if (previous_serial_in == 1'b1 && serial_in == 1'b0) 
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
                if(serial_in == 1'b1)
                    next_state = DONE;
                else
                    next_state = IDLE;

            DONE:
                next_state = IDLE;

            default: next_state = IDLE;
        endcase
    end

    assign data_out = data_valid ? shift_reg : {DATA_WIDTH{1'b0}}; //shift_reg is output only in the DONE state

endmodule