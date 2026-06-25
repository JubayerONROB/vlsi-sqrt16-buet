# =============================================================
#  File    : sqrt_16bit.sdc
#  Project : 16-bit Binary Square Rooter
#  Course  : EEE468 – VLSI Laboratory, BUET
#  Group   : Section G2, Group 08
# -------------------------------------------------------------
#  Synopsis Design Constraints (SDC) for Cadence Genus synthesis
#  and Innovus place-and-route.
#
#  Technology : GPDK045 (45 nm generic process)
#  Target Fmax: 100 MHz  (clock period = 10 ns)
# =============================================================

# -------------------------------------------------------------
# 1. Create clock on the primary clock port
# -------------------------------------------------------------
create_clock -name clk -period 10.0 [get_ports clk]
# Add uncertainty to account for clock jitter & skew
set_clock_uncertainty -setup 0.2 [get_clocks clk]
set_clock_uncertainty -hold  0.1 [get_clocks clk]
# Model clock source latency (PLL / pad delay estimate)
set_clock_latency -source 0.5 [get_clocks clk]

# -------------------------------------------------------------
# 2. Input delays  (relative to rising clock edge)
#    Model external register-to-pad delay assumption.
#    Adjust these values to match your I/O interface timing.
# -------------------------------------------------------------
set INPUT_DELAY 0.4   ;# ns

set_input_delay -clock clk -max $INPUT_DELAY [get_ports {din[*]}]
set_input_delay -clock clk -min 0.0          [get_ports {din[*]}]
set_input_delay -clock clk -max $INPUT_DELAY [get_ports rst_n]
set_input_delay -clock clk -min 0.0          [get_ports rst_n]

# -------------------------------------------------------------
# 3. Output delays  (relative to rising clock edge)
# -------------------------------------------------------------
set OUTPUT_DELAY 0.6   ;# ns

set_output_delay -clock clk -max $OUTPUT_DELAY [get_ports {dout[*]}]
set_output_delay -clock clk -min 0.0           [get_ports {dout[*]}]

# -------------------------------------------------------------
# 4. Drive strength of primary inputs
#    Assume a 2x drive strength standard cell driving the inputs.
# -------------------------------------------------------------
set_driving_cell -lib_cell BUFX2 -pin Z [get_ports {din[*]}]
set_driving_cell -lib_cell BUFX2 -pin Z [get_ports rst_n]

# -------------------------------------------------------------
# 5. Output load
#    Assume a 10 fF fanout load on each output bit.
# -------------------------------------------------------------
set_load 0.01 [get_ports {dout[*]}]

# -------------------------------------------------------------
# 6. Operating conditions
#    Use typical process corner for primary analysis.
# -------------------------------------------------------------
# set_operating_conditions -library gpdk045 typical

# -------------------------------------------------------------
# 7. Timing exceptions
#    rst_n is treated as a false path from an asynchronous
#    perspective if multicycle timing is needed; otherwise the
#    default single-cycle constraint applies.
# -------------------------------------------------------------
# set_false_path -from [get_ports rst_n]   ;# uncomment if async reset

# -------------------------------------------------------------
# 8. Max transition / capacitance
# -------------------------------------------------------------
set_max_transition 0.4 [current_design]
set_max_capacitance 0.2 [current_design]
