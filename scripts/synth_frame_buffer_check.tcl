# ==============================================================================
# Vivado Synthesis & Timing Validation Script for frame_buffer.v
# Target: AMD Xilinx Artix-7 XC7A100T-1CSG324C
# Work Package: [WP-10][VIDEO], [WP-17][SYNTH]
# Assignee: Sarthak Khot (s.khot@iitg.ac.in)
# ==============================================================================

create_project -in_memory -part xc7a100tcsg324-1
set_property include_dirs [list rtl/video] [current_fileset]

# Read RTL files
read_verilog rtl/video/frame_buffer.v

# Synthesize out-of-context
synth_design -top frame_buffer -part xc7a100tcsg324-1 -mode out_of_context

# Constraints: 50 MHz write domain (20.000 ns) and 25 MHz read domain (40.000 ns)
create_clock -period 20.000 -name clk_a [get_ports clk_a]
create_clock -period 40.000 -name clk_b [get_ports clk_b]
set_clock_groups -asynchronous -group [get_clocks clk_a] -group [get_clocks clk_b]

set_input_delay  -clock clk_a 0.0 [get_ports [list we_a addr_a* din_a*]]
set_input_delay  -clock clk_b 0.0 [get_ports [list addr_b*]]
set_output_delay -clock clk_b 0.0 [get_ports [list dout_b*]]

# Report resource and timing metrics
report_utilization -file scripts/frame_buffer_utilization.rpt
report_timing_summary -file scripts/frame_buffer_timing.rpt
report_timing -delay_type max -max_paths 5 -file scripts/frame_buffer_path_timing.rpt

puts "=================================================================="
puts "Vivado frame_buffer.v Out-of-Context Synthesis & Timing Completed"
puts "=================================================================="
