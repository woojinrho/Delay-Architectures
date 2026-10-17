<!--
  BEFORE PUBLISHING
  1. Run the sweep and replace every [bracketed blank] with your real numbers and observations.
  2. "Where AI fit in" and "What I'm taking away" are a first-person starting draft. Rewrite them
     in your own voice and swap in your own examples.
  3. For the blog: upload the PNGs from docs/ (the SVGs are for GitHub).
-->

# When Does the Obvious Design Stop Being Good Enough?

*A delay line, a power bottleneck, and what AI can and can't verify for me*

---

## The problem

Delay a signal by N clock cycles: `dout` today should equal `din` from N cycles ago.

The answer everyone writes first is a shift register: N flip-flops in a row, each passing its
value to the next on every clock edge. It's correct and it simulates perfectly. It also has a
problem you will never see in a waveform.

![Shift register vs RAM circular buffer](docs/fig1_architectures.svg)

Every flip-flop in that chain gets the clock on every cycle, and the data moves through every
one of them. Dynamic power roughly follows αCV²f, and here the C grows with N. At N = 1024 and
8 bits wide, that's **8,192 flip-flops whose only job is to hold a number and hand it to the
next one.**

Functionally there's nothing wrong with it. It just doesn't scale. So the real question isn't
*"how do I build a delay line?"* It's ***"where does this design start costing too much, and
what should replace it?"***

## How I approached it

I didn't want to just write the "better" design and declare victory, so I split the work into
steps, each with its own question:

1. **Find the bottleneck.** What in this circuit actually costs power, and why does it grow with N?
2. **Change the structure.** Is there an architecture whose cost *doesn't* grow with N?
3. **Predict the trade-off.** If the new design has a cost of its own, where should the two cross?
4. **Verify the logic.** Do both designs produce exactly the same output, cycle for cycle?
5. **Verify the hardware.** Did the tools build the circuit I meant, or something else?
6. **Measure and explain.** What do the real power numbers say, and do they match the prediction?

The sections below follow those steps in order.

## Step 1–2: Remove the cause, not the symptom

The cost comes from **moving** data, not from storing it. Every cycle, every stored value
moves one stage, and every stage is clocked. Making the flip-flops smaller or the code
cleaner wouldn't touch that. The fix is to stop moving the data at all.

A circular buffer writes each sample into RAM once and leaves it there. A single pointer walks
through the memory. Each cycle it reads the old value in the current slot (which by now is
exactly N cycles old) and overwrites it with the new one. Whether N is 16 or 2,048, the work
per cycle is the same: one write, one read, one counter increment.

One detail took a moment to get right. The memory is **N−1** deep, not N, because the
registered read at the output adds the last cycle of delay. It's a classic off-by-one, and
exactly the kind of thing the testbench has to catch.

## Step 3: Predict before measuring

RAM isn't free either. A block RAM has a fixed cost every time it's accessed, even when it
holds only a few values. For a short delay a handful of flip-flops should easily beat it.

So the honest answer to *"which design is better?"* is *"it depends on N."* The useful
question is ***at what N does the answer flip?*** I wrote down my expectation before running
anything, so the measurements would have something to confirm or contradict.

![Hypothesis: crossover point](docs/fig2_hypothesis.svg)

## Step 4: Verify the logic

The testbench checks a single rule, `dout(t) = din(t − N)`, for 5,000 random inputs, and it
checks both designs side by side against the same reference. Both pass at every N I tried,
from 3 to 1,024.

A passing test only means something if the test can fail. So I broke the reference on purpose
by shifting it one cycle. Both designs failed immediately, which is what I wanted to see.

## Step 5: Verify the hardware

Even so, a passing testbench told me almost nothing about **what hardware I had built.**

Vivado recognizes a shift register when it sees one and quietly packs it into SRL LUTs, a
cheaper structure than the one I wrote. In a real product that's a gift. In this experiment
it would have been a disaster: my "flip-flop chain" numbers would have measured something
else, and the simulation would have passed either way. (I had to add a synthesis attribute,
`shreg_extract = "no"`, to stop it.) The RAM design has the opposite risk: if inference
misses, the "block RAM" quietly becomes LUTs or flip-flops.

![Simulation pass vs what synthesis built](docs/fig3_sim_vs_silicon.svg)

So I added checks that look at **synthesis results, not simulation results**. Does the
flip-flop count match 8·N? Did the RAM design actually infer block RAM? Does timing still
close at 100 MHz? [What these checks found in your runs: ___ ]

Simulation answers *"is the logic correct?"* Hardware asks *"is this the circuit I meant, at
the cost I expected?"* Those are different questions, and only the second one ships.

## Step 6: Measure and explain

I built both designs in Vivado for N = 4 to 2,048 (8-bit data, Artix-7, 100 MHz) and took the
post-route power reports. I ran them out-of-context so I/O power wouldn't hide the small
differences I was trying to measure.

![Measured power vs delay depth](power_vs_N.png)

[Write 3–5 sentences from your own results. For example:]

- The RAM buffer became cheaper at **N ≈ [ ___ ]**, compared with my prediction of [ ___ ].
- At N = 1024, it used **[ ___ ]% less** dynamic power than the shift register.
- Most of the shift register's power went to **[clocks / signals]**, which tells me [ ___ ].
- What surprised me: [ ___ ]

## Where AI fit in

I used AI throughout this project, and I want to be specific about how.

![Who did what](docs/fig4_workflow.svg)

It drafted the RTL, the testbench, the Vivado sweep script, and the Python that turns power
reports into a plot. That's real work, hours I would otherwise have spent on syntax and report
formats, and it was fast and mostly right.

What it didn't do is the part that made this a project instead of an exercise. It didn't
decide the problem was worth measuring. It didn't know which N to stop at, or why the clock
tree would dominate. It couldn't look at *my* Vivado run and tell me whether the hardware
matched my intent.

One small moment made this concrete. When the AI checked the RTL, it simulated with Icarus
Verilog, not Vivado, because Icarus was what existed in *its* environment. The results were
real, but they came from a world slightly different from the one my design actually lives in.
It wasn't a mistake; a tool answers from inside its own context. Keeping track of the real
context (the target device, the real flow, what "done" actually means) was my job.

**The testbench it wrote passed on the first run. That turned out to be the least
interesting fact in the whole project.**

## What I'm taking away

AI is already part of how I work every day. It explains a concept the moment I'm stuck,
drafts the testbench I'd otherwise rebuild from an old project, and turns a messy report into
something I can plot. The effect isn't that I do less engineering. The repetitive part of a
project shrinks, so I reach the interesting part sooner and more often: the question, the
trade-off, the moment where a number looks wrong and I have to find out why.

That's where I see its potential for real good. Hardware has always had a steep entry cost:
expensive tools, long iteration loops, and knowledge that lived mostly in senior engineers'
heads. AI flattens the first part of that curve. A student can now explore three
architectures in the time it used to take to write one, and ask "why?" as many times as they
need to. Used as a tool, that means more people reach the point of asking real engineering
questions, and they get there earlier.

But that only holds if the person keeps ownership of verification. Faster answers make it
tempting to skip checking, and in hardware, *"it simulated"* has never meant *"it works."*

The shift register was never wrong. It just stopped being good enough past a certain point,
and finding that point, then proving it, was the actual engineering.

---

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

**Next steps:** a `valid` output for the first N cycles · simulation-based (SAIF) power
instead of vectorless · the same comparison on SKY130 with LibreLane, where there are no SRLs
to hide behind.
