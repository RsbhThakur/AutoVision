# ==============================================================================
# Vivado Synthesis & Timing Validation Script for mmio_crossbar.v
# Work Package: [WP-15][SOC] (Issue #15)
# Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
# Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
# ==============================================================================

create_project -in_memory -part xc7a100tcsg324-1
set_property include_dirs [list rtl/soc] [current_fileset]

# Read RTL source
read_verilog rtl/soc/mmio_crossbar.v

# Synthesize out-of-context
synth_design -top mmio_crossbar -part xc7a100tcsg324-1 -mode out_of_context

# 50 MHz Master Clock Constraint (20.000 ns period)
create_clock -period 20.000 -name clk [get_ports clk]
set_input_delay -clock clk 0.0 [get_ports [list reset_n cpu_addr* cpu_wdata* cpu_write_req cpu_read_req cpu_byte_enable* rdata_*]]
set_output_delay -clock clk 0.0 [get_ports [list cpu_rdata* cs_* slave_*]]

# Generate utilization and timing reports
report_utilization -file scripts/crossbar_utilization.rpt
report_timing_summary -file scripts/crossbar_timing.rpt
report_timing -delay_type max -max_paths 5 -file scripts/crossbar_path_timing.rpt

puts "=================================================================="
puts "Vivado mmio_crossbar Synthesis & Timing Check Completed"
puts "=================================================================="
