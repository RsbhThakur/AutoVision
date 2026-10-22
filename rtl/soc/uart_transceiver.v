// ==============================================================================
// AutoVision-RISC-V: 115200-Baud Bi-Directional UART Transceiver
// Module: uart_transceiver.v
// Work Package: [WP-15][SOC]
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C (Nexys A7-100T)
// Toolchain: AMD Vivado 2025.2 / Icarus Verilog 12+
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
//
// Description:
// Full-duplex asynchronous serial transceiver connecting the AutoVision SoC to
// the host PC for real-time video frame streaming, telemetry, and debugging.
//
// Timing Specifications:
//   - Clock Frequency: 50.0 MHz
//   - Standard Baud Rate: 115,200 bps
//   - Baud Rate Divisor: 50,000,000 / 115,200 = 434 clocks/bit (configurable)
//   - Framing: 8 Data Bits, 1 Stop Bit, No Parity (8N1)
// ==============================================================================

`timescale 1ns / 1ps

module uart_transceiver #(
    parameter DEFAULT_BAUD_DIV = 434 // 50 MHz / 115200 baud
)(
    input  wire        clk,
    input  wire        reset_n,

    // Serial Physical Interface (Nexys A7 USB-UART Pins)
    input  wire        uart_rx,
    output reg         uart_tx,

    // Processor Core MMIO Bus Interface
    input  wire [15:0] baud_divisor,
    input  wire [7:0]  tx_byte,
    input  wire        tx_wr_en,
    output wire        tx_ready,
    output reg  [7:0]  rx_byte,
    output reg         rx_valid,
    input  wire        rx_rd_ack
);

    wire [15:0] active_baud_div = (baud_divisor != 16'd0) ? baud_divisor : DEFAULT_BAUD_DIV;

    // -------------------------------------------------------------------------
    // UART Transmitter (TX) FSM
    // -------------------------------------------------------------------------
    localparam TX_IDLE  = 2'b00;
    localparam TX_START = 2'b01;
    localparam TX_DATA  = 2'b10;
    localparam TX_STOP  = 2'b11;

    reg [1:0]  tx_state;
    reg [15:0] tx_clk_cnt;
    reg [2:0]  tx_bit_idx;
    reg [7:0]  tx_shift_reg;

    assign tx_ready = (tx_state == TX_IDLE);

    always @(posedge clk) begin
        if (!reset_n) begin
            tx_state     <= TX_IDLE;
            tx_clk_cnt   <= 16'd0;
            tx_bit_idx   <= 3'd0;
            tx_shift_reg <= 8'h00;
            uart_tx      <= 1'b1; // Mark state (idle high)
        end else begin
            case (tx_state)
                TX_IDLE: begin
                    uart_tx <= 1'b1;
                    if (tx_wr_en) begin
                        tx_shift_reg <= tx_byte;
                        tx_clk_cnt   <= 16'd0;
                        tx_state     <= TX_START;
                    end
                end

                TX_START: begin
                    uart_tx <= 1'b0; // Assert start bit
                    if (tx_clk_cnt >= active_baud_div - 1) begin
                        tx_clk_cnt <= 16'd0;
                        tx_bit_idx <= 3'd0;
                        tx_state   <= TX_DATA;
                    end else begin
                        tx_clk_cnt <= tx_clk_cnt + 1'b1;
                    end
                end

                TX_DATA: begin
                    uart_tx <= tx_shift_reg[tx_bit_idx];
                    if (tx_clk_cnt >= active_baud_div - 1) begin
                        tx_clk_cnt <= 16'd0;
                        if (tx_bit_idx == 3'd7) begin
                            tx_state <= TX_STOP;
                        end else begin
                            tx_bit_idx <= tx_bit_idx + 1'b1;
                        end
                    end else begin
                        tx_clk_cnt <= tx_clk_cnt + 1'b1;
                    end
                end

                TX_STOP: begin
                    uart_tx <= 1'b1; // Assert stop bit
                    if (tx_clk_cnt >= active_baud_div - 1) begin
                        tx_clk_cnt <= 16'd0;
                        tx_state   <= TX_IDLE;
                    end else begin
                        tx_clk_cnt <= tx_clk_cnt + 1'b1;
                    end
                end
            endcase
        end
    end

    // -------------------------------------------------------------------------
    // UART Receiver (RX) FSM with Midpoint Sampling
    // -------------------------------------------------------------------------
    localparam RX_IDLE  = 2'b00;
    localparam RX_START = 2'b01;
    localparam RX_DATA  = 2'b10;
    localparam RX_STOP  = 2'b11;

    reg [1:0]  rx_state;
    reg [15:0] rx_clk_cnt;
    reg [2:0]  rx_bit_idx;
    reg [7:0]  rx_shift_reg;

    // 2-Stage synchronizer for meta-stability avoidance on async input
    reg rx_sync_1, rx_sync_2;
    always @(posedge clk) begin
        if (!reset_n) begin
            rx_sync_1 <= 1'b1;
            rx_sync_2 <= 1'b1;
        end else begin
            rx_sync_1 <= uart_rx;
            rx_sync_2 <= rx_sync_1;
        end
    end

    always @(posedge clk) begin
        if (!reset_n) begin
            rx_state     <= RX_IDLE;
            rx_clk_cnt   <= 16'd0;
            rx_bit_idx   <= 3'd0;
            rx_shift_reg <= 8'h00;
            rx_byte      <= 8'h00;
            rx_valid     <= 1'b0;
        end else begin
            if (rx_rd_ack) begin
                rx_valid <= 1'b0;
            end

            case (rx_state)
                RX_IDLE: begin
                    // Detect falling edge (Start bit)
                    if (!rx_sync_2) begin
                        rx_clk_cnt <= 16'd0;
                        rx_state   <= RX_START;
                    end
                end

                RX_START: begin
                    // Sample at center of start bit (baud_div / 2)
                    if (rx_clk_cnt >= (active_baud_div >> 1)) begin
                        if (!rx_sync_2) begin
                            rx_clk_cnt <= 16'd0;
                            rx_bit_idx <= 3'd0;
                            rx_state   <= RX_DATA;
                        end else begin
                            rx_state <= RX_IDLE; // False glitch detected
                        end
                    end else begin
                        rx_clk_cnt <= rx_clk_cnt + 1'b1;
                    end
                end

                RX_DATA: begin
                    if (rx_clk_cnt >= active_baud_div - 1) begin
                        rx_clk_cnt                 <= 16'd0;
                        rx_shift_reg[rx_bit_idx]  <= rx_sync_2;
                        if (rx_bit_idx == 3'd7) begin
                            rx_state <= RX_STOP;
                        end else begin
                            rx_bit_idx <= rx_bit_idx + 1'b1;
                        end
                    end else begin
                        rx_clk_cnt <= rx_clk_cnt + 1'b1;
                    end
                end

                RX_STOP: begin
                    if (rx_clk_cnt >= active_baud_div - 1) begin
                        rx_clk_cnt <= 16'd0;
                        if (rx_sync_2) begin // Valid stop bit
                            rx_byte  <= rx_shift_reg;
                            rx_valid <= 1'b1;
                        end
                        rx_state <= RX_IDLE;
                    end else begin
                        rx_clk_cnt <= rx_clk_cnt + 1'b1;
                    end
                end
            endcase
        end
    end

endmodule
