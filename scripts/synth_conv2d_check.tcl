# ==============================================================================
# Vivado Synthesis & Timing Validation Script for conv2d_engine.v
# Target: AMD Xilinx Artix-7 XC7A100T-1CSG324C
# Work Package: [WP-08][ACCEL], [WP-17][SYNTH]
# ==============================================================================

create_project -in_memory -part xc7a100tcsg324-1
set_property include_dirs [list rtl/accelerators rtl/core] [current_fileset]

# Read RTL files
read_verilog rtl/accelerators/conv2d_line_buffer.v
read_verilog rtl/accelerators/conv2d_engine.v

# Synthesize out-of-context
synth_design -top conv2d_engine -part xc7a100tcsg324-1 -mode out_of_context

# Create 25 MHz video clock constraint (40.000 ns period)
create_clock -period 40.000 -name clk [get_ports clk]
set_input_delay -clock clk 0.0 [get_ports [list enable filter_mode* edge_threshold* pixel_valid_in pixel_in* reset_n]]
set_output_delay -clock clk 0.0 [get_ports [list pixel_valid_out pixel_out* raw_center_pixel*]]

# Report resource and timing metrics
report_utilization -file scripts/conv2d_utilization.rpt
report_timing_summary -file scripts/conv2d_timing.rpt
report_timing -delay_type max -max_paths 5 -file scripts/conv2d_path_timing.rpt

puts "=================================================================="
puts "Vivado conv2d_engine.v Out-of-Context Synthesis & Timing Completed"
puts "=================================================================="
