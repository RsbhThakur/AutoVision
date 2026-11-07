`timescale 1ns / 1ps

module v2x_cipher #(
    parameter [15:0] TAP_MASK     = 16'hD400,
    parameter [15:0] DEFAULT_SEED = 16'hACE1
)(
    input  wire        clk,
    input  wire        reset_n,
    input  wire        enable,
    input  wire        load_seed,
    input  wire [15:0] seed_in,
    input  wire        pixel_valid_in,
    input  wire [7:0]  cipher_pixel_in,
    output reg         pixel_valid_out,
    output reg  [7:0]  plain_pixel_out
);

    // -------------------------------------------------------------------------
    // Internal State Registers
    // -------------------------------------------------------------------------
    reg [15:0] lfsr_reg;

    // -------------------------------------------------------------------------
    // Keystream Generation & Stream Transformation
    // -------------------------------------------------------------------------
    wire [7:0] keystream = lfsr_reg[7:0];

    always @(posedge clk) begin
        if (!reset_n) begin
            lfsr_reg        <= DEFAULT_SEED;
            pixel_valid_out <= 1'b0;
            plain_pixel_out <= 8'h00;
        end else begin
            // Dynamic Key Seed Loading has highest precedence
            if (load_seed) begin
                // Guard against lockup in all-zero state
                lfsr_reg <= (seed_in != 16'h0000) ? seed_in : DEFAULT_SEED;
            end else if (pixel_valid_in) begin
                if (enable) begin
                    // Galois LFSR state transition on valid pixel consumption
                    lfsr_reg <= (lfsr_reg >> 1) ^ (lfsr_reg[0] ? TAP_MASK : 16'h0000);
                    // Stream decryption: Plaintext = Ciphertext ^ Keystream
                    plain_pixel_out <= cipher_pixel_in ^ keystream;
                end else begin
                    // Bypass mode: Pass raw ciphertext directly to plaintext output
                    plain_pixel_out <= cipher_pixel_in;
                end
            end

            // Output valid strobe matches input pixel timing
            pixel_valid_out <= pixel_valid_in;
        end
    end

endmodule
