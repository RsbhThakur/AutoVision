open_hw_manager
connect_hw_server -allow_non_jtag
set hw_targets [get_hw_targets]
puts "=================================================================="
puts " DETECTED JTAG HARDWARE TARGETS:"
puts "=================================================================="
puts "Targets: $hw_targets"
foreach target $hw_targets {
    puts "\nOpening target: $target"
    open_hw_target $target
    set devices [get_hw_devices]
    puts "  Devices detected on JTAG chain: $devices"
    foreach dev $devices {
        set part [get_property PART $dev]
        puts "  -> Device: $dev (Part: $part)"
    }
    close_hw_target
}
puts "=================================================================="
close_hw_manager
exit 0
