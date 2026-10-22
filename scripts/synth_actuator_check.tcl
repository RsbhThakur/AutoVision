# ==============================================================================
# Vivado Synthesis & Timing Validation Script for actuator_controller.v
# Target: AMD Xilinx Artix-7 XC7A100T-1CSG324C
# Work Package: [WP-13][SOC], [WP-17][SYNTH]
# Assignee: Sarthak Khot (s.khot@iitg.ac.in)
# ==============================================================================

create_project -in_memory -part xc7a100tcsg324-1
set_property include_dirs [list rtl/soc] [current_fileset]

# Read RTL files
read_verilog rtl/soc/actuator_controller.v

# Synthesize out-of-context
synth_design -top actuator_controller -part xc7a100tcsg324-1 -mode out_of_context

# Constraints: 50 MHz system clock (20.000 ns period)
create_clock -period 20.000 -name clk [get_ports clk]

set_input_delay  -clock clk 0.0 [get_ports [list reset_n aeb_hardware_trip detected_sign_id* manual_brake_override* manual_rgb_enable manual_rgb_color* mmio_led_data* board_switches*]]
set_output_delay -clock clk 0.0 [get_ports [list rgb_led_red rgb_led_green rgb_led_blue board_leds* effective_aeb_active filter_mode_switch* threshold_switch* switch_override_enable]]

# Report resource and timing metrics
report_utilization -file scripts/actuator_utilization.rpt
report_timing_summary -file scripts/actuator_timing.rpt
report_timing -delay_type max -max_paths 5 -file scripts/actuator_path_timing.rpt

puts "=================================================================="
puts "Vivado actuator_controller.v Out-of-Context Synthesis & Timing Completed"
puts "=================================================================="
