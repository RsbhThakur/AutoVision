// ==============================================================================
// AutoVision-RISC-V: Master System-on-Chip (SoC) Hardware Top Module
// Module: autovision_soc.v
// Work Package: [WP-15][SOC], [WP-16][VERIF]
// Assignee: AutoVision Engineering Team (Rohit Yadav)
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
// Toolchain: AMD Vivado 2025.2 / Icarus Verilog 12+
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
//
// Description:
// Fully integrated System-on-Chip combining:
//   1. 3-Stage Pipelined RV32IM Processor Core (Fetch, Decode/Execute, Writeback)
//   2. 32-Bit Single-Cycle MMIO Crossbar Interconnect & Peripheral Bridge
//   3. 16-Bit Galois LFSR Cryptographic Stream Cipher Descrambler (V2X Security)
//   4. 19.2 KB Dual-Port Video Frame Buffer Block RAM (160x120 8-bit grayscale)
//   5. Dual Circular Line Buffer FIFO (320 Bytes)
//   6. Parallel 9-MAC 2D Spatial Convolution Accelerator (Sobel / Gaussian)
//   7. Real-Time Edge-AI Geometric Obstacle Classifier & Hardware AEB Trip Circuit
//   8. VESA 640x480 @ 60Hz VGA Timing Generator & Split-Screen HUD Compositor
//   9. 8-Digit Multiplexed 7-Segment Display Telemetry Controller
//  10. Tri-Color RGB LED Autonomous Brake Driver & Physical Slide Switch Monitor
//  11. 115200-Baud Full-Duplex Serial UART Transceiver
// ==============================================================================

