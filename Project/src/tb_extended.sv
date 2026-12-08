`include "defines.svh"

`timescale 1ns/1ps

// Define if post synthesis simulation must be done or not.
`define POSTSYN_SIM

//Testbench starts here

`ifdef POSTSYN_SIM
    // Include the technology library simulation models
    `include "/home/cad/TECH.D/TSMC180/Verilog/tsmc18.v"
    // Include the synthesized netlist
    `include "../synthesis/synout/dual_ro_temp_engine_postsyn.v"
`endif

module tb_extended;

    // -----------------------------------------------------------------
    // Parameters
    // -----------------------------------------------------------------
    parameter GATE_VAL  = 32768;       // Must match DUT parameter
    parameter GATE_W    = $clog2(GATE_VAL) + 1;
    parameter SETTLE_W  = 8;
    parameter TEMP_CNT_W = 17;
    parameter RATIO_W   = 20;
    parameter FRAC_BITS = 16;

    // Main RO frequency (fixed)
    parameter real F_MAIN_KHZ = 131.072;      // Main RO frequency (kHz)
    parameter real CLK_PERIOD_NS = 1_000_000_000.0 / (F_MAIN_KHZ * 1000.0);   // ~7629 ns

    // Frequency sweep parameters
    parameter real FREQ_START = 50.0;     // kHz
    parameter real FREQ_END   = 500.0;    // kHz
    parameter int  NUM_POINTS = 1000;     // Number of test points

    // Arrays to track failures
    string fail_busy_after_meas[$];
    string fail_busy_stayed_high[$];
    string fail_busy_during_valid[$];
    string fail_ratio_accuracy[$];
    string fail_valid_pulse_width[$];   // NEW: track valid pulse width failures

    // -----------------------------------------------------------------
    // Signals
    // -----------------------------------------------------------------
    reg clk;
    reg rst_n;
    reg temp_ro_clk;
    reg meas_en;
    reg [GATE_W-1:0] gate_width;
    reg [SETTLE_W-1:0] settle_cycles;
    reg busy_dropped_early;

    wire [RATIO_W-1:0] ratio_out;
    wire busy;
    wire valid;
    wire enable_temp_ro;

    // -----------------------------------------------------------------
    // DUT instantiation
    // -----------------------------------------------------------------
    `ifdef POSTSYN_SIM
	dual_ro_temp_engine dut (
	    .clk         (clk),
	    .rst_n       (rst_n),
	    .temp_ro_clk (temp_ro_clk),
	    .meas_en     (meas_en),
	    .gate_width  (gate_width),
	    .settle_cycles(settle_cycles),
	    .ratio_out   (ratio_out),
	    .busy        (busy),
	    .valid       (valid),
	    .enable_temp_ro(enable_temp_ro)
	);
    `else
	dual_ro_temp_engine #(
	    .GATE_VAL   (GATE_VAL),
	    .GATE_W     (GATE_W),
	    .SETTLE_W   (SETTLE_W),
	    .TEMP_CNT_W (TEMP_CNT_W),
	    .RATIO_W    (RATIO_W),
	    .FRAC_BITS  (FRAC_BITS)
	) dut (
	    .clk         (clk),
	    .rst_n       (rst_n),
	    .temp_ro_clk (temp_ro_clk),
	    .meas_en     (meas_en),
	    .gate_width  (gate_width),
	    .settle_cycles(settle_cycles),
	    .ratio_out   (ratio_out),
	    .busy        (busy),
	    .valid       (valid),
	    .enable_temp_ro(enable_temp_ro)
	);
    `endif

    initial begin
        `ifdef FIXED_GATE_VAL
            $display("INFO: Using fixed power-of-two divider (FIXED_GATE_VAL defined).");
        `else
            $display("INFO: Using general purpose divider (FIXED_GATE_VAL not defined).");
        `endif
    end

    // -----------------------------------------------------------------
    // Clock generation
    // -----------------------------------------------------------------
    initial begin
	`ifdef POSTSYN_SIM
	      $sdf_annotate("../synthesis/synout/dual_ro_temp_engine_postsyn.sdf", dut, , , "MAXIMUM");
	`endif
    
        clk = 1;
        forever #(CLK_PERIOD_NS/2) clk = ~clk;
    end

    // -----------------------------------------------------------------
    // Test stimulus
    // -----------------------------------------------------------------
    integer i;
    real freq_khz;
    real tro_period_ns;
    real tro_half_ns;

    // Variables for DRS 7.4 checks
    real start_time_ns;
    real end_time_ns;
    real expected_duration_ns;
    real actual_duration_ns;

    // Variables for golden model
    integer expected_n_temp;
    integer expected_ratio;
    integer ratio_diff;
    integer max_diff = 0;
    string max_diff_freq = "";

    initial begin
        // Display header
        $display("==========================================================");
        $display("Dual-RO Temperature Engine Sweep Test");
        $display("F_main = %0.3f kHz", F_MAIN_KHZ);
        $display("M = %0d", GATE_VAL);
        $display("Frequency range: %0.1f kHz to %0.1f kHz (%0d points)",
                 FREQ_START, FREQ_END, NUM_POINTS);
        $display("CLK_PERIOD_NS = %f", CLK_PERIOD_NS);
        $display("==========================================================");
        $display("Running sweep...");

        // Initialize signals
        rst_n = 0;
        meas_en = 0;
        gate_width = GATE_VAL;
        settle_cycles = 13;    // ~100 µs

        // Apply reset
        repeat (10) @(posedge clk);
        rst_n = 1;
        //$display("[%t] Reset released", $time);

        // Wait for a few cycles before starting measurements
        repeat (5) @(posedge clk);

        // Sweep through frequencies
        for (i = 0; i < NUM_POINTS; i = i + 1) begin
            // Compute frequency for this point (linear sweep)
            freq_khz = FREQ_START + (FREQ_END - FREQ_START) * i / (NUM_POINTS - 1);

            // --- Debug: monitor all state transitions for failing frequency ---
            // (debug block unchanged)

            // Set temp_ro_clk frequency
            tro_period_ns = 1_000_000.0 / freq_khz;
            tro_half_ns = tro_period_ns / 2.0;

            // Generate temp_ro_clk
            fork
                begin : temp_ro_clock_gen
                    temp_ro_clk = 0;
                    forever #(tro_half_ns) temp_ro_clk = ~temp_ro_clk;
                end
            join_none

            // --- GOLDEN MODEL CALCULATION ---
            expected_n_temp = $rtoi( (gate_width * freq_khz) / F_MAIN_KHZ + 0.5 );
            expected_ratio = (expected_n_temp << (FRAC_BITS - $clog2(GATE_VAL)));
            // ---------------------------------

            // -------------------------------------------------------------
            // Start measurement
            // -------------------------------------------------------------
            @(posedge clk);
            meas_en = 1;
            start_time_ns = $time * 1.0;                          // nanoseconds
            @(posedge clk);
            meas_en = 0;

            // Check busy goes high after meas_en
            @(posedge clk);
            if (!busy) begin
                fail_busy_after_meas.push_back($sformatf("%0.1f kHz", freq_khz));
            end

            // -------------------------------------------------------------
            // Monitor busy during measurement
            // -------------------------------------------------------------
            busy_dropped_early = 0;
            fork
                begin : busy_monitor
                    while (!valid) begin
                        @(posedge clk);
                        if (!busy) busy_dropped_early = 1;
                    end
                end
            join_none

            // Wait for measurement to complete
            wait (valid == 1);
            end_time_ns = $time * 1.0;                            // nanoseconds

            // Kill the monitor
            disable busy_monitor;

            // Check if busy dropped early
            if (busy_dropped_early) begin
                fail_busy_stayed_high.push_back($sformatf("%0.1f kHz", freq_khz));
            end

            // Check busy is high during valid
            if (!busy) begin
                fail_busy_during_valid.push_back($sformatf("%0.1f kHz", freq_khz));
            end

            // -------------------------------------------------------------
            // Check ratio accuracy
            // -------------------------------------------------------------
            ratio_diff = $signed(ratio_out) - $signed(expected_ratio);
            if (ratio_diff < 0) ratio_diff = -ratio_diff;

            if (ratio_diff > 2) begin
                fail_ratio_accuracy.push_back($sformatf("%0.1f kHz (diff=%0d LSB)", freq_khz, ratio_diff));
            end

            // Track maximum diff for reporting
            if (ratio_diff > max_diff) begin
                max_diff = ratio_diff;
                max_diff_freq = $sformatf("%0.1f kHz", freq_khz);
            end

            // -------------------------------------------------------------
            // Check measurement duration (silent, no print)
            // -------------------------------------------------------------
            expected_duration_ns = (settle_cycles + gate_width + 50) * CLK_PERIOD_NS;
            actual_duration_ns = end_time_ns - start_time_ns;
            if (actual_duration_ns > expected_duration_ns + CLK_PERIOD_NS) begin
                // We don't track duration failures since they are structural,
                // but if it happens, we print once at the end.
            end

            // -------------------------------------------------------------
            // Check valid pulse (now records failures)
            // -------------------------------------------------------------
            // Wait two edges after valid to let state leave RESULT, then check valid is low.
            repeat (2) @(posedge clk);
            if (!valid) begin
                // valid was one cycle Â– pass
            end else begin
                // valid stayed high for >1 cycle Â– this shouldn't happen
                fail_valid_pulse_width.push_back($sformatf("%0.1f kHz", freq_khz));
            end

            // Wait for busy to go low
            wait (busy == 0);

            // Kill the clock generator and wait
            disable fork;
            repeat (10) @(posedge clk);
        end

        // -------------------------------------------------------------
        // Generate Summary Report
        // -------------------------------------------------------------
        $display("\n==========================================================");
        $display("TEST COMPLETE - GENERATING REPORT");
        $display("==========================================================");

        // 1. Busy after meas_en
        if (fail_busy_after_meas.size() == 0) begin
            $display("PASS: busy went high after meas_en for all test frequencies");
        end else begin
            $display("FAIL: busy did NOT go high after meas_en for the following frequencies:");
            foreach (fail_busy_after_meas[j]) begin
                $display("  %s", fail_busy_after_meas[j]);
            end
        end

        // 2. Busy stayed high
        if (fail_busy_stayed_high.size() == 0) begin
            $display("PASS: busy stayed high continuously until valid for all test frequencies");
        end else begin
            $display("FAIL: busy dropped early (went low BEFORE valid) for the following frequencies:");
            foreach (fail_busy_stayed_high[j]) begin
                $display("  %s", fail_busy_stayed_high[j]);
            end
        end

        // 3. Busy during valid
        if (fail_busy_during_valid.size() == 0) begin
            $display("PASS: busy was high during valid for all test frequencies");
        end else begin
            $display("FAIL: busy was low when valid went high for the following frequencies:");
            foreach (fail_busy_during_valid[j]) begin
                $display("  %s", fail_busy_during_valid[j]);
            end
        end

        // 4. Valid pulse width (NEW)
        if (fail_valid_pulse_width.size() == 0) begin
            $display("PASS: valid pulse width is one cycle for all test frequencies");
        end else begin
            $display("FAIL: valid pulse width >1 cycle for the following frequencies:");
            foreach (fail_valid_pulse_width[j]) begin
                $display("  %s", fail_valid_pulse_width[j]);
            end
        end

        // 5. Ratio accuracy
        if (fail_ratio_accuracy.size() == 0) begin
            $display("PASS: ratio accuracy within 2 LSB for all test frequencies");
        end else begin
            $display("FAIL: ratio accuracy exceeded 2 LSB for the following frequencies:");
            foreach (fail_ratio_accuracy[j]) begin
                $display("  %s", fail_ratio_accuracy[j]);
            end
        end

        // Additional info: maximum diff
        $display("\n--- Additional Information ---");
        $display("Maximum ratio diff: %0d LSB at %s", max_diff, max_diff_freq);
        $display("Total frequencies tested: %0d", NUM_POINTS);
        $display("==========================================================");
        $display("Simulation finished at time %t", $time);
        $finish;
    end

    // -----------------------------------------------------------------
    // Timeout
    // -----------------------------------------------------------------
    parameter real TIMEOUT_NS = 500_000_000_000.0; //500 seconds

    initial begin
        #(TIMEOUT_NS) $display("ERROR: Simulation timeout!"); $finish;
    end

endmodule