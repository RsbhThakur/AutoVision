`timescale 1ns / 1ps

module conv2d_line_buffer #(
    parameter LINE_WIDTH = 160
)(
    input  wire        clk,
    input  wire        reset_n,
    input  wire        pixel_valid_in,
    input  wire [7:0]  pixel_in,
    output reg  [7:0]  row0_pixel,       // Pixel from row N-2 (delayed 2*LINE_WIDTH)
    output reg  [7:0]  row1_pixel,       // Pixel from row N-1 (delayed LINE_WIDTH)
    output reg  [7:0]  row2_pixel        // Pixel from current row N (incoming)
);

    // -------------------------------------------------------------------------
    // Dual Memory Arrays (Circular Scanline Buffers)
    // -------------------------------------------------------------------------
    reg [7:0] line_buf_0 [0:LINE_WIDTH-1]; // Holds Row N-2
    reg [7:0] line_buf_1 [0:LINE_WIDTH-1]; // Holds Row N-1

    // -------------------------------------------------------------------------
    // Circular Pointer & Read-Before-Write Logic
    // -------------------------------------------------------------------------
    reg [7:0] ptr;
    integer i;

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            ptr        <= 8'd0;
            row0_pixel <= 8'd0;
            row1_pixel <= 8'd0;
            row2_pixel <= 8'd0;
            // Initialize memory arrays to clean zero
            for (i = 0; i < LINE_WIDTH; i = i + 1) begin
                line_buf_0[i] <= 8'd0;
                line_buf_1[i] <= 8'd0;
            end
        end else if (pixel_valid_in) begin
            // 1. Read existing pixels from line buffers (read-before-write)
            row0_pixel <= line_buf_0[ptr];
            row1_pixel <= line_buf_1[ptr];
            row2_pixel <= pixel_in;

            // 2. Cascade incoming pixel into Buffer 1 and Buffer 1's pixel into Buffer 0
            line_buf_0[ptr] <= line_buf_1[ptr];
            line_buf_1[ptr] <= pixel_in;

            // 3. Increment circular pointer with wrap-around at LINE_WIDTH - 1
            if (ptr == LINE_WIDTH - 1) begin
                ptr <= 8'd0;
            end else begin
                ptr <= ptr + 8'd1;
            end
        end
    end

endmodule
