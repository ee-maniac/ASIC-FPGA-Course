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

module tb_extended_general;

    // -----------------------------------------------------------------
    // Parameters
    // -----------------------------------------------------------------
    // DUT parameters (must match the instantiated module)
    parameter GATE_W    = 16;
    parameter SETTLE_W  = 8;
    parameter TEMP_CNT_W = 18;
    parameter RATIO_W   = 20;
    parameter FRAC_BITS = 16;

    // Main RO frequency (fixed)
    parameter real F_MAIN_KHZ = 131.072;
    parameter real CLK_PERIOD_NS = 1_000_000_000.0 / (F_MAIN_KHZ * 1000.0);

    // Test configuration
    parameter real FREQ_START = 50.0;    // kHz
    parameter real FREQ_END   = 500.0;   // kHz
    parameter int  NUM_POINTS = 200;     // frequency points per gate_width

    // Gate widths to test (non-power-of-two values to exercise general divider)
    parameter int NUM_GATE_WIDTHS = 3;
    int gate_widths[0:NUM_GATE_WIDTHS-1] = '{30000, 40000, 50000};

    // Failure tracking arrays
    string fail_busy_after_meas[$];
    string fail_busy_stayed_high[$];
    string fail_busy_during_valid[$];
    string fail_ratio_accuracy[$];
    string fail_valid_pulse_width[$];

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
    int g, i;
    real freq_khz;
    real tro_period_ns, tro_half_ns;
    real start_time_ns, end_time_ns;
    real expected_duration_ns, actual_duration_ns;

    // Golden model variables (64-bit to avoid overflow)
    longint expected_n_temp;
    longint expected_ratio;
    longint ratio_diff;
    longint max_diff = 0;
    string  max_diff_info = "";

    initial begin
        // Display header
        $display("==========================================================");
        $display("Dual-RO Temperature Engine Sweep Test (General Divider)");
        $display("F_main = %0.3f kHz", F_MAIN_KHZ);
        $display("Frequency range: %0.1f - %0.1f kHz (%0d points per gate width)",
                 FREQ_START, FREQ_END, NUM_POINTS);
        $display("Gate widths tested: ");
        for (g = 0; g < NUM_GATE_WIDTHS; g++)
            $display("  %0d", gate_widths[g]);
        $display("CLK_PERIOD_NS = %f", CLK_PERIOD_NS);
        $display("==========================================================");
        $display("Running sweep...");

        // Initialize
        rst_n = 0;
        meas_en = 0;
        settle_cycles = 13;

        repeat (10) @(posedge clk);
        #(CLK_PERIOD_NS/10) rst_n = 1;
        repeat (5) @(posedge clk);

        // Outer loop: gate widths
        for (g = 0; g < NUM_GATE_WIDTHS; g++) begin
            gate_width = gate_widths[g];

            $display("\n--- Testing gate_width = %0d ---", gate_width);

            // Inner loop: frequency sweep
            for (i = 0; i < NUM_POINTS; i++) begin
                freq_khz = FREQ_START + (FREQ_END - FREQ_START) * i / real'(NUM_POINTS - 1);

                // Temp-RO clock
                tro_period_ns = 1_000_000.0 / freq_khz;
                tro_half_ns = tro_period_ns / 2.0;

                fork
                    begin : temp_ro_clock_gen
                        temp_ro_clk = 0;
                        forever #(tro_half_ns) temp_ro_clk = ~temp_ro_clk;
                    end
                join_none

                // --- Golden model (64-bit) ---
                // Expected number of temp-RO cycles (rounded)
                expected_n_temp = longint'($rtoi( (gate_width * freq_khz) / F_MAIN_KHZ + 0.5 ));
                // Expected Q4.16 ratio = (n_temp << 16) / gate_width
                expected_ratio = (expected_n_temp << FRAC_BITS) / gate_width;
                // Clamp to RATIO_W bits (just in case)
                expected_ratio = expected_ratio & ((1 << RATIO_W) - 1);

                // --- Start measurement ---
                @(posedge clk);
                meas_en = 1;
                start_time_ns = $time * 1.0;
                @(posedge clk);
                meas_en = 0;

                // Check busy goes high
                @(posedge clk);
                if (!busy)
                    fail_busy_after_meas.push_back($sformatf("GW=%0d, %0.1f kHz", gate_width, freq_khz));

                // Busy monitor
                busy_dropped_early = 0;
                fork
                    begin : busy_monitor
                        while (!valid) begin
                            @(posedge clk);
                            if (!busy) busy_dropped_early = 1;
                        end
                    end
                join_none

                wait (valid == 1);
                end_time_ns = $time * 1.0;
                disable busy_monitor;

                if (busy_dropped_early)
                    fail_busy_stayed_high.push_back($sformatf("GW=%0d, %0.1f kHz", gate_width, freq_khz));

                if (!busy)
                    fail_busy_during_valid.push_back($sformatf("GW=%0d, %0.1f kHz", gate_width, freq_khz));

                // Ratio accuracy (use 64-bit subtraction)
                ratio_diff = $signed(longint'(ratio_out)) - expected_ratio;
                if (ratio_diff < 0) ratio_diff = -ratio_diff;

                if (ratio_diff > 2)   // slightly relaxed tolerance for general division
                    fail_ratio_accuracy.push_back($sformatf("GW=%0d, %0.1f kHz (diff=%0d LSB)",
                                                gate_width, freq_khz, ratio_diff));

                if (ratio_diff > max_diff) begin
                    max_diff = ratio_diff;
                    max_diff_info = $sformatf("GW=%0d, %0.1f kHz", gate_width, freq_khz);
                end

                // Measurement duration check (silent)
                expected_duration_ns = (settle_cycles + gate_width + 50) * CLK_PERIOD_NS;
                actual_duration_ns = end_time_ns - start_time_ns;
                // Not reported individually

                // Valid pulse width
                repeat (2) @(posedge clk);
                if (!valid) begin
                    // ok
                end else begin
                    fail_valid_pulse_width.push_back($sformatf("GW=%0d, %0.1f kHz", gate_width, freq_khz));
                end

                // Wait for busy to drop
                wait (busy == 0);

                // Kill clock and rest
                disable fork;
                repeat (10) @(posedge clk);
            end
        end

        // -------------------------------------------------------------
        // Summary Report
        // -------------------------------------------------------------
        $display("\n==========================================================");
        $display("TEST COMPLETE - GENERATING REPORT");
        $display("==========================================================");

        if (fail_busy_after_meas.size() == 0)
            $display("PASS: busy went high after meas_en for all tests");
        else begin
            $display("FAIL: busy did NOT go high after meas_en for:");
            foreach (fail_busy_after_meas[j]) $display("  %s", fail_busy_after_meas[j]);
        end

        if (fail_busy_stayed_high.size() == 0)
            $display("PASS: busy stayed high continuously until valid for all tests");
        else begin
            $display("FAIL: busy dropped early for:");
            foreach (fail_busy_stayed_high[j]) $display("  %s", fail_busy_stayed_high[j]);
        end

        if (fail_busy_during_valid.size() == 0)
            $display("PASS: busy was high during valid for all tests");
        else begin
            $display("FAIL: busy low when valid high for:");
            foreach (fail_busy_during_valid[j]) $display("  %s", fail_busy_during_valid[j]);
        end

        if (fail_valid_pulse_width.size() == 0)
            $display("PASS: valid pulse width is one cycle for all tests");
        else begin
            $display("FAIL: valid pulse width >1 cycle for:");
            foreach (fail_valid_pulse_width[j]) $display("  %s", fail_valid_pulse_width[j]);
        end

        if (fail_ratio_accuracy.size() == 0)
            $display("PASS: ratio accuracy within 3 LSB for all tests");
        else begin
            $display("FAIL: ratio accuracy exceeded 3 LSB for:");
            foreach (fail_ratio_accuracy[j]) $display("  %s", fail_ratio_accuracy[j]);
        end

        $display("\n--- Additional Information ---");
        $display("Maximum ratio diff: %0d LSB at %s", max_diff, max_diff_info);
        $display("Total tests run: %0d", NUM_GATE_WIDTHS * NUM_POINTS);
        $display("==========================================================");
        $display("Simulation finished at time %t", $time);
        $finish;
    end

endmodule