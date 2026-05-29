create_clock -name clk -period 10.000 [get_ports clk]

set_property PACKAGE_PIN P17 [get_ports clk]
set_property IOSTANDARD LVCMOS33 [get_ports clk]

set_property PACKAGE_PIN P15 [get_ports rst_n]
set_property IOSTANDARD LVCMOS33 [get_ports rst_n]

set_property PACKAGE_PIN N5 [get_ports uart_rx]
set_property IOSTANDARD LVCMOS33 [get_ports uart_rx]

set_property PACKAGE_PIN T4 [get_ports uart_tx]
set_property IOSTANDARD LVCMOS33 [get_ports uart_tx]

set_property PACKAGE_PIN P5 [get_ports mode]
set_property IOSTANDARD LVCMOS33 [get_ports mode]

# PS/2 keyboard interface (J4 connector via PIC24FJ128 bridge)
set_property PACKAGE_PIN K5 [get_ports ps2_clk]
set_property IOSTANDARD LVCMOS33 [get_ports ps2_clk]

set_property PACKAGE_PIN L4 [get_ports ps2_data]
set_property IOSTANDARD LVCMOS33 [get_ports ps2_data]

# LEDs (D1_0 ~ D1_5)
set_property PACKAGE_PIN K3 [get_ports {led[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led[0]}]

set_property PACKAGE_PIN M1 [get_ports {led[1]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led[1]}]

set_property PACKAGE_PIN L1 [get_ports {led[2]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led[2]}]

set_property PACKAGE_PIN K6 [get_ports {led[3]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led[3]}]

set_property PACKAGE_PIN J5 [get_ports {led[4]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led[4]}]

set_property PACKAGE_PIN H5 [get_ports {led[5]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led[5]}]

# ── Debug LEDs D2_0 ~ D2_7 ───────────────────────────────────────
set_property PACKAGE_PIN K2 [get_ports {dbg_led[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {dbg_led[0]}]
set_property PACKAGE_PIN J2 [get_ports {dbg_led[1]}]
set_property IOSTANDARD LVCMOS33 [get_ports {dbg_led[1]}]
set_property PACKAGE_PIN J3 [get_ports {dbg_led[2]}]
set_property IOSTANDARD LVCMOS33 [get_ports {dbg_led[2]}]
set_property PACKAGE_PIN H4 [get_ports {dbg_led[3]}]
set_property IOSTANDARD LVCMOS33 [get_ports {dbg_led[3]}]
set_property PACKAGE_PIN J4 [get_ports {dbg_led[4]}]
set_property IOSTANDARD LVCMOS33 [get_ports {dbg_led[4]}]
set_property PACKAGE_PIN G3 [get_ports {dbg_led[5]}]
set_property IOSTANDARD LVCMOS33 [get_ports {dbg_led[5]}]
set_property PACKAGE_PIN G4 [get_ports {dbg_led[6]}]
set_property IOSTANDARD LVCMOS33 [get_ports {dbg_led[6]}]
set_property PACKAGE_PIN F6 [get_ports {dbg_led[7]}]
set_property IOSTANDARD LVCMOS33 [get_ports {dbg_led[7]}]

# ── 7-segment display block 0 (DN0) ─────────────────────────────
# seg0[6:0] = {A,B,C,D,E,F,G}
set_property PACKAGE_PIN B4 [get_ports {seg0[6]}]
set_property IOSTANDARD LVCMOS33 [get_ports {seg0[6]}]
set_property PACKAGE_PIN A4 [get_ports {seg0[5]}]
set_property IOSTANDARD LVCMOS33 [get_ports {seg0[5]}]
set_property PACKAGE_PIN A3 [get_ports {seg0[4]}]
set_property IOSTANDARD LVCMOS33 [get_ports {seg0[4]}]
set_property PACKAGE_PIN B1 [get_ports {seg0[3]}]
set_property IOSTANDARD LVCMOS33 [get_ports {seg0[3]}]
set_property PACKAGE_PIN A1 [get_ports {seg0[2]}]
set_property IOSTANDARD LVCMOS33 [get_ports {seg0[2]}]
set_property PACKAGE_PIN B3 [get_ports {seg0[1]}]
set_property IOSTANDARD LVCMOS33 [get_ports {seg0[1]}]
set_property PACKAGE_PIN B2 [get_ports {seg0[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {seg0[0]}]
set_property PACKAGE_PIN D5 [get_ports seg0_dp]
set_property IOSTANDARD LVCMOS33 [get_ports seg0_dp]
# DN0 digit selects (active low)
set_property PACKAGE_PIN G2 [get_ports {dig0_sel[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {dig0_sel[0]}]
set_property PACKAGE_PIN C2 [get_ports {dig0_sel[1]}]
set_property IOSTANDARD LVCMOS33 [get_ports {dig0_sel[1]}]
set_property PACKAGE_PIN C1 [get_ports {dig0_sel[2]}]
set_property IOSTANDARD LVCMOS33 [get_ports {dig0_sel[2]}]
set_property PACKAGE_PIN H1 [get_ports {dig0_sel[3]}]
set_property IOSTANDARD LVCMOS33 [get_ports {dig0_sel[3]}]

# ── 7-segment display block 1 (DN1, unused but constrained) ──────
set_property PACKAGE_PIN D4 [get_ports {seg1[6]}]
set_property IOSTANDARD LVCMOS33 [get_ports {seg1[6]}]
set_property PACKAGE_PIN E3 [get_ports {seg1[5]}]
set_property IOSTANDARD LVCMOS33 [get_ports {seg1[5]}]
set_property PACKAGE_PIN D3 [get_ports {seg1[4]}]
set_property IOSTANDARD LVCMOS33 [get_ports {seg1[4]}]
set_property PACKAGE_PIN F4 [get_ports {seg1[3]}]
set_property IOSTANDARD LVCMOS33 [get_ports {seg1[3]}]
set_property PACKAGE_PIN F3 [get_ports {seg1[2]}]
set_property IOSTANDARD LVCMOS33 [get_ports {seg1[2]}]
set_property PACKAGE_PIN E2 [get_ports {seg1[1]}]
set_property IOSTANDARD LVCMOS33 [get_ports {seg1[1]}]
set_property PACKAGE_PIN D2 [get_ports {seg1[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {seg1[0]}]
set_property PACKAGE_PIN H2 [get_ports seg1_dp]
set_property IOSTANDARD LVCMOS33 [get_ports seg1_dp]
set_property PACKAGE_PIN G1 [get_ports {dig1_sel[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {dig1_sel[0]}]
set_property PACKAGE_PIN F1 [get_ports {dig1_sel[1]}]
set_property IOSTANDARD LVCMOS33 [get_ports {dig1_sel[1]}]
set_property PACKAGE_PIN E1 [get_ports {dig1_sel[2]}]
set_property IOSTANDARD LVCMOS33 [get_ports {dig1_sel[2]}]
set_property PACKAGE_PIN G6 [get_ports {dig1_sel[3]}]
set_property IOSTANDARD LVCMOS33 [get_ports {dig1_sel[3]}]

set_false_path -from [get_ports rst_n]

# logic_clk = clk / 4 (25 MHz when clk = 100 MHz). Vivado normally fails to
# auto-infer this from `wire logic_clk = clk_div[1]`, so declare it explicitly.
# -source must point at the master-clock port so Vivado can trace through
# the auto-inserted BUFG that fans logic_clk out to the CPU.
create_generated_clock -name logic_clk \
    -source [get_ports clk] \
    -divide_by 4 \
    [get_pins clk_div_reg[1]/Q]
