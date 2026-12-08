`include "defines.vh"

module clk_gen #(
    parameter PERIOD = 10.0,
    parameter SKEW   = 0.0
) (
    output wire clk_master,
    output wire clk_early,
    output wire clk_late
);

    reg master;
    reg delayed;
    real abs_skew;

    // Initialize master clock
    initial master = 0;

    // Toggle master clock (real division ensures fractional periods)
    always #(PERIOD/2.0) master = ~master;

    // Compute absolute skew value (positive delay only)
    initial abs_skew = (SKEW >= 0) ? SKEW : -SKEW;

    // Generate delayed version of master (positive delay, simulator accepts this)
    always @(master) delayed <= #(abs_skew) master;

    // Assign outputs:
    // - clk_master is always the raw clock
    // - If SKEW >= 0: clk_early is master, clk_late is delayed (capture later)
    // - If SKEW < 0:  clk_early is delayed, clk_late is master (capture earlier)
    assign clk_master = master;
    assign clk_early  = (SKEW >= 0) ? master   : delayed;
    assign clk_late   = (SKEW >= 0) ? delayed  : master;

endmodule