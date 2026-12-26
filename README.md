## Read the blog post on this project!
https://lifeofrho.tistory.com/12

## Reproduce it

```
rtl/delay_sr.v      shift register (FF chain)
rtl/delay_ram.v     RAM circular buffer
tb/tb_delay.v       self-checking testbench, both designs vs. a golden model
scripts/sweep.tcl   Vivado build + power/util/timing reports for N = 4 … 2048
scripts/plot.py     results.csv, power_vs_N.png, and inference/timing checks
docs/               figures (SVG for GitHub, PNG for the blog)
```

```bash
# Simulate (Vivado xsim). Change N to test other depths.
xvlog tb/tb_delay.v rtl/delay_sr.v rtl/delay_ram.v
xelab tb_delay -generic_top "N=64" -s sim_n64
xsim sim_n64 -R
#  -> N=64  W=8  checked=4936  sr_errors=0  ram_errors=0  -> PASS

# Implement + measure (edit the part number in sweep.tcl for your board)
vivado -mode batch -source scripts/sweep.tcl
python3 scripts/plot.py
```
