# ==============================================================================
# Vivado Synthesis & Timing Validation Script for seven_seg_driver.v
# Target: AMD Xilinx Artix-7 XC7A100T-1CSG324C
# Work Package: [WP-13][SOC], [WP-17][SYNTH]
# Assignee: Sarthak Khot (s.khot@iitg.ac.in)
# ==============================================================================

create_project -in_memory -part xc7a100tcsg324-1
set_property include_dirs [list rtl/soc] [current_fileset]

# Read RTL files
read_verilog rtl/soc/seven_seg_driver.v

# Synthesize out-of-context
synth_design -top seven_seg_driver -part xc7a100tcsg324-1 -mode out_of_context

# Constraints: 50 MHz system clock (20.000 ns period)
create_clock -period 20.000 -name clk [get_ports clk]

set_input_delay  -clock clk 0.0 [get_ports [list reset_n speed_data* status_code* aeb_trigger]]
set_output_delay -clock clk 0.0 [get_ports [list anode* cathode* dp rgb_led*]]

# Report resource and timing metrics
report_utilization -file scripts/seven_seg_utilization.rpt
report_timing_summary -file scripts/seven_seg_timing.rpt
report_timing -delay_type max -max_paths 5 -file scripts/seven_seg_path_timing.rpt

puts "=================================================================="
puts "Vivado seven_seg_driver.v Out-of-Context Synthesis & Timing Completed"
puts "=================================================================="
