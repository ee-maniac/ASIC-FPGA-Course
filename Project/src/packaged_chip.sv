//`define DEBUG
`define FIXED_GATE_VAL

module cdc_2ff_sync (
    input wire clk_dst, //destination clock (temp_ro_clk)
    input wire rst_n, //asynchronous active low reset
    input wire signal_src, //signal from source clock domain (clk)
    output wire signal_dst //synchronized signal (temp_ro_clk domain)
);

    `ifdef DEBUG
        reg prev_signal_dst;
    `endif

    reg sync_ff1, sync_ff2;

    always @(posedge clk_dst or negedge rst_n) begin
        if (!rst_n) begin
            sync_ff1 <= 1'b0;
            sync_ff2 <= 1'b0;

            `ifdef DEBUG
                prev_signal_dst <= 1'b0;
                $display("[%t] CDC: Reset", $time);
            `endif
        end 
        else begin
            sync_ff1 <= signal_src;
            sync_ff2 <= sync_ff1;
        end
    end

    assign signal_dst = sync_ff2;

    `ifdef DEBUG
        always @(posedge clk_dst) begin
            if (sync_ff2 != prev_signal_dst) begin
                $display("[%t] CDC: signal_dst changed to %b (src was %b)", $time, sync_ff2, signal_src);
                prev_signal_dst <= sync_ff2;
            end
        end
    `endif

endmodule

module counter #(
    parameter WIDTH = 16
)
(
    input wire clk,
    input wire rst_n, //asynchronous active low reset
    input wire enable, //count enable
    input wire [WIDTH-1:0] threshold, //count up to threshold
    output reg [WIDTH-1:0] count,
    output wire done
);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            count <= {WIDTH{1'b0}};

            `ifdef DEBUG
                $display("[%t] COUNTER: Reset (width=%0d, threshold=%0d)", $time, WIDTH, threshold);
            `endif
        end 
        else if (enable) begin
            if (count == (threshold - 1'b1)) begin
                count <= {WIDTH{1'b0}}; //Auto reset on reaching threshold

                `ifdef DEBUG
                    $display("[%t] COUNTER: Wrapped at %0d (threshold=%0d)", $time, count, threshold);
                `endif
            end
            else
                count <= count + 1'b1;
        end
    end

    assign done = (count == (threshold - 1'b1)); //done = 1 if count == threshold - 1'b1 and 0 if count != threshold

    `ifdef DEBUG
        reg [WIDTH-1:0] prev_count;
        reg prev_done;

        always @(posedge clk) begin
            if (enable) begin
                //detect rising edge of done (0 -> 1 transition)
                if (done && !prev_done) begin
                    $display("[%t] COUNTER: DONE=1 (count=%0d)", $time, count);
                end
                //print count periodically (every 1024 cycles) to track progress
                if (count != prev_count && (count & 16'h03FF) == 0) begin
                    $display("[%t] COUNTER: count=%0d, done=%b", $time, count, done);
                end
                prev_count <= count;
                prev_done <= done;
            end
        end
    `endif

endmodule

module temp_counter #(
    parameter WIDTH = 17 //default 17 bits to avoid overflow
)
(
    input wire clk, //temp_ro_clk
    input wire rst_n, //asynchronous active low reset
    input wire enable, //synchronized gate_active
    input wire freeze, //freeze the counter (from clk domain)
    output reg [WIDTH-1:0] count,
    output reg frozen //acknowledge that count is frozen
);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            count <= {WIDTH{1'b0}};
            frozen <= 1'b0;

            `ifdef DEBUG
                $display("[%t] TEMP_CNT: Reset (width=%0d)", $time, WIDTH);
            `endif
        end
        else if (freeze) begin
            frozen <= 1'b1; //immediately freeze the count and assert frozen
        end
        else if (frozen && enable) begin
            frozen <= 1'b1; //stay frozen until enable drops
        end
        else if (enable) begin
            count <= count + 1'b1; //normal counting mode
            frozen <= 1'b0;
        end
        else begin
            //enable is low: clear counter and deassert frozen
            count <= {WIDTH{1'b0}};
            frozen <= 1'b0;
        end
    end

    `ifdef DEBUG
        reg [WIDTH-1:0] prev_count; //tracks previous count for change detection
        reg prev_enable; //tracks previous enable for edge detection
        reg prev_freeze; //tracks previous freeze for edge detection

        always @(posedge clk) begin
            //detect rising edge of enable (0 -> 1 transition)
            if (enable && !prev_enable) begin
                $display("[%t] TEMP_CNT: ENABLED (starting count at %0d)", $time, count);
            end

            //detect falling edge of enable (1 -> 0 transition)
            if (!enable && prev_enable) begin
                $display("[%t] TEMP_CNT: DISABLED (final count = %0d)", $time, count);
            end

            //detect freeze event
            if (freeze && !prev_freeze) begin
                $display("[%t] TEMP_CNT: FREEZE asserted (count frozen at %0d)", $time, count);
            end

            //print count periodically (every 1024 cycles) to track progress
            if (enable && count != prev_count && (count & 16'h03FF) == 0) begin
                $display("[%t] TEMP_CNT: count=%0d", $time, count);
            end

            //update tracking registers
            prev_count <= count;
            prev_enable <= enable;
            prev_freeze <= freeze;
        end
    `endif

endmodule

module divider_shifter #(
    parameter TEMP_CNT_W = 17, //width of temp_cnt input
    parameter GATE_VAL   = 32768, //expected power of two value of gate_width
    parameter GATE_W     = 16, //width of gate_width input
    parameter RATIO_W    = 20, //width of ratio output (Q4.16)
    parameter FRAC_BITS  = 16 //fractional bits in Q format (default 16)
)
(
    input wire clk,
    input wire rst_n,
    input wire start, //start computation (pulse)
    input wire [TEMP_CNT_W-1:0] temp_cnt, //numerator
    input wire [GATE_W-1:0] gate_width, //denominator (power of two assumed)
    output reg [RATIO_W-1:0] ratio, //Q4.16 output
    output reg done //high for 1 cycle when ratio is ready
);

    //shift amount = FRAC_BITS - log2(gate_width)
    //only valid when gate_width is a power of two.
    //using $clog2 from SystemVerilog.
    localparam SHIFT_AMT = FRAC_BITS - $clog2(GATE_VAL);

    //ensure gate_width is power of two (synthesis ignores)
    initial begin
        if (gate_width & (gate_width - 1)) begin
            $display("WARNING: divider_shifter expects power of two gate_width");
        end

        `ifdef DEBUG
            $display("[%t] DIVIDER: TEMP_CNT_W=%0d, GATE_VAL=%0d, GATE_W=%0d, SHIFT_AMT=%0d", $time, TEMP_CNT_W, GATE_VAL, GATE_W, SHIFT_AMT);
        `endif
    end

    `ifdef DEBUG
        reg prev_done; //detect rising edge of done
    `endif

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ratio <= {RATIO_W{1'b0}};
            done <= 1'b0;

            `ifdef DEBUG
                prev_done <= 1'b0;
                $display("[%t] DIVIDER: Reset", $time);
            `endif
        end 
        else begin
            if (start) begin
                //shift left by (FRAC_BITS - log2(gate_width))
                //example: gate_width=16384 (2^14), FRAC_BITS=16 -> SHIFT_AMT=2
                ratio <= temp_cnt << SHIFT_AMT;
                done <= 1'b1;

                `ifdef DEBUG
                    $display("[%t] DIVIDER: START: temp_cnt=%0d << %0d = %0d (0x%0h)",
                        $time, temp_cnt, SHIFT_AMT, temp_cnt << SHIFT_AMT, temp_cnt << SHIFT_AMT);
                `endif
            end 
            else begin
                done <= 1'b0;
            end
        end
    end

    `ifdef DEBUG
        always @(posedge clk) begin
            //print only when done transitions 0 -> 1
            if (done && !prev_done) begin
                $display("[%t] DIVIDER: DONE=1, ratio=%0d (0x%0h)", $time, ratio, ratio);
            end
            prev_done <= done;
        end
    `endif

endmodule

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

module divider #(
    parameter TEMP_CNT_W = 17, //width of temp_cnt input
    parameter GATE_VAL   = 32768, //value of gate_width
    parameter GATE_W     = 16, //width of gate_width input
    parameter RATIO_W    = 20, //width of ratio output (Q4.16)
    parameter FRAC_BITS  = 16 //fractional bits in Q format (default 16)
)
(
    input wire clk,
    input wire rst_n,
    input wire start, //start computation (pulse)
    input wire [TEMP_CNT_W-1:0] temp_cnt, //numerator
    input wire [GATE_W-1:0] gate_width, //denominator
    output reg [RATIO_W-1:0] ratio, //Q4.16 output
    output reg done //high for 1 cycle when ratio is ready
);

    `ifdef DEBUG
        initial begin
            `ifdef FIXED_GATE_VAL
                $display("Using fixed power of two divider shifter!");
            `else
                $display("Using general purpose divider!");
            `endif
        end
    `endif

    `ifdef FIXED_GATE_VAL
        //power of two expected
        divider_shifter #(
            .TEMP_CNT_W (TEMP_CNT_W),
            .GATE_VAL   (GATE_VAL),
            .GATE_W     (GATE_W),
            .RATIO_W    (RATIO_W),
            .FRAC_BITS  (FRAC_BITS)
        ) fixed_div_inst (
            .clk        (clk),
            .rst_n      (rst_n),
            .start      (start),
            .temp_cnt   (temp_cnt),
            .gate_width (gate_width), //unused
            .ratio      (ratio),
            .done       (done)
        );
    `else
        //general purpose divider, does not need GATE_VAL
        divider_general #(
            .TEMP_CNT_W (TEMP_CNT_W),
            .GATE_W     (GATE_W),
            .RATIO_W    (RATIO_W),
            .FRAC_BITS  (FRAC_BITS)
        ) general_div_inst (
            .clk        (clk),
            .rst_n      (rst_n),
            .start      (start),
            .temp_cnt   (temp_cnt),
            .gate_width (gate_width),
            .ratio      (ratio),
            .done       (done)
        );
    `endif

endmodule

module dual_ro_temp_engine #(
    parameter GATE_VAL  = 32768, //only used by fixed shift divider (cheap SKU)
    parameter GATE_W    = 16, //width of gate_width input
    parameter SETTLE_W  = 8, //width of settle_cycles input
    parameter TEMP_CNT_W = 17, //width of temp_cnt (safe default)
    parameter RATIO_W   = 20, //width of ratio output (Q4.16)
    parameter FRAC_BITS = 16 //fractional bits in Q format
)
(
    input wire clk,
    input wire rst_n,
    input wire temp_ro_clk,
    input wire meas_en,
    input wire [GATE_W-1:0] gate_width,
    input wire [SETTLE_W-1:0] settle_cycles,
    output reg enable_temp_ro,
    output reg [RATIO_W-1:0] ratio_out,
    output reg busy,
    output reg valid
);

    //------------------------------------------------------------
    //local parameters
    //------------------------------------------------------------
    typedef enum logic [2:0] {
        IDLE    = 3'b000,
        SETTLE  = 3'b001,
        GATE    = 3'b010,
        WAIT    = 3'b011,
        COMPUTE = 3'b100,
        RESULT  = 3'b101
    } state_t;

    state_t state, next_state;

    //------------------------------------------------------------
    //internal signals
    //------------------------------------------------------------
    reg gate_active;
    reg div_start;
    reg stop_req;

    wire cnt_done;
    wire [GATE_W-1:0] cnt_threshold;
    wire [GATE_W-1:0] gate_cnt;
    wire gate_active_sync;
    wire [TEMP_CNT_W-1:0] temp_cnt;
    wire [RATIO_W-1:0] ratio_int;
    reg [TEMP_CNT_W-1:0] temp_cnt_sampled;
    wire div_done;

    //handshake signals (temp_ro_clk domain -> clk domain)
    wire stop_req_sync; //synchronized stop_req (to temp_ro_clk domain)
    wire stop_ack; //frozen signal from temp_counter
    wire stop_ack_sync; //synchronized stop_ack (back to clk domain)

    //------------------------------------------------------------
    //threshold mux
    //------------------------------------------------------------
    assign cnt_threshold = (state == SETTLE) ? settle_cycles : gate_width; //auto pad settle_cycles by GATE_W-SETTLE_W zero bits

    //------------------------------------------------------------
    //submodule instantiations
    //------------------------------------------------------------

    //CDC synchronizer (clk -> temp_ro_clk)
    cdc_2ff_sync sync_inst (
        .clk_dst    (temp_ro_clk),
        .rst_n      (rst_n),
        .signal_src (gate_active),
        .signal_dst (gate_active_sync)
    );

    //CDC synchronizer for stop request (clk -> temp_ro_clk)
    cdc_2ff_sync req_sync_inst (
        .clk_dst    (temp_ro_clk),
        .rst_n      (rst_n),
        .signal_src (stop_req),
        .signal_dst (stop_req_sync)
    );

    //CDC for synchronizer stop acknowledgement (temp_ro_clk -> clk)
    cdc_2ff_sync ack_sync_inst (
        .clk_dst    (clk),
        .rst_n      (rst_n),
        .signal_src (stop_ack),
        .signal_dst (stop_ack_sync)
    );

    //Temp counter (temp_ro_clk domain)
    temp_counter #(
        .WIDTH  (TEMP_CNT_W)
    ) temp_cnt_inst (
        .clk    (temp_ro_clk),
        .rst_n  (rst_n),
        .enable (gate_active_sync),
        .freeze (stop_req_sync),
        .count  (temp_cnt),
        .frozen (stop_ack)
    );

    //Gate counter (clk domain)
    counter #(
        .WIDTH    (GATE_W)
    ) gate_cnt_inst (
        .clk      (clk),
        .rst_n    (rst_n),
        .enable   (state == SETTLE || state == GATE),
        .threshold(cnt_threshold),
        .count    (gate_cnt),
        .done     (cnt_done)
    );

    //Divider
    divider #(
        .TEMP_CNT_W (TEMP_CNT_W),
        .GATE_VAL   (GATE_VAL),
        .GATE_W     (GATE_W),
        .RATIO_W    (RATIO_W),
        .FRAC_BITS  (FRAC_BITS)
    ) div_inst (
        .clk      (clk),
        .rst_n    (rst_n),
        .start    (div_start),
        .temp_cnt (temp_cnt_sampled),
        .gate_width(gate_width),
        .ratio    (ratio_int),
        .done     (div_done)
    );

    //------------------------------------------------------------
    //FSM: state register
    //------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE;

            `ifdef DEBUG
                $display("[%t] FSM: Reset -> IDLE", $time);
            `endif
        end
        else begin
            state <= next_state;

            `ifdef DEBUG
                if (state != next_state) begin
                    $display("[%t] FSM: %s -> %s", $time, state.name(), next_state.name());
                end
            `endif
        end
    end

    //------------------------------------------------------------
    //FSM: next state logic
    //------------------------------------------------------------
    always_comb begin
        next_state = state;
        case (state)
            IDLE: begin
                if (meas_en) next_state = SETTLE;
            end
            SETTLE: begin
                if (cnt_done) next_state = GATE;
            end
            GATE: begin
                if (cnt_done) next_state = WAIT;  // NEW: wait for freeze
            end
            WAIT: begin
                if (stop_ack_sync) next_state = COMPUTE;  // counter is frozen
            end
            COMPUTE: begin
                if (div_done) next_state = RESULT;
            end
            RESULT: begin
                next_state = IDLE;
            end
            default: next_state = IDLE;
        endcase
    end

    //------------------------------------------------------------
    //FSM: output logic (Moore)
    //------------------------------------------------------------
    always_comb begin
        enable_temp_ro = (state == SETTLE) || (state == GATE || state == WAIT);
        busy = (state != IDLE);
        valid = (state == RESULT);
        gate_active = (state == GATE || state == WAIT);
        stop_req = (state == WAIT);
        div_start = (state == COMPUTE);
    end

    //------------------------------------------------------------
    //intermediate register
    //------------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            temp_cnt_sampled <= {TEMP_CNT_W{1'b0}};
        end else if (state == WAIT && stop_ack_sync) begin
            temp_cnt_sampled <= temp_cnt;
        end
    end

    //------------------------------------------------------------
    //output register
    //------------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ratio_out <= {RATIO_W{1'b0}};
        end 
        else if (state == COMPUTE && div_done) begin //next_state == RESULT, avoiding race conditions
            ratio_out <= ratio_int;

            `ifdef DEBUG
                $display("[%t] FSM: RESULT -> ratio_out=0x%0h (%0d)", $time, ratio_int, ratio_int);
            `endif
        end
    end

    //------------------------------------------------------------
    //DEBUG: monitor key conditions
    //------------------------------------------------------------
    `ifdef DEBUG
        always @(posedge clk) begin
            //meas_en detection in IDLE
            if (meas_en && state == IDLE) begin
                $display("[%t] FSM: meas_en detected in IDLE", $time);
            end

            //Settle complete
            if (state == SETTLE && cnt_done) begin
                $display("[%t] FSM: settle complete (cnt_done=1)", $time);
            end

            //Gate complete
            if (state == GATE && cnt_done) begin
                $display("[%t] FSM: gate complete (cnt_done=1)", $time);
            end

            //Wait complete
            if (state == WAIT && stop_ack_sync) begin
                $display("[%t] FSM: counter frozen (stop_ack_sync=1)", $time);
            end

            //Division complete
            if (state == COMPUTE && div_done) begin
                $display("[%t] FSM: division complete (div_done=1)", $time);
            end
        end
    `endif

endmodule