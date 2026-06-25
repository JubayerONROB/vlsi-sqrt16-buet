# 16-bit Binary Square Rooter — VLSI Design Project

**Course:** EEE468 – VLSI Laboratory  
**Institution:** Bangladesh University of Engineering and Technology (BUET)  
**Department:** Electrical and Electronic Engineering  
**Term:** July 2025, Level-4 Term-2 | Section G2, Group 08

| Member | Student ID |
|---|---|
| MD Shahriar Mahmud Tasrif | 2006073 |
| Md Rakibul Hossain Rocky | 2006101 |
| Ahnaf Rashid Olee | 2006158 |
| Md Nagib Mahfuz | 2006166 |
| A.J.A. Jubayer Talukder | 2006081 |

---

## Overview

This project implements a **16-bit Binary Square Rooter** as a fully custom digital VLSI circuit. The module computes the **integer square root** of any 16-bit unsigned input using a hardware-efficient **shift-and-subtract** algorithm — requiring no multipliers.

$$Q = \left\lfloor \sqrt{N} \right\rfloor, \quad N \in [0,\, 65535], \quad Q \in [0,\, 255]$$

The design was taken through the **complete RTL-to-GDS flow**: RTL modeling → directed verification → layered SystemVerilog verification → functional coverage → synthesis (Cadence Genus) → physical design (Cadence Innovus) → DRC.

---

## Repository Structure

```
vlsi_sqrt16/
├── src/
│   └── sqrt_16bit.v                   RTL source (Verilog)
├── tb/
│   ├── sqrt_16bit_tb_directed.v       Directed testbench
│   ├── sqrt_16bit_tb_layered.sv       Layered SystemVerilog testbench
│   └── sqrt_16bit_tb_coverage.sv      Functional coverage testbench
├── scripts/
│   ├── sqrt_16bit.sdc                 Timing constraints (SDC)
│   ├── synth_genus.tcl                Cadence Genus synthesis script
│   ├── pnr_innovus.tcl                Cadence Innovus P&R script
│   └── run_sim.sh                     Simulation runner (bash)
├── docs/
│   └── vlsi_project.pdf               Full project report
└── README.md
```

---

## Algorithm: Shift-and-Subtract

The design uses a **digit-by-digit binary square-root** method, directly analogous to long division in binary. Three internal registers drive the computation:

| Register | Role | Initial value |
|---|---|---|
| `op` | Remainder (input copy) | `N` |
| `res` | Partial result | `0` |
| `one` | Sliding bit-mask tracker | `2¹⁴ = 16384` |

**Per-iteration logic (8 iterations total):**

```
T = res + one
if op ≥ T:
    op  ←  op − T
    res ← (res >> 1) + one
else:
    res ←  res >> 1
one ← one >> 2
```

After 8 iterations, `res[7:0]` holds `⌊√N⌋`.

### Worked Example — N = 150 (0x96)

| Iter | `op` (hex) | `res` | `one` | Action |
|------|-----------|-------|-------|--------|
| 1 | 0x96 | 0 | 4096 | No: op < res+one |
| 2 | 0x96 | 0 | 1024 | No: op < res+one |
| 3 | 0x96 | 0 |  256 | No: op < res+one |
| 4 | 0x96 | 0 |   64 | No: op < res+one |
| 5 | 0x56 | 64 |  16 | **Yes:** op ≥ res+one |
| 6 | 0x06 | 48 |   4 | **Yes:** op ≥ res+one |
| 7 | 0x06 | 24 |   1 | No: op < res+one |
| 8 | 0x06 | 12 |   0 | No: op < res+one |

**Result:** `res[7:0]` = **12** ✓  (`⌊√150⌋ = 12`)

---

## Module Interface

```verilog
module sqrt_16bit (
    input  wire        clk,    // Rising-edge clock
    input  wire        rst_n,  // Active-low synchronous reset
    input  wire [15:0] din,    // 16-bit unsigned input  (0–65535)
    output reg  [ 7:0] dout    // 8-bit  unsigned output (0–255)
);
```

**Timing:** The result is available **1 clock cycle** after `din` is presented (the full 8 iterations unroll inside the `always` block at the same edge).

---

## Verification Strategy

### 1 — Directed Testbench (`tb/sqrt_16bit_tb_directed.v`)

Checks key input groups automatically using `$rtoi($sqrt(...))` as the golden reference:

- Corner cases: 0, 1, 2, 3, max (65535)
- Perfect squares: 0², 1², 2², …, 255²
- Representative mid-range values
- Alternating-bit stress patterns (0xAAAA, 0x5555, walk-1, walk-0)
- 100 seeded-random vectors

### 2 — Layered SystemVerilog Testbench (`tb/sqrt_16bit_tb_layered.sv`)

Full UVM-style layered environment:

```
Generator → Driver → DUT → Monitor → Scoreboard → Coverage
```

Components:

