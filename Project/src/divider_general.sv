`include "defines.svh"

module divider_general #(
    parameter TEMP_CNT_W = 17, //width of temp_cnt input
    parameter GATE_W     = 16, //width of gate_width input
    parameter RATIO_W    = 20, //width of ratio output (Q4.16)
    parameter FRAC_BITS  = 16  //fractional bits in Q format (default 16)
)(
    input wire clk,
    input wire rst_n,
    input wire start, //start computation (pulse)
    input wire [TEMP_CNT_W-1:0] temp_cnt, //numerator
    input wire [GATE_W-1:0] gate_width, //denominator
    output reg [RATIO_W-1:0] ratio, //Q4.16 output
    output reg done //high for 1 cycle when ratio is ready
);

    //------------------------------------------------------------
    //local parameters
    //------------------------------------------------------------
    typedef enum logic [1:0] {
        STATE_IDLE  = 2'b00,
        STATE_DIV   = 2'b01,
        STATE_DONE  = 2'b10
    } state_t;

    state_t state, next_state;

    localparam TOTAL_BITS = TEMP_CNT_W + FRAC_BITS;
    localparam BC_W = $clog2(TOTAL_BITS + 1);
    reg [BC_W - 1:0] bit_count; //0...32 (TEMP_CNT_W+FRAC_BITS-1) for BC_W = 6

    reg [GATE_W-1:0] remainder; //intermediate remainder
    reg [TEMP_CNT_W + FRAC_BITS - 1:0] quotient; //result being built

    wire [TEMP_CNT_W + FRAC_BITS - 1:0] numerator = {temp_cnt, {FRAC_BITS{1'b0}}}; //combined numerator

    wire next_bit = numerator[TEMP_CNT_W + FRAC_BITS - 1 - bit_count]; //next bit from numerator (MSB first)

    wire [GATE_W:0] temp = {remainder, next_bit};

    `ifdef DEBUG
        reg prev_done; //detect rising edge of done
    `endif

    //------------------------------------------------------------
    //FSM: state register
    //------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= STATE_IDLE;

            `ifdef DEBUG
                prev_done <= 1'b0;
                $display("[%t] DIVIDER: Reset", $time);
            `endif
        end 
        else begin
            state <= next_state;
        end
    end

    //------------------------------------------------------------
    //FSM: next state and output logic
    //------------------------------------------------------------
    always_comb begin
        next_state = state;
        done = 1'b0;

        case (state)
            STATE_IDLE: begin
                if (start) begin
                    if(gate_width == 0)
                        next_state = STATE_DONE;
                    else
                        next_state = STATE_DIV;
                end
            end

            STATE_DIV: begin
                if (bit_count == TEMP_CNT_W + FRAC_BITS - 1) begin
                    next_state = STATE_DONE;
                end
            end

            STATE_DONE: begin
                done = 1'b1;
                next_state = STATE_IDLE;
            end

            default: begin
                next_state = STATE_IDLE;
            end
        endcase
    end

    //------------------------------------------------------------
    //FSM: datapath logic
    //------------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            bit_count <= 0;
            remainder <= 0;
            quotient  <= 0;
            ratio     <= 0;
        end 
        else begin
            case (state)
                STATE_IDLE: begin
                    if (start) begin
                        if (gate_width == 0) begin //division by zero guard
                            ratio <= 0;
                            quotient <= 0;

                            `ifdef DEBUG
                                $display("[%t] DIVIDER: Division by zero detected", $time);
                            `endif
                        end 
                        else begin
                            bit_count <= 0;
                            remainder <= 0;
                            quotient  <= 0;

                            `ifdef DEBUG
                                $display("[%t] DIVIDER_GENERAL: START: temp_cnt=%0d, gate_width=%0d", $time, temp_cnt, gate_width);
                            `endif
                        end
                    end
                end

                STATE_DIV: begin
                    if (temp >= gate_width) begin
                        remainder <= temp - gate_width;
                        quotient  <= (quotient << 1) | 1'b1;

                        if (bit_count == TEMP_CNT_W + FRAC_BITS - 1) //on the last bit, compute ratio from the SAME expression
                            ratio <= (quotient << 1) | 1'b1;
                    end 
                    else begin
                        remainder <= temp[GATE_W-1:0];
                        quotient  <= (quotient << 1) | 1'b0;

                        if (bit_count == TEMP_CNT_W + FRAC_BITS - 1) //on the last bit, compute ratio from the SAME expression
                            ratio <= (quotient << 1) | 1'b0;
                    end

                    if (bit_count != TEMP_CNT_W + FRAC_BITS - 1) //increment bit_count unless this is the last cycle
                        bit_count <= bit_count + 1;
                end

                STATE_DONE: begin
                    `ifdef DEBUG
                        $display("[%t] DIVIDER: DONE: ratio=%0d (0x%0h)", $time, quotient[19:0], quotient[19:0]);
                    `endif
                end

                default: begin
                    //do nothing
                end

            endcase
        end
    end

    `ifdef DEBUG
        initial begin
            $display("[%t] DIVIDER: TEMP_CNT_W=%0d, GATE_W=%0d, RATIO_W=%0d, FRAC_BITS=%0d", $time, TEMP_CNT_W, GATE_W, RATIO_W, FRAC_BITS);
        end

        always @(posedge clk) begin
            //print only when done transitions 0 -> 1
            if (done && !prev_done) begin
                $display("[%t] DIVIDER: DONE=1, ratio=%0d (0x%0h)", $time, ratio, ratio);
            end
            prev_done <= done;
        end
    `endif

endmodule