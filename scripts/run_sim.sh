#!/usr/bin/env bash
# =============================================================
#  File    : run_sim.sh
#  Project : 16-bit Binary Square Rooter – Simulation Runner
#  Course  : EEE468 – VLSI Laboratory, BUET
#  Group   : Section G2, Group 08
# -------------------------------------------------------------
#  Usage:
#    chmod +x scripts/run_sim.sh
#    ./scripts/run_sim.sh [directed | layered | coverage | all]
#
#  Supported simulators (auto-detected in this order):
#    1. Cadence Xcelium  (xrun)
#    2. Mentor/Siemens QuestaSim / ModelSim (vlog + vsim)
#    3. Icarus Verilog   (iverilog + vvp)   — for directed only
# =============================================================

set -euo pipefail

# ---- Colour helpers -----------------------------------------
RED='\033[0;31m'; GRN='\033[0;32m'; YLW='\033[1;33m'
BLU='\033[0;34m'; NC='\033[0m'
info()  { echo -e "${BLU}[INFO]${NC}  $*"; }
ok()    { echo -e "${GRN}[PASS]${NC}  $*"; }
warn()  { echo -e "${YLW}[WARN]${NC}  $*"; }
error() { echo -e "${RED}[ERROR]${NC} $*" >&2; }

# ---- Detect simulator ----------------------------------------
if   command -v xrun    &>/dev/null; then SIM=xcelium
elif command -v vlog    &>/dev/null; then SIM=questa
elif command -v iverilog &>/dev/null; then SIM=iverilog
else
    error "No supported simulator found (xrun / vlog / iverilog)."
    exit 1
fi
info "Using simulator: $SIM"

RTL="src/sqrt_16bit.v"
TB_DIR="tb"
MODE="${1:-all}"
OUTDIR="sim_out"
mkdir -p "$OUTDIR"

# =============================================================
#  Run directed testbench
# =============================================================
run_directed() {
    info "Running DIRECTED testbench..."
    case "$SIM" in
        xcelium)
            xrun -sv "$RTL" "${TB_DIR}/sqrt_16bit_tb_directed.v" \
                 -access +r \
                 -timescale 1ns/1ps \
                 -log "$OUTDIR/directed.log" \
                 -define DUMP_WAVES \
                 | tee "$OUTDIR/directed_console.log"
            ;;
        questa)
            vlog -sv "$RTL" "${TB_DIR}/sqrt_16bit_tb_directed.v" \
                 +acc=rn \
                 -timescale "1ns/1ps"
            vsim -c sqrt_16bit_tb_directed \
                 -do "log -r /*; run -all; quit" \
                 | tee "$OUTDIR/directed_console.log"
            ;;
        iverilog)
            iverilog -g2012 -o "$OUTDIR/sim_directed" \
                     "$RTL" "${TB_DIR}/sqrt_16bit_tb_directed.v"
            vvp "$OUTDIR/sim_directed" \
                | tee "$OUTDIR/directed_console.log"
            ;;
    esac
    ok "Directed testbench complete."
}

# =============================================================
#  Run layered SV testbench (requires SystemVerilog support)
# =============================================================
run_layered() {
    info "Running LAYERED SystemVerilog testbench..."
    case "$SIM" in
        xcelium)
            xrun -sv "$RTL" "${TB_DIR}/sqrt_16bit_tb_layered.sv" \
                 -access +r \
                 -timescale 1ns/1ps \
                 -log "$OUTDIR/layered.log" \
                 | tee "$OUTDIR/layered_console.log"
            ;;
        questa)
            vlog -sv "$RTL" "${TB_DIR}/sqrt_16bit_tb_layered.sv" \
                 +acc=rn \
                 -timescale "1ns/1ps"
            vsim -c testbench \
                 -do "log -r /*; run -all; quit" \
                 | tee "$OUTDIR/layered_console.log"
            ;;
        iverilog)
            warn "Layered SV testbench requires SystemVerilog support."
            warn "Icarus Verilog has limited SV support – trying anyway."
            iverilog -g2012 -o "$OUTDIR/sim_layered" \
                     "$RTL" "${TB_DIR}/sqrt_16bit_tb_layered.sv" || {
                error "iverilog failed. Use Xcelium or QuestaSim for layered TB."
                return 1
            }
            vvp "$OUTDIR/sim_layered" \
                | tee "$OUTDIR/layered_console.log"
            ;;
    esac
    ok "Layered testbench complete."
}

# =============================================================
#  Run functional coverage testbench
# =============================================================
run_coverage() {
    info "Running COVERAGE testbench..."
    case "$SIM" in
        xcelium)
            xrun -sv "$RTL" "${TB_DIR}/sqrt_16bit_tb_coverage.sv" \
                 -access +r \
                 -timescale 1ns/1ps \
                 -coverage all \
                 -covoverwrite \
                 -log "$OUTDIR/coverage.log" \
                 | tee "$OUTDIR/coverage_console.log"
            ;;
        questa)
            vlog -sv "$RTL" "${TB_DIR}/sqrt_16bit_tb_coverage.sv" \
                 +acc=rn \
                 -timescale "1ns/1ps"
            vsim -c sqrt_16bit_tb_coverage \
                 -coverage \
                 -do "coverage save -onexit $OUTDIR/coverage.ucdb; run -all; quit" \
                 | tee "$OUTDIR/coverage_console.log"
            ;;
        iverilog)
            warn "Coverage groups require SystemVerilog. Attempting iverilog..."
            iverilog -g2012 -o "$OUTDIR/sim_coverage" \
                     "$RTL" "${TB_DIR}/sqrt_16bit_tb_coverage.sv" || {
                error "Use Xcelium or QuestaSim for coverage."
                return 1
            }
            vvp "$OUTDIR/sim_coverage" \
                | tee "$OUTDIR/coverage_console.log"
            ;;
    esac
    ok "Coverage testbench complete."
}

# =============================================================
#  Dispatch
# =============================================================
case "$MODE" in
    directed) run_directed ;;
    layered)  run_layered  ;;
    coverage) run_coverage ;;
    all)
        run_directed
        echo ""
        run_layered
        echo ""
        run_coverage
        ;;
    *)
        error "Unknown mode '$MODE'. Use: directed | layered | coverage | all"
        exit 1
        ;;
esac

info "Simulation logs saved in: $OUTDIR/"
