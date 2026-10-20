# ==============================================================================
# Vivado Synthesis & Timing Validation Script for v2x_cipher.v
# Work Package: [WP-14][ACCEL][STRETCH] (Issue #14)
# Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
# Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
# ==============================================================================

create_project -in_memory -part xc7a100tcsg324-1
set_property include_dirs [list rtl/accelerators] [current_fileset]

# Read RTL source
read_verilog rtl/accelerators/v2x_cipher.v

# Synthesize out-of-context
synth_design -top v2x_cipher -part xc7a100tcsg324-1 -mode out_of_context

# 50 MHz Master Clock Constraint (20.000 ns period)
create_clock -period 20.000 -name clk [get_ports clk]
set_input_delay -clock clk 0.0 [get_ports [list reset_n enable load_seed seed_in* pixel_valid_in cipher_pixel_in*]]
set_output_delay -clock clk 0.0 [get_ports [list pixel_valid_out plain_pixel_out*]]

# Generate utilization and timing reports
report_utilization -file scripts/cipher_utilization.rpt
report_timing_summary -file scripts/cipher_timing.rpt
report_timing -delay_type max -max_paths 5 -file scripts/cipher_path_timing.rpt

puts "=================================================================="
puts "Vivado v2x_cipher Synthesis & Timing Check Completed"
puts "=================================================================="
