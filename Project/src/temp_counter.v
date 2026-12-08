`include "defines.svh"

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