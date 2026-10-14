# ==============================================================================
# Vivado Synthesis & Timing Validation Script for divider.v
# Target: AMD Xilinx Artix-7 XC7A100T-1CSG324C
# Work Package: [WP-05][CORE], [WP-17][SYNTH]
# ==============================================================================

create_project -in_memory -part xc7a100tcsg324-1
set_property include_dirs [list rtl/core] [current_fileset]

# Read RTL files
read_verilog rtl/core/opcodes.vh
read_verilog rtl/core/divider.v

# Synthesize out-of-context
synth_design -top divider -part xc7a100tcsg324-1 -mode out_of_context

# Create 50 MHz clock constraint for timing analysis (20.000 ns period)
create_clock -period 20.000 -name clk [get_ports clk]
set_input_delay -clock clk 0.0 [get_ports [list start funct3* dividend_in* divisor_in* reset_n]]
set_output_delay -clock clk 0.0 [get_ports [list result* busy done]]

# Report slice and resource utilization
report_utilization -file scripts/divider_utilization.rpt
report_timing_summary -file scripts/divider_timing.rpt
report_timing -delay_type max -max_paths 5 -file scripts/divider_path_timing.rpt

puts "=================================================================="
puts "Vivado divider.v Out-of-Context Synthesis & Timing Check Completed"
puts "=================================================================="
