# ==============================================================================
# Vivado Synthesis & Timing Validation Script for vga_controller.v
# Target: AMD Xilinx Artix-7 XC7A100T-1CSG324C
# Work Package: [WP-11][VIDEO], [WP-17][SYNTH]
# Assignee: Sarthak Khot (s.khot@iitg.ac.in)
# ==============================================================================

create_project -in_memory -part xc7a100tcsg324-1
set_property include_dirs [list rtl/video] [current_fileset]

# Read RTL files
read_verilog rtl/video/split_screen_mux.v
read_verilog rtl/video/vga_controller.v

# Synthesize out-of-context
synth_design -top vga_controller -part xc7a100tcsg324-1 -mode out_of_context

# Constraints: 25.175 MHz pixel clock (39.722 ns period, conservative 40.000 ns)
create_clock -period 40.000 -name clk_25mhz [get_ports clk_25mhz]

set_input_delay  -clock clk_25mhz 0.0 [get_ports [list reset_n raw_pixel* edge_pixel* sign_detected bbox_coords* sign_id* aeb_trigger]]
set_output_delay -clock clk_25mhz 0.0 [get_ports [list vga_hsync vga_vsync vga_r* vga_g* vga_b* pixel_x* pixel_y* fb_addr*]]

# Report resource and timing metrics
report_utilization -file scripts/vga_utilization.rpt
report_timing_summary -file scripts/vga_timing.rpt
report_timing -delay_type max -max_paths 5 -file scripts/vga_path_timing.rpt

puts "=================================================================="
puts "Vivado vga_controller.v Out-of-Context Synthesis & Timing Completed"
puts "=================================================================="