`timescale 1ns / 1ps

module autovision_soc #(
    parameter FRAME_WIDTH      = 160,
    parameter FRAME_HEIGHT     = 120,
    parameter DEFAULT_BAUD_DIV = 434,
    parameter IMEM_HEX_FILE    = "imem_adas.hex"
)(
    input  wire        clk,                 // 50 MHz Master System Clock
    input  wire        clk_vga,             // 25 MHz / 25.175 MHz VGA Pixel Clock
    input  wire        reset_n,             // Synchronous Active-Low Master Reset

    // Serial Communication (Nexys A7 FTDI USB-UART)
    input  wire        uart_rx,
    output wire        uart_tx,

    // Physical Slide Switches & User LEDs
    input  wire [15:0] board_switches,
    output wire [15:0] board_leds,

    // Tri-Color RGB LED Actuators (AEB Brake Indication)
    output wire        rgb_led_red,
    output wire        rgb_led_green,
    output wire        rgb_led_blue,

    // 8-Digit Multiplexed 7-Segment Telemetry Display
    output wire [7:0]  anode,
    output wire [6:0]  cathode,
    output wire        dp,

    // VESA VGA Video Output (640x480 @ 60Hz 12-Bit Color)
    output wire        vga_hsync,
    output wire        vga_vsync,
    output wire [3:0]  vga_r,
    output wire [3:0]  vga_g,
    output wire [3:0]  vga_b,

    // CPU Debug / Retire Interface for External Simulation & Verification
    output wire [31:0] debug_pc,
    output wire [31:0] debug_instruction,
    output wire        debug_reg_write,
    output wire [4:0]  debug_rd,
    output wire [31:0] debug_wdata
);

    // -------------------------------------------------------------------------
    // 1. Processor Core Datapath & Memory Buses
    // -------------------------------------------------------------------------
    wire [31:0] imem_addr;
    wire [31:0] imem_data;
    wire        dmem_read_req;
    wire        dmem_write_req;
    wire [3:0]  dmem_byte_enable;
    wire [31:0] dmem_addr;
    wire [31:0] dmem_wdata;
    wire [31:0] dmem_rdata;
    wire        coproc_busy = 1'b0;

    riscv_core u_core (
        .clk               (clk),
        .reset_n           (reset_n),
        .imem_addr         (imem_addr),
        .imem_data         (imem_data),
        .dmem_read_req     (dmem_read_req),
        .dmem_write_req    (dmem_write_req),
        .dmem_byte_enable  (dmem_byte_enable),
        .dmem_addr         (dmem_addr),
        .dmem_wdata        (dmem_wdata),
        .dmem_rdata        (dmem_rdata),
        .coproc_busy       (coproc_busy),
        .debug_pc          (debug_pc),
        .debug_instruction (debug_instruction),
        .debug_reg_write   (debug_reg_write),
        .debug_rd          (debug_rd),
        .debug_wdata       (debug_wdata)
    );

    // -------------------------------------------------------------------------
    // 2. On-Chip Instruction BRAM (16 KB = 4096 32-bit Words)
    // -------------------------------------------------------------------------
    (* ram_style = "block" *) reg [31:0] imem [0:4095];
    integer init_i;
    initial begin
        for (init_i = 0; init_i < 4096; init_i = init_i + 1) begin
            imem[init_i] = 32'h0000_0013; // NOP (addi x0, x0, 0)
        end
        if (IMEM_HEX_FILE != "") begin
            $readmemh(IMEM_HEX_FILE, imem);
        end
    end

    // Single-cycle asynchronous instruction fetch matching 3-stage core datapath
    assign imem_data = ((imem_addr >> 2) < 4096) ? imem[imem_addr >> 2] : 32'h0000_0013;

    // -------------------------------------------------------------------------
    // Crossbar Interconnect & Peripheral Bridge Signals
    // -------------------------------------------------------------------------
    wire        cs_dmem;
    wire        cs_vram;
    wire        cs_conv2d;
    wire        cs_classifier;
    wire        cs_actuator;
    wire        cs_seven_seg;
    wire        cs_uart;
    wire        cs_cipher;
    wire        slave_we;
    wire [3:0]  slave_be;
    wire [31:0] slave_wdata;
    wire [31:0] slave_addr;

    wire [31:0] rdata_vram;
    wire [31:0] rdata_conv2d;
    wire [31:0] rdata_classifier;
    wire [31:0] rdata_actuator;
    wire [31:0] rdata_seven_seg;
    wire [31:0] rdata_uart;
    wire [31:0] rdata_cipher;

    // -------------------------------------------------------------------------
    // 3. On-Chip Data BRAM (16 KB = 4096 32-bit Words)
    // -------------------------------------------------------------------------
    (* ram_style = "block" *) reg [31:0] dmem [0:4095];
    initial begin
        for (init_i = 0; init_i < 4096; init_i = init_i + 1) begin
            dmem[init_i] = 32'h0000_0000;
        end
    end

    wire [11:0] dmem_word_idx = dmem_addr[13:2];
    reg  [31:0] rdata_dmem;

    always @(posedge clk) begin
        if (cs_dmem && slave_we) begin
            if (slave_be[0]) dmem[dmem_word_idx][7:0]   <= slave_wdata[7:0];
            if (slave_be[1]) dmem[dmem_word_idx][15:8]  <= slave_wdata[15:8];
            if (slave_be[2]) dmem[dmem_word_idx][23:16] <= slave_wdata[23:16];
            if (slave_be[3]) dmem[dmem_word_idx][31:24] <= slave_wdata[31:24];
        end
    end

    always @(*) begin
        if (cs_dmem && (dmem_word_idx < 4096))
            rdata_dmem = dmem[dmem_word_idx];
        else
            rdata_dmem = 32'h0000_0000;
    end

    // -------------------------------------------------------------------------
    // 4. MMIO Crossbar Interconnect & Peripheral Bridge
    // -------------------------------------------------------------------------
    mmio_crossbar u_crossbar (
        .clk              (clk),
        .reset_n          (reset_n),
        .cpu_addr         (dmem_addr),
        .cpu_wdata        (dmem_wdata),
        .cpu_write_req    (dmem_write_req),
        .cpu_read_req     (dmem_read_req),
        .cpu_byte_enable  (dmem_byte_enable),
        .cpu_rdata        (dmem_rdata),
        .cs_dmem          (cs_dmem),
        .cs_vram          (cs_vram),
        .cs_conv2d        (cs_conv2d),
        .cs_classifier    (cs_classifier),
        .cs_actuator      (cs_actuator),
        .cs_seven_seg     (cs_seven_seg),
        .cs_uart          (cs_uart),
        .cs_cipher        (cs_cipher),
        .slave_we         (slave_we),
        .slave_be         (slave_be),
        .slave_wdata      (slave_wdata),
        .slave_addr       (slave_addr),
        .rdata_dmem       (rdata_dmem),
        .rdata_vram       (rdata_vram),
        .rdata_conv2d     (rdata_conv2d),
        .rdata_classifier (rdata_classifier),
        .rdata_actuator   (rdata_actuator),
        .rdata_seven_seg  (rdata_seven_seg),
        .rdata_uart       (rdata_uart),
        .rdata_cipher     (rdata_cipher)
    );

    // -------------------------------------------------------------------------
    // 5. V2X Cryptographic Stream Cipher Descrambler
    // -------------------------------------------------------------------------
    reg  [15:0] cipher_seed_reg;
    reg         cipher_enable_reg;
    reg         load_seed_strobe;

    always @(posedge clk) begin
        if (!reset_n) begin
            cipher_seed_reg   <= 16'hACE1;
            cipher_enable_reg <= 1'b0;
            load_seed_strobe  <= 1'b0;
        end else begin
            load_seed_strobe <= 1'b0;
            if (cs_cipher && slave_we) begin
                if (slave_addr[3:2] == 2'b00) begin
                    cipher_seed_reg  <= slave_wdata[15:0];
                    load_seed_strobe <= 1'b1;
                end else if (slave_addr[3:2] == 2'b01) begin
                    cipher_enable_reg <= slave_wdata[0];
                end
            end
        end
    end
    assign rdata_cipher = {16'h0000, (slave_addr[3:2] == 2'b00) ? cipher_seed_reg : {15'd0, cipher_enable_reg}};

    // Interconnect wires between modules
    wire [7:0] uart_rx_byte;
    wire       uart_rx_valid;
    wire       vga_frame_tick;

    wire       descrambled_pixel_valid;
    wire [7:0] descrambled_pixel;

    v2x_cipher u_cipher (
        .clk             (clk),
        .reset_n         (reset_n),
        .enable          (cipher_enable_reg),
        .load_seed       (load_seed_strobe),
        .seed_in         (cipher_seed_reg),
        .pixel_valid_in  (uart_rx_valid),
        .cipher_pixel_in (uart_rx_byte),
        .pixel_valid_out (descrambled_pixel_valid),
        .plain_pixel_out (descrambled_pixel)
    );

    // -------------------------------------------------------------------------
    // 6. Dual-Port Video Frame Buffer (19.2 KB Block RAM)
    // -------------------------------------------------------------------------
    // Arbitration: Write from UART streaming pixel or direct CPU store
    // When effective_aeb is active (Emergency Stop switch SW[10] or AEB tripped), freeze video frame!
    wire        fb_we_a   = (descrambled_pixel_valid && !effective_aeb) || (cs_vram && slave_we);
    reg  [14:0] fb_uart_ptr;
    always @(posedge clk) begin
        if (!reset_n) begin
            fb_uart_ptr <= 15'd0;
        end else if (descrambled_pixel_valid && !effective_aeb) begin
            if (fb_uart_ptr == (FRAME_WIDTH * FRAME_HEIGHT - 1))
                fb_uart_ptr <= 15'd0;
            else
                fb_uart_ptr <= fb_uart_ptr + 1'b1;
        end
    end

    wire [14:0] fb_addr_a = descrambled_pixel_valid ? fb_uart_ptr : slave_addr[14:0];
    wire [7:0]  fb_din_a  = descrambled_pixel_valid ? descrambled_pixel : slave_wdata[7:0];
    wire [7:0]  fb_dout_a;
    assign rdata_vram = {24'h000000, fb_dout_a};

    wire [14:0] vram_vga_addr;
    wire [7:0]  vram_vga_dout;

    frame_buffer #(
        .FRAME_WIDTH (FRAME_WIDTH),
        .FRAME_HEIGHT(FRAME_HEIGHT)
    ) u_frame_buf (
        .clk_a  (clk),
        .we_a   (fb_we_a),
        .addr_a (fb_addr_a),
        .din_a  (fb_din_a),
        .dout_a (fb_dout_a),
        .clk_b  (clk_vga),
        .addr_b (vram_vga_addr),
        .dout_b (vram_vga_dout)
    );

    // -------------------------------------------------------------------------
    // 7. Conv2D Spatial Filtering Acceleration Engine
    // -------------------------------------------------------------------------
    reg [1:0] reg_filter_mode;
    reg [7:0] reg_edge_threshold;
    reg       reg_conv_enable;

    always @(posedge clk) begin
        if (!reset_n) begin
            reg_filter_mode    <= 2'b00; // Default Sobel Edge
            reg_edge_threshold <= 8'd60; // Nominal Sobel threshold
            reg_conv_enable    <= 1'b1;
        end else if (cs_conv2d && slave_we) begin
            case (slave_addr[3:2])
                2'b00: reg_filter_mode    <= slave_wdata[1:0];
                2'b01: reg_edge_threshold <= slave_wdata[7:0];
                2'b10: reg_conv_enable    <= slave_wdata[0];
                default: ;
            endcase
        end
    end
    assign rdata_conv2d = (slave_addr[3:2] == 2'b00) ? {30'd0, effective_filter_mode} :
                          (slave_addr[3:2] == 2'b01) ? {24'd0, effective_threshold} :
                                                       {31'd0, reg_conv_enable};

    wire       effective_aeb;
    wire [1:0] filter_mode_sw;
    wire [7:0] threshold_sw;
    wire       switch_override_en;

    // Immediate active override via physical slide switches SW[1:0], SW[9:2], or SW[15]
    wire switch_override_active = switch_override_en || (board_switches[1:0] != 2'b00) || (board_switches[9:2] != 8'd0);
    wire [1:0] effective_filter_mode = switch_override_active ? board_switches[1:0] : reg_filter_mode;
    wire [7:0] effective_threshold   = (board_switches[9:2] != 8'd0) ? board_switches[9:2] :
                                       (board_switches[15] ? 8'd0 : reg_edge_threshold);

    wire       conv_pixel_valid_out;
    wire [7:0] conv_pixel_out;
    wire [7:0] conv_raw_center;

    conv2d_engine #(
        .LINE_WIDTH  (FRAME_WIDTH),
        .FRAME_HEIGHT(FRAME_HEIGHT)
    ) u_conv2d (
        .clk              (clk),
        .reset_n          (reset_n),
        .enable           (reg_conv_enable),
        .filter_mode      (effective_filter_mode),
        .edge_threshold   (effective_threshold),
        .pixel_valid_in   (descrambled_pixel_valid),
        .pixel_in         (descrambled_pixel),
        .pixel_valid_out  (conv_pixel_valid_out),
        .pixel_out        (conv_pixel_out),
        .raw_center_pixel (conv_raw_center)
    );

    // -------------------------------------------------------------------------
    // 8. Edge-AI Geometric Obstacle Classifier & Hardware AEB Circuit
    // -------------------------------------------------------------------------
    wire [2:0]  detected_sign_id;
    wire [15:0] classifier_confidence;
    wire        bbox_valid;
    wire [7:0]  bbox_xmin, bbox_ymin, bbox_xmax, bbox_ymax;
    wire        aeb_hardware_trip;

    edge_classifier #(
        .FRAME_WIDTH (FRAME_WIDTH),
        .FRAME_HEIGHT(FRAME_HEIGHT)
    ) u_classifier (
        .clk              (clk),
        .reset_n          (reset_n),
        .enable           (1'b1),
        .pixel_valid_in   (conv_pixel_valid_out),
        .edge_pixel_in    (conv_pixel_out),
        .frame_tick       (vga_frame_tick),
        .detected_sign_id (detected_sign_id),
        .confidence       (classifier_confidence),
        .bbox_valid       (bbox_valid),
        .bbox_xmin        (bbox_xmin),
        .bbox_ymin        (bbox_ymin),
        .bbox_xmax        (bbox_xmax),
        .bbox_ymax        (bbox_ymax),
        .aeb_trigger      (aeb_hardware_trip)
    );

    assign rdata_classifier = (slave_addr[3:2] == 2'b00) ? {29'd0, detected_sign_id} :
                              (slave_addr[3:2] == 2'b01) ? {16'd0, classifier_confidence} :
                              (slave_addr[3:2] == 2'b10) ? {bbox_ymin, bbox_xmin, bbox_ymax, bbox_xmax} :
                                                           {31'd0, effective_aeb};

    // -------------------------------------------------------------------------
    // 9. Actuator & RGB LED AEB Brake Controller
    // -------------------------------------------------------------------------
    reg [1:0]  reg_brake_override;
    reg        reg_manual_rgb_en;
    reg [2:0]  reg_manual_rgb_col;
    reg [15:0] reg_led_data;

    always @(posedge clk) begin
        if (!reset_n) begin
            reg_brake_override <= 2'b00; // Auto
            reg_manual_rgb_en  <= 1'b0;
            reg_manual_rgb_col <= 3'b000;
            reg_led_data       <= 16'h0000;
        end else if (cs_actuator && slave_we) begin
            case (slave_addr[3:2])
                2'b00: reg_brake_override <= slave_wdata[1:0];
                2'b01: begin
                    reg_manual_rgb_en  <= slave_wdata[3];
                    reg_manual_rgb_col <= slave_wdata[2:0];
                end
                2'b10: reg_led_data <= slave_wdata[15:0];
                default: ;
            endcase
        end
    end
    assign rdata_actuator = (slave_addr[3:2] == 2'b00) ? {30'd0, reg_brake_override} :
                            (slave_addr[3:2] == 2'b01) ? {28'd0, reg_manual_rgb_en, reg_manual_rgb_col} :
                            (slave_addr[3:2] == 2'b10) ? {16'd0, reg_led_data} :
                                                         {15'd0, effective_aeb, board_switches};

    actuator_controller u_actuators (
        .clk                    (clk),
        .reset_n                (reset_n),
        .aeb_hardware_trip      (aeb_hardware_trip),
        .detected_sign_id       (detected_sign_id),
        .manual_brake_override  (reg_brake_override),
        .manual_rgb_enable      (reg_manual_rgb_en),
        .manual_rgb_color       (reg_manual_rgb_col),
        .mmio_led_data          (reg_led_data),
        .board_switches         (board_switches),
        .rgb_led_red            (rgb_led_red),
        .rgb_led_green          (rgb_led_green),
        .rgb_led_blue           (rgb_led_blue),
        .board_leds             (board_leds),
        .effective_aeb_active   (effective_aeb),
        .filter_mode_switch     (filter_mode_sw),
        .threshold_switch       (threshold_sw),
        .switch_override_enable (switch_override_en)
    );

    // -------------------------------------------------------------------------
    // 10. 8-Digit Multiplexed 7-Segment Telemetry Driver
    // -------------------------------------------------------------------------
    reg [31:0] reg_7seg_low;
    reg [31:0] reg_7seg_high;
    reg [7:0]  reg_7seg_dp;

    always @(posedge clk) begin
        if (!reset_n) begin
            reg_7seg_low  <= 32'h0000_0060; // Decimal 0060 (60 km/h)
            reg_7seg_high <= 32'h0000_0060; // Decimal 0060 (60 km/h)
            reg_7seg_dp   <= 8'h10;
        end else if (cs_seven_seg && slave_we) begin
            case (slave_addr[3:2])
                2'b00: reg_7seg_low  <= slave_wdata;
                2'b01: reg_7seg_high <= slave_wdata;
                2'b10: reg_7seg_dp   <= slave_wdata[7:0];
                default: ;
            endcase
        end
    end
    assign rdata_seven_seg = (slave_addr[3:2] == 2'b00) ? reg_7seg_low :
                             (slave_addr[3:2] == 2'b01) ? reg_7seg_high :
                                                          {24'd0, reg_7seg_dp};

    // In hardware, immediately force 7-segment speed to 0000 when emergency brake is engaged!
    wire [31:0] effective_7seg_low  = effective_aeb ? 32'h0000_0000 : reg_7seg_low;

    // Status text generator for enhanced ADAS HUD mode (SW[14])
    wire [31:0] adas_status_code = effective_aeb              ? 32'h0000_5A0F : // "StOP"
                                   (detected_sign_id == 3'd1) ? 32'h0000_5A0F : // "StOP"
                                   (detected_sign_id == 3'd2) ? 32'h0000_5F30 : // "SP30"
                                   (detected_sign_id == 3'd3) ? 32'h0000_5F50 : // "SP50"
                                   (reg_7seg_high != 32'h0000_0000 && reg_7seg_high != 32'hFFFF_FFFF) ? reg_7seg_high :
                                                                32'h0000_ADA5;  // "AdAS"

    // When SW[14] is 0 (default), disable left 4 digits by feeding 32'hFFFF_FFFF!
    // When SW[14] is 1, show intelligent ADAS status code on the left 4 digits!
    wire [31:0] effective_7seg_high = board_switches[14] ? adas_status_code : 32'hFFFF_FFFF;

    seven_seg_driver u_seven_seg (
        .clk            (clk),
        .reset_n        (reset_n),
        .digits_low     (effective_7seg_low),
        .digits_high    (effective_7seg_high),
        .decimal_points (board_switches[14] ? reg_7seg_dp : 8'h00),
        .anode          (anode),
        .cathode        (cathode),
        .dp             (dp)
    );

    // -------------------------------------------------------------------------
    // 11. 115200-Baud Serial UART Transceiver
    // -------------------------------------------------------------------------
    reg [15:0] reg_baud_divisor;
    wire       uart_tx_ready;
    reg        uart_tx_wr;
    reg  [7:0] uart_tx_byte;

    always @(posedge clk) begin
        if (!reset_n) begin
            reg_baud_divisor <= DEFAULT_BAUD_DIV;
            uart_tx_wr       <= 1'b0;
            uart_tx_byte     <= 8'h00;
        end else begin
            uart_tx_wr <= 1'b0;
            if (cs_uart && slave_we) begin
                if (slave_addr[3:2] == 2'b00) begin
                    uart_tx_byte <= slave_wdata[7:0];
                    uart_tx_wr   <= 1'b1;
                end else if (slave_addr[3:2] == 2'b10) begin
                    reg_baud_divisor <= slave_wdata[15:0];
                end
            end
        end
    end

    wire uart_rx_ack = cs_uart && !slave_we && (slave_addr[3:2] == 2'b00);

    uart_transceiver #(
        .DEFAULT_BAUD_DIV(DEFAULT_BAUD_DIV)
    ) u_uart (
        .clk          (clk),
        .reset_n      (reset_n),
        .uart_rx      (uart_rx),
        .uart_tx      (uart_tx),
        .baud_divisor (reg_baud_divisor),
        .tx_byte      (uart_tx_byte),
        .tx_wr_en     (uart_tx_wr),
        .tx_ready     (uart_tx_ready),
        .rx_byte      (uart_rx_byte),
        .rx_valid     (uart_rx_valid),
        .rx_rd_ack    (uart_rx_ack)
    );

    assign rdata_uart = (slave_addr[3:2] == 2'b00) ? {24'd0, uart_rx_byte} :
                        (slave_addr[3:2] == 2'b01) ? {30'd0, uart_rx_valid, uart_tx_ready} :
                                                     {16'd0, reg_baud_divisor};

    // -------------------------------------------------------------------------
    // 12. VGA Display Pipeline & Split-Screen Compositor
    // -------------------------------------------------------------------------
    wire       vga_video_active;
    wire [9:0] vga_pixel_x;
    wire [9:0] vga_pixel_y;

    vga_controller u_vga_timing (
        .clk_vga      (clk_vga),
        .reset_n      (reset_n),
        .hsync        (vga_hsync),
        .vsync        (vga_vsync),
        .video_active (vga_video_active),
        .pixel_x      (vga_pixel_x),
        .pixel_y      (vga_pixel_y),
        .frame_tick   (vga_frame_tick)
    );

    split_screen_mux u_compositor (
        .clk_vga        (clk_vga),
        .reset_n        (reset_n),
        .video_active   (vga_video_active),
        .pixel_x        (vga_pixel_x),
        .pixel_y        (vga_pixel_y),
        .raw_pixel      (vram_vga_dout),
        .edge_pixel     (conv_pixel_out),
        .filter_mode    (effective_filter_mode),
        .bbox_valid     (bbox_valid),
        .bbox_xmin      (bbox_xmin),
        .bbox_ymin      (bbox_ymin),
        .bbox_xmax      (bbox_xmax),
        .bbox_ymax      (bbox_ymax),
        .aeb_active     (effective_aeb),
        .sign_id        (detected_sign_id),
        .vram_read_addr (vram_vga_addr),
        .vga_r          (vga_r),
        .vga_g          (vga_g),
        .vga_b          (vga_b)
    );

endmodule
