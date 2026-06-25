# =============================================================
#  File    : synth_genus.tcl
#  Project : 16-bit Binary Square Rooter – Genus Synthesis Script
#  Course  : EEE468 – VLSI Laboratory, BUET
#  Group   : Section G2, Group 08
# -------------------------------------------------------------
#  Usage:
#    genus -legacy_ui -f scripts/synth_genus.tcl
#  OR
#    genus -f scripts/synth_genus.tcl
#
#  Outputs (written to out/):
#    sqrt_16bit_synth.v      – synthesised gate-level netlist
#    sqrt_16bit_synth.sdc    – forward-annotated SDC
#    sqrt_16bit_<effort>.rpt – area / timing / power reports
# =============================================================

# -------------------------------------------------------------
# 0. User-configurable parameters
# -------------------------------------------------------------
set DESIGN_NAME  sqrt_16bit
set RTL_FILE     src/sqrt_16bit.v
set SDC_FILE     scripts/sqrt_16bit.sdc
set LIB_PATH     /path/to/gpdk045/libs   ;# <-- update for your PDK
set LIB_NAME     gpdk045_tt.lib          ;# <-- typical-typical corner

set EFFORT       high     ;# low | medium | high
set OUT_DIR      out

# -------------------------------------------------------------
# 1. Setup output directory
# -------------------------------------------------------------
file mkdir $OUT_DIR

# -------------------------------------------------------------
# 2. Read and link the standard-cell library
# -------------------------------------------------------------
set_attribute lib_search_path $LIB_PATH
read_libs $LIB_NAME

# -------------------------------------------------------------
# 3. Read RTL
# -------------------------------------------------------------
read_hdl -language verilog $RTL_FILE
elaborate $DESIGN_NAME

# Confirm top-level module
check_design -unresolved

# -------------------------------------------------------------
# 4. Apply timing constraints
# -------------------------------------------------------------
read_sdc $SDC_FILE

# -------------------------------------------------------------
# 5. Synthesise
# -------------------------------------------------------------
# Generic synthesis (technology-independent)
syn_generic -effort $EFFORT

# Technology mapping (maps to cells in the library)
syn_map -effort $EFFORT

# Post-mapping optimisation
syn_opt -effort $EFFORT

# -------------------------------------------------------------
# 6. Write outputs
# -------------------------------------------------------------
# Gate-level netlist
write_hdl -mapped > $OUT_DIR/${DESIGN_NAME}_synth.v

# Forward-annotated SDC (for P&R tool)
write_sdc > $OUT_DIR/${DESIGN_NAME}_synth.sdc

# -------------------------------------------------------------
# 7. Reports
# -------------------------------------------------------------
report timing -nworst 10 \
    > $OUT_DIR/${DESIGN_NAME}_timing_${EFFORT}.rpt

report area \
    > $OUT_DIR/${DESIGN_NAME}_area_${EFFORT}.rpt

report power \
    > $OUT_DIR/${DESIGN_NAME}_power_${EFFORT}.rpt

report gates \
    > $OUT_DIR/${DESIGN_NAME}_gates_${EFFORT}.rpt

# Print a quick summary to the console
report timing -nworst 5
report area
report power

# -------------------------------------------------------------
# 8. Synthesis comparison: run all three effort levels
#    (comment this block out if you only want one run)
# -------------------------------------------------------------
proc run_effort_sweep {design rtl sdc lib_path lib_name out_dir} {
    foreach effort {low medium high} {
        puts "\n===== Synthesis Effort: $effort ====="
        set_attribute lib_search_path $lib_path
        read_libs $lib_name
        read_hdl -language verilog $rtl
        elaborate $design
        read_sdc $sdc
        syn_generic -effort $effort
        syn_map     -effort $effort
        syn_opt     -effort $effort
        report area   > ${out_dir}/${design}_area_${effort}.rpt
        report power  > ${out_dir}/${design}_power_${effort}.rpt
        report timing > ${out_dir}/${design}_timing_${effort}.rpt
    }
}

# Uncomment the line below to run all three effort levels:
# run_effort_sweep $DESIGN_NAME $RTL_FILE $SDC_FILE $LIB_PATH $LIB_NAME $OUT_DIR

exit
