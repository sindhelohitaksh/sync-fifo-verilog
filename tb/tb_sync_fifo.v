`timescale 1ns/1ps

// M1 Synchronous FIFO Self-Checking Testbench (follows M0 harness template)
// Covers:
//   - Reset state (DEPTH=16 and DEPTH=4)
//   - M1 worked example trace
//   - Fill to DEPTH (exact full assertion)
//   - Overflow protection & full drain
//   - Underflow protection (rd_data and count unchanged)
//   - Simultaneous read+write at empty, middle, and full
//   - Pointer wrap (> 2*DEPTH pushes and pops)
//   - Mid-operation reset (partial and full+wrapped)
//   - 10,000-cycle random scoreboard at DEPTH=16 and DEPTH=4

module tb_sync_fifo;

    // -------------------------------------------------------------------------
    // Parameters & configuration
    // -------------------------------------------------------------------------
    localparam DATA_W = 8;
    localparam D16    = 16;
    localparam A16    = $clog2(D16);
    localparam D4     = 4;
    localparam A4     = $clog2(D4);

`ifdef TIMEOUT_CYCLES
    localparam integer TIMEOUT_LIMIT = `TIMEOUT_CYCLES;
`else
    localparam integer TIMEOUT_LIMIT = 100000;
`endif

    integer seed      = 1;
    integer rng_state = 1;
    integer err_cnt   = 0;

    // -------------------------------------------------------------------------
    // Shared clock (10 ns period, 100 MHz)
    // -------------------------------------------------------------------------
    reg clk;
    initial clk = 1'b0;
    always #5 clk = ~clk;

    // -------------------------------------------------------------------------
    // Watchdog timer
    // -------------------------------------------------------------------------
    initial begin
        repeat (TIMEOUT_LIMIT) @(posedge clk);
        $display("TEST FAILED: timeout after %0d cycles", TIMEOUT_LIMIT);
        $finish;
    end

    // -------------------------------------------------------------------------
    // DUT #1: DEPTH = 16 (default spec)
    // -------------------------------------------------------------------------
    reg                rst_n16;
    reg                wr_en16;
    reg  [DATA_W-1:0]  wr_data16;
    reg                rd_en16;
    wire [DATA_W-1:0]  rd_data16;
    wire               full16;
    wire               empty16;
    wire [A16:0]       count16;

    sync_fifo #(
        .DATA_W(DATA_W),
        .DEPTH (D16)
    ) dut16 (
        .clk     (clk),
        .rst_n   (rst_n16),
        .wr_en   (wr_en16),
        .wr_data (wr_data16),
        .rd_en   (rd_en16),
        .rd_data (rd_data16),
        .full    (full16),
        .empty   (empty16),
        .count   (count16)
    );

    // -------------------------------------------------------------------------
    // DUT #2: DEPTH = 4 (hits full/empty/wrap frequently)
    // -------------------------------------------------------------------------
    reg                rst_n4;
    reg                wr_en4;
    reg  [DATA_W-1:0]  wr_data4;
    reg                rd_en4;
    wire [DATA_W-1:0]  rd_data4;
    wire               full4;
    wire               empty4;
    wire [A4:0]        count4;

    sync_fifo #(
        .DATA_W(DATA_W),
        .DEPTH (D4)
    ) dut4 (
        .clk     (clk),
        .rst_n   (rst_n4),
        .wr_en   (wr_en4),
        .wr_data (wr_data4),
        .rd_en   (rd_en4),
        .rd_data (rd_data4),
        .full    (full4),
        .empty   (empty4),
        .count   (count4)
    );

    // -------------------------------------------------------------------------
    // Software reference queues (shift-array style, distinct from RTL pointers)
    // -------------------------------------------------------------------------
    reg [DATA_W-1:0] sw_q16 [0:D16-1];
    integer          sw_cnt16;
    reg [DATA_W-1:0] exp_rd16;
    reg [DATA_W-1:0] prev_rd16;
    reg              exp_rd_valid16;

    reg [DATA_W-1:0] sw_q4 [0:D4-1];
    integer          sw_cnt4;
    reg [DATA_W-1:0] exp_rd4;
    reg [DATA_W-1:0] prev_rd4;
    reg              exp_rd_valid4;

    // -------------------------------------------------------------------------
    // M0 check task: prints first mismatch with $time and increments err_cnt
    // -------------------------------------------------------------------------
    task automatic check;
        input [63:0]      expected;
        input [63:0]      actual;
        input [8*64-1:0]  label;
        begin
            if (expected !== actual) begin
                if (err_cnt == 0) begin
                    $display("FIRST MISMATCH @ %0t [%0s]: expected=0x%0h (%0d), actual=0x%0h (%0d)",
                             $time, label, expected, expected, actual, actual);
                end
                err_cnt = err_cnt + 1;
            end
        end
    endtask

    // -------------------------------------------------------------------------
    // Named test summary reporter
    // -------------------------------------------------------------------------
    task automatic report_test;
        input [8*64-1:0] test_name;
        input integer    errs_before;
        integer delta;
        begin
            delta = err_cnt - errs_before;
            if (delta == 0) begin
                $display("[PASS] %0s", test_name);
            end else begin
                $display("[FAIL] %0s (%0d errors)", test_name, delta);
            end
        end
    endtask

    // -------------------------------------------------------------------------
    // Step & check one cycle on DUT16: drive on negedge, sample after posedge
    // -------------------------------------------------------------------------
    task automatic step16;
        input              t_rst_n;
        input              t_wr_en;
        input [DATA_W-1:0] t_wr_data;
        input              t_rd_en;
        input [8*64-1:0]   tag;
        integer i;
        reg do_wr, do_rd;
        begin
            @(negedge clk);
            rst_n16   = t_rst_n;
            wr_en16   = t_wr_en;
            wr_data16 = t_wr_data;
            rd_en16   = t_rd_en;

            if (!t_rst_n) begin
                sw_cnt16       = 0;
                exp_rd16       = {DATA_W{1'b0}};
                prev_rd16      = {DATA_W{1'b0}};
                exp_rd_valid16 = 1'b0;
            end else begin
                do_wr = t_wr_en && (sw_cnt16 < D16);
                do_rd = t_rd_en && (sw_cnt16 > 0);

                if (do_rd) begin
                    exp_rd16       = sw_q16[0];
                    prev_rd16      = exp_rd16;
                    exp_rd_valid16 = 1'b1;
                    for (i = 0; i < sw_cnt16 - 1; i = i + 1)
                        sw_q16[i] = sw_q16[i + 1];
                    sw_cnt16 = sw_cnt16 - 1;
                end else begin
                    exp_rd_valid16 = 1'b0;
                end

                if (do_wr) begin
                    sw_q16[sw_cnt16] = t_wr_data;
                    sw_cnt16         = sw_cnt16 + 1;
                end
            end

            @(posedge clk);
            #1;

            check((sw_cnt16 == 0)   ? 64'd1 : 64'd0, {63'd0, empty16}, {tag, "_empty"});
            check((sw_cnt16 == D16) ? 64'd1 : 64'd0, {63'd0, full16},  {tag, "_full"});
            check(sw_cnt16,                          count16,          {tag, "_count"});
            if (exp_rd_valid16) begin
                check(exp_rd16, rd_data16, {tag, "_rd_data"});
            end else begin
                check(prev_rd16, rd_data16, {tag, "_rd_hold"});
            end
        end
    endtask

    // -------------------------------------------------------------------------
    // Step & check one cycle on DUT4: drive on negedge, sample after posedge
    // -------------------------------------------------------------------------
    task automatic step4;
        input              t_rst_n;
        input              t_wr_en;
        input [DATA_W-1:0] t_wr_data;
        input              t_rd_en;
        input [8*64-1:0]   tag;
        integer i;
        reg do_wr, do_rd;
        begin
            @(negedge clk);
            rst_n4   = t_rst_n;
            wr_en4   = t_wr_en;
            wr_data4 = t_wr_data;
            rd_en4   = t_rd_en;

            if (!t_rst_n) begin
                sw_cnt4       = 0;
                exp_rd4       = {DATA_W{1'b0}};
                prev_rd4      = {DATA_W{1'b0}};
                exp_rd_valid4 = 1'b0;
            end else begin
                do_wr = t_wr_en && (sw_cnt4 < D4);
                do_rd = t_rd_en && (sw_cnt4 > 0);

                if (do_rd) begin
                    exp_rd4       = sw_q4[0];
                    prev_rd4      = exp_rd4;
                    exp_rd_valid4 = 1'b1;
                    for (i = 0; i < sw_cnt4 - 1; i = i + 1)
                        sw_q4[i] = sw_q4[i + 1];
                    sw_cnt4 = sw_cnt4 - 1;
                end else begin
                    exp_rd_valid4 = 1'b0;
                end

                if (do_wr) begin
                    sw_q4[sw_cnt4] = t_wr_data;
                    sw_cnt4        = sw_cnt4 + 1;
                end
            end

            @(posedge clk);
            #1;

            check((sw_cnt4 == 0)  ? 64'd1 : 64'd0, {63'd0, empty4}, {tag, "_empty"});
            check((sw_cnt4 == D4) ? 64'd1 : 64'd0, {63'd0, full4},  {tag, "_full"});
            check(sw_cnt4,                         count4,          {tag, "_count"});
            if (exp_rd_valid4) begin
                check(exp_rd4, rd_data4, {tag, "_rd_data"});
            end else begin
                check(prev_rd4, rd_data4, {tag, "_rd_hold"});
            end
        end
    endtask

    // -------------------------------------------------------------------------
    // Main test sequence
    // -------------------------------------------------------------------------
    integer         k, err_before, fill_rem, drain_rem;
    reg [8*128-1:0] vcd_path;
    reg [DATA_W-1:0] saved_rd;
    reg             r_wr, r_rd;
    reg [DATA_W-1:0] r_data;

    initial begin
        if (!$value$plusargs("seed=%d", seed))
            seed = 1;
        rng_state = seed;

        if (!$value$plusargs("vcd=%s", vcd_path))
            vcd_path = "build/dump.vcd";

        $dumpfile(vcd_path);
        $dumpvars(0, tb_sync_fifo);

        // Initialize signals
        rst_n16 = 1'b0; wr_en16 = 1'b0; wr_data16 = 8'h00; rd_en16 = 1'b0;
        rst_n4  = 1'b0; wr_en4  = 1'b0; wr_data4  = 8'h00; rd_en4  = 1'b0;
        sw_cnt16 = 0; exp_rd16 = 8'h00; prev_rd16 = 8'h00; exp_rd_valid16 = 1'b0;
        sw_cnt4  = 0; exp_rd4  = 8'h00; prev_rd4  = 8'h00; exp_rd_valid4  = 1'b0;

        // 1. Reset state (DEPTH=16 & DEPTH=4)
        err_before = err_cnt;
        step16(1'b0, 1'b0, 8'h00, 1'b0, "T1_rst16");
        step16(1'b0, 1'b0, 8'h00, 1'b0, "T1_rst16_hold");
        step4 (1'b0, 1'b0, 8'h00, 1'b0, "T1_rst4");
        report_test("T1 Reset state (DEPTH=16 & DEPTH=4)", err_before);

        // 2. Worked example from M1 spec (DEPTH=16)
        err_before = err_cnt;
        step16(1'b1, 1'b1, 8'hA1, 1'b0, "T2_wx1");
        step16(1'b1, 1'b1, 8'hB2, 1'b0, "T2_wx2");
        step16(1'b1, 1'b0, 8'h00, 1'b1, "T2_wx3");
        step16(1'b1, 1'b0, 8'h00, 1'b1, "T2_wx4");
        saved_rd = rd_data16;
        step16(1'b1, 1'b0, 8'h00, 1'b1, "T2_wx5_underflow");
        check(saved_rd, rd_data16, "T2_wx5_rd_unchanged");
        report_test("T2 Worked example trace", err_before);

        // 3. Fill to DEPTH: full rises on exactly the DEPTH-th write
        err_before = err_cnt;
        for (k = 0; k < D16 - 1; k = k + 1) begin
            step16(1'b1, 1'b1, 8'h10 + k[7:0], 1'b0, "T3_fill_pre");
            check(64'd0, {63'd0, full16}, "T3_not_full_early");
        end
        step16(1'b1, 1'b1, 8'h10 + (D16 - 1), 1'b0, "T3_fill_last");
        check(64'd1, {63'd0, full16}, "T3_full_exact");
        report_test("T3 Fill to DEPTH=16", err_before);

        // 4. Overflow attempt: extra write ignored, read all back intact
        err_before = err_cnt;
        step16(1'b1, 1'b1, 8'hEE, 1'b0, "T4_overflow_wr1");
        step16(1'b1, 1'b1, 8'hFF, 1'b0, "T4_overflow_wr2");
        for (k = 0; k < D16; k = k + 1) begin
            step16(1'b1, 1'b0, 8'h00, 1'b1, "T4_drain");
        end
        check(64'd1, {63'd0, empty16}, "T4_drained_empty");
        report_test("T4 Overflow protection and drain", err_before);

        // 5. Underflow check: rd_en on empty leaves count and rd_data unchanged
        err_before = err_cnt;
        saved_rd = rd_data16;
        step16(1'b1, 1'b0, 8'h00, 1'b1, "T5_underflow1");
        check(saved_rd, rd_data16, "T5_rd_unchanged1");
        step16(1'b1, 1'b0, 8'h00, 1'b1, "T5_underflow2");
        check(saved_rd, rd_data16, "T5_rd_unchanged2");
        report_test("T5 Underflow protection", err_before);

        // 6. Simultaneous R+W at empty, middle, and full (bounded loops)
        err_before = err_cnt;
        saved_rd = rd_data16;
        step16(1'b1, 1'b1, 8'h5A, 1'b1, "T6_sim_at_empty");
        check(saved_rd, rd_data16, "T6_sim_empty_rd_unchanged");
        step16(1'b1, 1'b1, 8'h6B, 1'b1, "T6_sim_mid_1");
        step16(1'b1, 1'b1, 8'h7C, 1'b1, "T6_sim_mid_2");
        fill_rem = D16 - sw_cnt16;
        for (k = 0; k < fill_rem; k = k + 1) begin
            step16(1'b1, 1'b1, 8'h80 + k[7:0], 1'b0, "T6_fill_for_full");
        end
        step16(1'b1, 1'b1, 8'hDE, 1'b1, "T6_sim_at_full");
        drain_rem = sw_cnt16;
        for (k = 0; k < drain_rem; k = k + 1) begin
            step16(1'b1, 1'b0, 8'h00, 1'b1, "T6_drain_verify");
            if (rd_data16 == 8'hDE) begin
                check(64'd0, 64'd1, "T6_full_sim_overwrote");
            end
        end
        report_test("T6 Simultaneous R+W (empty/mid/full)", err_before);

        // 7. Pointer wrap (> 2*DEPTH = 32+ pushes and pops)
        err_before = err_cnt;
        for (k = 0; k < (2 * D16 + 7); k = k + 1) begin
            step16(1'b1, 1'b1, k[7:0] ^ 8'hA5, 1'b0, "T7_wrap_push");
            step16(1'b1, 1'b0, 8'h00,          1'b1, "T7_wrap_pop");
        end
        for (k = 0; k < 4; k = k + 1) begin
            repeat (12) step16(1'b1, 1'b1, $random(rng_state) & 8'hFF, 1'b0, "T7_burst_push");
            repeat (12) step16(1'b1, 1'b0, 8'h00,                       1'b1, "T7_burst_pop");
        end
        report_test("T7 Pointer wrap (>2*DEPTH)", err_before);

        // 8. Mid-operation reset (partially full and full+wrapped)
        err_before = err_cnt;
        repeat (5) step16(1'b1, 1'b1, $random(rng_state) & 8'hFF, 1'b0, "T8_pre_rst");
        step16(1'b0, 1'b1, 8'h99, 1'b1, "T8_mid_rst");
        repeat (6) step16(1'b1, 1'b1, $random(rng_state) & 8'hFF, 1'b0, "T8_wrap_w");
        repeat (6) step16(1'b1, 1'b0, 8'h00,                       1'b1, "T8_wrap_r");
        repeat (D16) step16(1'b1, 1'b1, $random(rng_state) & 8'hFF, 1'b0, "T8_fill_full");
        step16(1'b0, 1'b1, 8'h77, 1'b1, "T8_full_rst");
        step16(1'b1, 1'b1, 8'h3C, 1'b0, "T8_post_rst_wr");
        step16(1'b1, 1'b0, 8'h00, 1'b1, "T8_post_rst_rd");
        step16(1'b1, 1'b0, 8'h00, 1'b1, "T8_post_rst_underflow");
        report_test("T8 Mid-operation reset", err_before);

        // 9. Random 10,000 cycles on DEPTH=16
        err_before = err_cnt;
        step16(1'b0, 1'b0, 8'h00, 1'b0, "T9_rst16");
        for (k = 0; k < 10000; k = k + 1) begin
            r_wr   = ($random(rng_state) & 1);
            r_rd   = ($random(rng_state) & 1);
            r_data = $random(rng_state) & 8'hFF;
            step16(1'b1, r_wr, r_data, r_rd, "T9_rand16");
        end
        report_test("T9 Random 10000 cycles (DEPTH=16)", err_before);

        // 10. Directed + Random 10,000 cycles on DEPTH=4
        err_before = err_cnt;
        step4(1'b0, 1'b0, 8'h00, 1'b0, "T10_rst4");
        for (k = 0; k < D4; k = k + 1)
            step4(1'b1, 1'b1, 8'hC0 + k[7:0], 1'b0, "T10_fill4");
        step4(1'b1, 1'b1, 8'hFE, 1'b0, "T10_ovf4");
        step4(1'b1, 1'b1, 8'hFD, 1'b1, "T10_sim_full4");
        drain_rem = sw_cnt4;
        for (k = 0; k < drain_rem; k = k + 1)
            step4(1'b1, 1'b0, 8'h00, 1'b1, "T10_drain4");
        step4(1'b1, 1'b1, 8'h42, 1'b1, "T10_sim_empty4");
        step4(1'b1, 1'b0, 8'h00, 1'b1, "T10_rd_42");
        for (k = 0; k < 10000; k = k + 1) begin
            r_wr   = ($random(rng_state) & 1);
            r_rd   = ($random(rng_state) & 1);
            r_data = $random(rng_state) & 8'hFF;
            step4(1'b1, r_wr, r_data, r_rd, "T10_rand4");
        end
        report_test("T10 Corner + Random 10000 cycles (DEPTH=4)", err_before);

        // ---------------------------------------------------------------------
        // Single verdict at end
        // ---------------------------------------------------------------------
        if (err_cnt == 0) begin
            $display("TEST PASSED");
        end else begin
            $display("TEST FAILED: %0d errors (seed=%0d)", err_cnt, seed);
        end
        $finish;
    end

endmodule
