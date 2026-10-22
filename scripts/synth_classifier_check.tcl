# ==============================================================================
# Vivado Synthesis & Timing Validation Script for edge_classifier.v
# Target: AMD Xilinx Artix-7 XC7A100T-1CSG324C
# Work Package: [WP-12][ACCEL], [WP-17][SYNTH]
# Assignee: Sarthak Khot (s.khot@iitg.ac.in)
# ==============================================================================

create_project -in_memory -part xc7a100tcsg324-1
set_property include_dirs [list rtl/accelerators] [current_fileset]

# Read RTL files
read_verilog rtl/accelerators/edge_classifier.v

# Synthesize out-of-context
synth_design -top edge_classifier -part xc7a100tcsg324-1 -mode out_of_context

# Constraints: 25.0 MHz video clock (40.000 ns period)
create_clock -period 40.000 -name clk [get_ports clk]

set_input_delay  -clock clk 0.0 [get_ports [list reset_n enable pixel_valid_in edge_pixel_in* frame_tick pixel_x_in* pixel_y_in* aeb_clear_in]]
set_output_delay -clock clk 0.0 [get_ports [list detected_sign_id* confidence* bbox_valid bbox_xmin* bbox_ymin* bbox_xmax* bbox_ymax* aeb_trigger]]

# Report resource and timing metrics
report_utilization -file scripts/classifier_utilization.rpt
report_timing_summary -file scripts/classifier_timing.rpt
report_timing -delay_type max -max_paths 5 -file scripts/classifier_path_timing.rpt

puts "=================================================================="
puts "Vivado edge_classifier.v Out-of-Context Synthesis & Timing Completed"
puts "=================================================================="
