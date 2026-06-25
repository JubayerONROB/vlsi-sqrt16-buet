# =============================================================
#  File    : pnr_innovus.tcl
#  Project : 16-bit Binary Square Rooter – Innovus P&R Script
#  Course  : EEE468 – VLSI Laboratory, BUET
#  Group   : Section G2, Group 08
# -------------------------------------------------------------
#  Usage (inside Innovus):
#    innovus -init scripts/pnr_innovus.tcl
#  OR in batch mode:
#    innovus -batch -nowin -init scripts/pnr_innovus.tcl
#
#  Flow stages:
#    1. Import design (netlist + libs + SDC)
#    2. Floorplan (22 µm × 24 µm, from report)
#    3. Pin placement
#    4. Power planning (stripes)
#    5. Place standard cells
#    6. Clock-tree synthesis
#    7. Route
#    8. Post-route optimisation
#    9. Timing / geometry verification
#   10. GDS stream-out
# =============================================================

# -------------------------------------------------------------
# 0. Parameters  – update paths for your environment
# -------------------------------------------------------------
set DESIGN_NAME    sqrt_16bit
set NETLIST        out/sqrt_16bit_synth.v
set SDC            out/sqrt_16bit_synth.sdc
set LIB_PATH       /path/to/gpdk045/libs
set LEF_PATH       /path/to/gpdk045/lef
set LIB_TIMING     gpdk045_tt.lib
set LEF_TECH       gpdk045.tlef
set LEF_CELL       gpdk045.lef
set OUT_DIR        out

file mkdir $OUT_DIR

# -------------------------------------------------------------
# 1. Import design
# -------------------------------------------------------------
set_db init_design_netlist_files $NETLIST
set_db init_design_sdc_files     $SDC
set_db lib_search_path           $LIB_PATH
set_db library                   $LIB_TIMING
set_db lef_library               [list ${LEF_PATH}/${LEF_TECH} \
                                       ${LEF_PATH}/${LEF_CELL}]

init_design

# -------------------------------------------------------------
# 2. Floorplan
#    Die dimensions derived from report:
#      Cell area = 347.13 µm²
#      Length = sqrt(347.13) + 2*1.2 ≈ 22 µm
#      Height = sqrt(347.13) + 2*1.71 ≈ 24 µm
# -------------------------------------------------------------
floorPlan -su 1.0 1.0 1.2 1.2 1.2 1.2
# Alternatively, specify exact die dimensions:
# floorPlan -site unit -r [expr {24.0 / 22.0}] 0.7 1.2 1.2 1.2 1.2

# Set utilisation to match report density ≈ 93.5 %
# floorPlan -site unit -d 22 24 1.2 1.2 1.2 1.2

# -------------------------------------------------------------
# 3. Pin placement
#    26 pins total, spacing 0.65 µm (conservative, < 0.79 max)
# -------------------------------------------------------------
editPin -fixedPin -spreadDirection clockwise \
        -side Left \
        -layer metal3 \
        -spreadType start \
        -spacing 0.65 \
        -pin [get_ports *]

# -------------------------------------------------------------
# 4. Power planning
#    VDD / VSS rings
# -------------------------------------------------------------
addRing -stacked_via_top_layer metal7 \
        -stacked_via_bottom_layer metal1 \
        -type core_rings \
        -jog_distance 0.2 \
        -threshold 0.2 \
        -nets {VDD VSS} \
        -follow core \
        -layer {top metal6 bottom metal6 left metal7 right metal7} \
        -width 0.2 \
        -spacing 0.2 \
        -offset 0.2

# Power stripes
#   Stripe spacing ≈ 2 µm, set-to-set distance ≈ 4.6 µm (from report)
addStripe -stacked_via_top_layer metal7 \
          -stacked_via_bottom_layer metal6 \
          -pad_core_ring_top_layer_limit metal7 \
          -pad_core_ring_bottom_layer_limit metal6 \
          -spacing 2.0 \
          -set_to_set_distance 4.6 \
          -xleft_offset 0.2 \
          -xright_offset 0.2 \
          -block_ring_top_layer_limit metal7 \
          -block_ring_bottom_layer_limit metal6 \
          -width 0.2 \
          -layer metal6 \
          -direction horizontal \
          -nets {VDD VSS} \
          -start_offset 0.2

sroute -nets {VDD VSS}

# -------------------------------------------------------------
# 5. Place standard cells
# -------------------------------------------------------------
place_design -concurrent_macros

# Legalize placement
refinePlace -preserveRouting false

# Report placement density
reportDensity

# -------------------------------------------------------------
# 6. Clock-tree synthesis
# -------------------------------------------------------------
set_db cts_target_skew         0.1
set_db cts_max_fanout          20
set_db cts_target_max_transition 0.4
ccopt_design

# -------------------------------------------------------------
# 7. Route
# -------------------------------------------------------------
routeDesign -globalDetail

# Nano-route for signal completion
nanoRoute -drefs {MaxSameNetVia 3} \
          -viaWeight 1 \
          -effortLevel medium

# -------------------------------------------------------------
# 8. Post-route optimisation
# -------------------------------------------------------------
optDesign -postRoute -setup
optDesign -postRoute -hold

# -------------------------------------------------------------
# 9. Metal fill & filler cells
# -------------------------------------------------------------
addFiller -cell FILLCELL_X4 FILLCELL_X2 FILLCELL_X1 \
          -prefix FILL

addMetalFill -layer {metal1 metal2 metal3 metal4 metal5 metal6} \
             -nets {VDD VSS}

# -------------------------------------------------------------
# 10. Verification
# -------------------------------------------------------------
# Geometry check (DRC equivalent)
verifyGeometry
reportVerifyGeometry -report $OUT_DIR/${DESIGN_NAME}_geom.rpt

# Connectivity check
verifyConnectivity -type all
reportVerifyConnectivity -report $OUT_DIR/${DESIGN_NAME}_conn.rpt

# Timing summary
report_timing -path_type full \
              -nworst 10 \
    > $OUT_DIR/${DESIGN_NAME}_postroute_timing.rpt

report_power > $OUT_DIR/${DESIGN_NAME}_postroute_power.rpt
report_area  > $OUT_DIR/${DESIGN_NAME}_postroute_area.rpt

# Save design database
saveDesign $OUT_DIR/${DESIGN_NAME}_postroute.enc

# -------------------------------------------------------------
# 11. Stream-out GDS
# -------------------------------------------------------------
streamOut $OUT_DIR/${DESIGN_NAME}.gds \
          -mapFile ${LEF_PATH}/gds2.map \
          -stripes 1 \
          -units 2000 \
          -mode ALL

puts "\n=== Innovus P&R flow complete. Outputs in: $OUT_DIR ==="
exit