| Class | Role |
|---|---|
| `transaction` | Randomised stimulus/response packet |
| `generator` | Produces constrained-random transactions |
| `driver` | Applies stimulus through clocking block |
| `monitor` | Observes DUT outputs on every clock |
| `scoreboard` | Self-checking golden reference |
| `functional_cov` | Samples covergroups, reports % hit |
| `environment` | Wires all components; controls run |

### 3 — Functional Coverage (`tb/sqrt_16bit_tb_coverage.sv`)

| Covergroup | Bins |
|---|---|
| `cg_input` | zero, nibble_1–4, max, checkerboard, walk-1, walk-0, others |
| `cg_output` | zero, small, mid, large, max |
| `cg_cross` | Valid pairs (0→0, other→other); ignore impossible pairs |

All three groups reached **100% coverage** in the layered run.

---

## Synthesis Results — Cadence Genus (GPDK045 / 45 nm)

| Effort | Cells | Area (µm²) | Total Power (nW) |
|---|---|---|---|
| **High** | **197** | **347.13** | **17863.55** |
| Medium | 209 | 371.75 | 18584.05 |
| Low | 209 | 371.75 | 18584.05 |

- High-effort synthesis achieves the smallest area and power.
- Power is effectively **independent of clock frequency** over the explored range.

---

## Physical Design Results — Cadence Innovus (45 nm)

### Floorplan Dimensions

From the synthesised cell area (347.13 µm²):

```
Length = √347.13 + 2×1.2  ≈ 22 µm
Height = √347.13 + 2×1.71 ≈ 24 µm
```

| Parameter | Value |
|---|---|
| Die dimensions | 22 µm × 24 µm |
| Pin spacing | 0.65 µm |
| Power stripe spacing | 2.0 µm |
| Set-to-set distance | 4.6 µm |

### Post-Route Timing Summary

| Metric | Before Opt. | After Opt. |
|---|---|---|
| Die Width (µm) | 27 | **24** |
| Die Height (µm) | 25 | **22** |
| Die Area (µm²) | 675 | **528** |
| Routing Density | 68.428% | **93.519%** |
| Setup WNS | — | **+0.264 ns** ✓ |
| Hold WNS | — | **+0.014 ns** ✓ |
| Violating Paths | — | **0** ✓ |
| DRC Violations | — | **0** ✓ |

---

## Final Design Specifications

| Category | Specification |
|---|---|
| Technology node | 45 nm (GPDK045) |
| Total cell area | 347.13 µm² |
| Core density | 94.90% post-route |
| Clock frequency | 100 MHz (10 ns period) |
| Leakage power | 6.49 nW |
| Dynamic (switching) power | 8928.53 nW |
| Setup slack (WNS) | +0.264 ns |
| Hold slack (WNS) | +0.014 ns |
| Functional coverage | **100%** of defined bins |

---

## Quick Start

### Prerequisites

- Verilog simulator: **Cadence Xcelium** (recommended), QuestaSim, or Icarus Verilog
- Synthesis: **Cadence Genus** + GPDK045 standard-cell library
- P&R: **Cadence Innovus** + GPDK045 LEF/GDS files

### Run Simulations

```bash
# Make the runner executable
chmod +x scripts/run_sim.sh

# Run all three testbenches
./scripts/run_sim.sh all

# Or individually
./scripts/run_sim.sh directed   # Directed corner-case tests
./scripts/run_sim.sh layered    # Layered SV randomised tests
./scripts/run_sim.sh coverage   # Functional coverage sweep
```

### Run Synthesis (Cadence Genus)

```bash
# Update LIB_PATH and LIB_NAME in scripts/synth_genus.tcl first
genus -legacy_ui -f scripts/synth_genus.tcl
```

### Run Place-and-Route (Cadence Innovus)

```bash
# Update LIB_PATH and LEF_PATH in scripts/pnr_innovus.tcl first
innovus -batch -nowin -init scripts/pnr_innovus.tcl
```

---

## Future Work

- Pipeline the architecture for higher throughput (one result per cycle instead of per computation).
- Extend to 32-bit or 64-bit inputs (16 iterations, 16-bit output).
- Benchmark against alternative algorithms: Newton–Raphson, non-restoring square root.
- Integrate into a larger arithmetic processing subsystem.
- Add formal verification to complement simulation and coverage.

---

## References

1. C. Vonk, "Parameterized Square Root in Verilog," coertvonk.com, 2021.  
2. N. Weste and D. Harris, *CMOS VLSI Design: A Circuits and Systems Perspective*, 3rd ed., Pearson, 2004.  
3. R. J. Baker, *CMOS Circuit Design, Layout, and Simulation*, 2nd ed., Wiley-IEEE Press, 2008.  
4. J. M. Rabaey, A. Chandrakasan, and B. Nikolic, *Digital Integrated Circuits: A Design Perspective*, 2nd ed., Pearson, 2003.
