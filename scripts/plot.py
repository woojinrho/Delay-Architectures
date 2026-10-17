"""plot.py — Parse Vivado reports into results.csv and draw power vs. delay depth.
Run from the project root after sweep.tcl:   python3 scripts/plot.py
"""
import csv, glob, re
import matplotlib.pyplot as plt

def num(s):
    """Vivado prints tiny values as '<0.001' — treat those as 0.0005 W."""
    s = s.strip()
    return 0.0005 if s.startswith("<") else float(s)

def grab(text, label):
    m = re.search(r"\|\s*" + re.escape(label) + r"\s*\|\s*([<\d.]+)", text)
    return num(m.group(1)) if m else 0.0

def wns(text):
    """Worst negative slack: first number on the row under the 'WNS(ns)' header."""
    lines = text.splitlines()
    for i, line in enumerate(lines):
        if "WNS(ns)" in line:
            for nxt in lines[i + 1:]:
                m = re.match(r"\s*(-?\d+\.\d+)", nxt)
                if m:
                    return float(m.group(1))
    return None

rows = []
for f in glob.glob("reports/*_power.rpt"):
    arch, n = re.search(r"(delay_\w+?)_N(\d+)_power", f).groups()
    p = open(f).read()
    u = open(f.replace("_power", "_util")).read()
    try:
        t = open(f.replace("_power", "_timing")).read()
    except FileNotFoundError:
        t = ""
    rows.append(dict(
        arch=arch, N=int(n),
        dynamic_mW=grab(p, "Dynamic (W)") * 1e3,
        clocks_mW=grab(p, "Clocks") * 1e3,
        signals_mW=grab(p, "Signals") * 1e3,
        logic_mW=grab(p, "Slice Logic") * 1e3,
        bram_mW=grab(p, "Block RAM") * 1e3,
        FFs=grab(u, "Slice Registers"),
        LUTs=grab(u, "Slice LUTs"),
        BRAM_tiles=grab(u, "Block RAM Tile"),
        WNS_ns=wns(t),
    ))
rows.sort(key=lambda r: (r["arch"], r["N"]))

# --- "Simulation pass != silicon success": did the tool build what we meant? ---
# The testbench passes no matter WHAT hardware Vivado picks, so check it here.
problems = 0
for r in rows:
    tag = f"{r['arch']} N={r['N']}"
    if r["arch"] == "delay_sr" and r["FFs"] < 8 * r["N"]:
        print(f"WARNING {tag}: only {r['FFs']:.0f} FFs (expected {8*r['N']}) -> chain was packed into SRLs?")
        problems += 1
    if r["arch"] == "delay_ram" and r["BRAM_tiles"] == 0:
        print(f"WARNING {tag}: no BRAM inferred -> memory became LUTRAM/FFs, not what we designed")
        problems += 1
    if r["WNS_ns"] is not None and r["WNS_ns"] < 0:
        print(f"WARNING {tag}: timing fails at 100 MHz (WNS = {r['WNS_ns']} ns)")
        problems += 1
print(f"inference/timing check: {problems} problem(s)")

with open("results.csv", "w", newline="") as fh:
    w = csv.DictWriter(fh, fieldnames=rows[0].keys())
    w.writeheader(); w.writerows(rows)
print("wrote results.csv")

# --- Plot: total dynamic power vs N ---
sr  = [r for r in rows if r["arch"] == "delay_sr"]
ram = [r for r in rows if r["arch"] == "delay_ram"]
plt.figure(figsize=(7, 4.5))
plt.plot([r["N"] for r in sr],  [r["dynamic_mW"] for r in sr],  "o-", label="Shift register (FF chain)")
plt.plot([r["N"] for r in ram], [r["dynamic_mW"] for r in ram], "s-", label="RAM circular buffer")

# Crossover = first N where RAM becomes cheaper than the FF chain
for a, b in zip(sr, ram):
    if b["dynamic_mW"] < a["dynamic_mW"]:
        plt.axvline(a["N"], ls="--", color="gray")
        plt.text(a["N"], plt.ylim()[1] * 0.9, f"  crossover ~ N={a['N']}", color="gray")
        print(f"RAM wins from N = {a['N']}")
        break

plt.xscale("log", base=2)
plt.xlabel("Delay depth N (cycles)")
plt.ylabel("Dynamic power (mW) @ 100 MHz")
plt.title("Power vs. delay depth (Artix-7, post-route, W=8)")
plt.grid(True, which="both", alpha=0.3)
plt.legend()
plt.tight_layout()
plt.savefig("power_vs_N.png", dpi=200)
print("wrote power_vs_N.png")
