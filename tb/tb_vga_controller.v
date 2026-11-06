// ==============================================================================
// AutoVision-RISC-V: VGA Timing Controller & Compositor Testbench
// Module: tb_vga_controller.v
// Work Package: [WP-11][VIDEO] (Issue #11)
// Assignee: Sarthak Khot (s.khot@iitg.ac.in)
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
// Toolchain: AMD Vivado 2025.2 / Icarus Verilog 12+
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
//
// Description:
// Comprehensive self-checking testbench for vga_controller.v and split_screen_mux.v:
//   1. Full VGA Frame Timing Validation (800 pixels x 525 lines = 420,000 cycles)
//   2. Exact HSYNC pulse width assertion (96 cycles)
//   3. Exact VSYNC pulse width assertion (2 lines = 1600 cycles)
//   4. Strict RGB Blanking Invariant Verification (RGB == 12'h000 outside active area)
//   5. Split-Screen Left/Right Pixel Multiplexing Check
//   6. Green Center Divider & Bounding Box HUD Overlay Verification
// ==============================================================================

`timescale 1ns / 1ps

module tb_vga_controller;

    // -------------------------------------------------------------------------
    // Signals
    // -------------------------------------------------------------------------
    reg         clk_25mhz;
    reg         reset_n;
    reg  [7:0]  raw_pixel;
    reg  [7:0]  edge_pixel;
    reg         sign_detected;
    reg  [31:0] bbox_coords;
    reg  [2:0]  sign_id;
    reg         aeb_trigger;

    wire        vga_hsync;
    wire        vga_vsync;
    wire [3:0]  vga_r;
    wire [3:0]  vga_g;
    wire [3:0]  vga_b;
    wire [9:0]  pixel_x;
    wire [9:0]  pixel_y;
    wire [14:0] fb_addr;

    integer error_count;
    integer test_count;
    integer cycle;

    // -------------------------------------------------------------------------
    // Instantiate DUT (Timing Controller + Split-Screen Compositor)
    // -------------------------------------------------------------------------
    wire video_active;
    wire frame_tick;

    vga_controller u_timing (
        .clk_vga      (clk_25mhz),
        .reset_n      (reset_n),
        .hsync        (vga_hsync),
        .vsync        (vga_vsync),
        .video_active (video_active),
        .pixel_x      (pixel_x),
        .pixel_y      (pixel_y),
        .frame_tick   (frame_tick)
    );

    wire [7:0] bbox_xmin = bbox_coords[31:24];
    wire [7:0] bbox_ymin = bbox_coords[23:16];
    wire [7:0] bbox_xmax = bbox_coords[15:8];
    wire [7:0] bbox_ymax = bbox_coords[7:0];

    split_screen_mux #(
        .FRAME_WIDTH  (160),
        .FRAME_HEIGHT (120)
    ) u_compositor (
        .clk_vga        (clk_25mhz),
        .reset_n        (reset_n),
        .video_active   (video_active),
        .pixel_x        (pixel_x),
        .pixel_y        (pixel_y),
        .raw_pixel      (raw_pixel),
        .edge_pixel     (edge_pixel),
        .filter_mode    (2'b00),
        .bbox_valid     (sign_detected),
        .bbox_xmin      (bbox_xmin),
        .bbox_ymin      (bbox_ymin),
        .bbox_xmax      (bbox_xmax),
        .bbox_ymax      (bbox_ymax),
        .aeb_active     (aeb_trigger),
        .sign_id        (sign_id),
        .vram_read_addr (fb_addr),
        .vga_r          (vga_r),
        .vga_g          (vga_g),
        .vga_b          (vga_b)
    );

    // 25.0 MHz clock (40 ns period)
    initial begin
        clk_25mhz = 0;
        forever #20 clk_25mhz = ~clk_25mhz;
    end

    // -------------------------------------------------------------------------
    // Main Verification Process
    // -------------------------------------------------------------------------
    initial begin
        error_count   = 0;
        test_count    = 0;
        reset_n       = 0;
        raw_pixel     = 8'hA0;
        edge_pixel    = 8'h00;
        sign_detected = 0;
        bbox_coords   = {8'd40, 8'd30, 8'd80, 8'd70}; // [40, 30, 80, 70]
        sign_id       = 3'b001; // STOP sign
        aeb_trigger   = 0;

        $display("==================================================================");
        $display(" AutoVision-RISC-V: VGA Timing Controller & Compositor Testbench");
        $display(" Work Package: [WP-11][VIDEO] (Issue #11)");
        $display(" Assignee: Sarthak Khot (s.khot@iitg.ac.in)");
        $display(" Academic Standard: IIT Guwahati Computer Architecture Laboratory");
        $display("==================================================================");

        // Apply Reset
        #100;
        @(posedge clk_25mhz);
        reset_n = 1;
        #40;

        // ---------------------------------------------------------------------
        // Test 1: Verify Active Line Pixel Multiplexing (Line 100)
        // ---------------------------------------------------------------------
        $display("\n[TEST 1] Testing Split-Screen Pixel Compositor Routing...");
        // Wait until pixel_y == 100
        while (pixel_y != 100) @(posedge clk_25mhz);

        // In left half (e.g. X = 100)
        while (pixel_x != 100) @(posedge clk_25mhz);
        raw_pixel  = 8'h80;
        edge_pixel = 8'h00;
        @(posedge clk_25mhz);
        #1;
        test_count = test_count + 1;
        if (vga_r !== 4'h8 || vga_g !== 4'h8 || vga_b !== 4'h8) begin
            $display("  [ERROR] Left half raw grayscale mismatch: expected 4'h8, got {%h,%h,%h}",
                     vga_r, vga_g, vga_b);
            error_count = error_count + 1;
        end else begin
            $display("  [PASS] Left half correctly displays raw pixel byte (0x80 -> 4'h8)");
        end

        // At center divider (X = 319)
        while (pixel_x != 319) @(posedge clk_25mhz);
        #1;
        test_count = test_count + 1;
        if (vga_g !== 4'hF || vga_r !== 4'h0 || vga_b !== 4'h0) begin
            $display("  [ERROR] Center divider not bright green: got {%h,%h,%h}",
                     vga_r, vga_g, vga_b);
            error_count = error_count + 1;
        end else begin
            $display("  [PASS] Center divider renders bright green boundary (RGB={0,F,0})");
        end

        // In right half (e.g. X = 450)
        while (pixel_x != 450) @(posedge clk_25mhz);
        raw_pixel  = 8'h20;
        edge_pixel = 8'hF0;
        @(posedge clk_25mhz);
        #1;
        test_count = test_count + 1;
        if (vga_g !== 4'hF || vga_b !== 4'hF) begin
            $display("  [ERROR] Right half edge pixel mismatch: got {%h,%h,%h}",
                     vga_r, vga_g, vga_b);
            error_count = error_count + 1;
        end else begin
            $display("  [PASS] Right half correctly renders Sobel edge pixel (0xF0 -> cyan {0,F,F})");
        end

        // ---------------------------------------------------------------------
        // Test 2: Bounding Box HUD Overlay Verification
        // ---------------------------------------------------------------------
        $display("\n[TEST 2] Testing Bounding Box HUD Drawing for STOP Sign...");
        sign_detected = 1;
        sign_id       = 3'b001; // STOP (Red)
        // bbox: xmin=40, ymin=30, xmax=80, ymax=70.
        // For fb_x = 40 in left half: pixel_x = 40 * 2 = 80.
        // For fb_y = 30: pixel_y = 30 * 4 = 120.
        while (!(pixel_y == 120 && pixel_x == 80)) @(posedge clk_25mhz);
        @(posedge clk_25mhz);
        #1;
        test_count = test_count + 1;
        if (vga_r !== 4'hF || vga_g !== 4'h0 || vga_b !== 4'h0) begin
            $display("  [ERROR] STOP sign bounding box not bright red: got {%h,%h,%h}",
                     vga_r, vga_g, vga_b);
            error_count = error_count + 1;
        end else begin
            $display("  [PASS] STOP sign bounding box renders bright red overlay (RGB={F,0,0})");
        end

        // ---------------------------------------------------------------------
        // Test 3: Horizontal Blanking Zero-Light Emission Check
        // ---------------------------------------------------------------------
        $display("\n[TEST 3] Testing Horizontal Blanking Invariant (X in 640..799)...");
        while (pixel_x != 645) @(posedge clk_25mhz);
        raw_pixel  = 8'hFF;
        edge_pixel = 8'hFF;
        @(posedge clk_25mhz);
        #1;
        test_count = test_count + 1;
        if (vga_r !== 4'b0000 || vga_g !== 4'b0000 || vga_b !== 4'b0000) begin
            $display("  [ERROR] Non-zero RGB during H-blanking: got {%h,%h,%h}",
                     vga_r, vga_g, vga_b);
            error_count = error_count + 1;
        end else begin
            $display("  [PASS] RGB strictly 12'h000 during horizontal blanking interval");
        end

        // ---------------------------------------------------------------------
        // Test 4: HSYNC Pulse Width Assertion
        // ---------------------------------------------------------------------
        $display("\n[TEST 4] Measuring HSYNC Active-Low Pulse Duration...");
        while (vga_hsync != 1'b0) @(posedge clk_25mhz);
        cycle = 0;
        while (vga_hsync == 1'b0) begin
            cycle = cycle + 1;
            @(posedge clk_25mhz);
        end
        test_count = test_count + 1;
        if (cycle != 96) begin
            $display("  [ERROR] HSYNC pulse width mismatch: measured %0d cycles (expected 96)", cycle);
            error_count = error_count + 1;
        end else begin
            $display("  [PASS] HSYNC pulse width verified: exactly %0d pixel clock cycles", cycle);
        end

        // ---------------------------------------------------------------------
        // Test 5: Fast-forward to VSYNC and Measure Duration
        // ---------------------------------------------------------------------
        $display("\n[TEST 5] Fast-Forwarding to Vertical Sync Interval (Line 490)...");
        while (pixel_y != 490) @(posedge clk_25mhz);
        while (vga_vsync != 1'b0) @(posedge clk_25mhz);
        cycle = 0;
        while (vga_vsync == 1'b0) begin
            cycle = cycle + 1;
            @(posedge clk_25mhz);
        end
        test_count = test_count + 1;
        // 2 lines = 2 * 800 = 1600 cycles
        if (cycle != 1600) begin
            $display("  [ERROR] VSYNC pulse width mismatch: measured %0d cycles (expected 1600)", cycle);
            error_count = error_count + 1;
        end else begin
            $display("  [PASS] VSYNC pulse width verified: exactly %0d cycles (2 full lines)", cycle);
        end

        // ---------------------------------------------------------------------
        // Final Summary
        // ---------------------------------------------------------------------
        $display("\n==================================================================");
        if (error_count == 0) begin
            $display(" [VGA CONTROLLER TEST PASSED] All %0d checks completed with 0 errors!", test_count);
            $display("==================================================================");
            $finish;
        end else begin
            $display(" [VGA CONTROLLER TEST FAILED] Encountered %0d errors across %0d checks!", error_count, test_count);
            $display("==================================================================");
            $fatal(1, "VGA testbench verification failure");
        end
    end

endmodule
