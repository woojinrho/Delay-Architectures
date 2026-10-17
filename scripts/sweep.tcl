# sweep.tcl — Build both designs at many delay depths and save power/utilization reports.
# Run from the project root:   vivado -mode batch -source scripts/sweep.tcl
#
# Out-of-context (OOC) mode = no I/O pins. I/O power would otherwise dwarf
# the tiny differences we're trying to measure.

set part  xc7a35tcpg236-1          ;# Basys3 Artix-7 — change to your board's part
set Ns    {4 8 16 32 64 128 256 512 1024 2048}
set archs {delay_sr delay_ram}
file mkdir reports

foreach arch $archs {
    foreach N $Ns {
        puts "=== $arch  N=$N ==="
        read_verilog rtl/$arch.v
        synth_design -top $arch -part $part -mode out_of_context -generic N=$N -generic W=8

        create_clock -period 10.0 -name clk [get_ports clk]   ;# 100 MHz
        # Random input data: each bit toggles on ~50% of cycles
        set_switching_activity -toggle_rate 50 -static_probability 0.5 [get_ports din*]

        opt_design
        place_design
        route_design

        report_power       -file reports/${arch}_N${N}_power.rpt
        report_utilization -file reports/${arch}_N${N}_util.rpt
        report_timing_summary -file reports/${arch}_N${N}_timing.rpt
        close_design
    }
}
puts "Done. Now run:  python3 scripts/plot.py"
