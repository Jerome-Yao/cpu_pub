# calculator.xdc
# Pin constraints for calculator_top on EGo1 (XC7A35T-1CSG324C)

create_clock -name clk -period 10.000 [get_ports clk]

# ── System ────────────────────────────────────────────────────────
set_property PACKAGE_PIN P17 [get_ports clk]
set_property IOSTANDARD LVCMOS33 [get_ports clk]

set_property PACKAGE_PIN P15 [get_ports rst_n]
set_property IOSTANDARD LVCMOS33 [get_ports rst_n]
set_property PULLUP true [get_ports rst_n]

# ── PS/2 keyboard ─────────────────────────────────────────────────
set_property PACKAGE_PIN K5 [get_ports ps2_clk]
set_property IOSTANDARD LVCMOS33 [get_ports ps2_clk]
set_property PULLUP true [get_ports ps2_clk]

set_property PACKAGE_PIN L4 [get_ports ps2_data]
set_property IOSTANDARD LVCMOS33 [get_ports ps2_data]
set_property PULLUP true [get_ports ps2_data]

# ── 7-segment block 0 segments (DN0: LED0_CA ~ LED0_DP) ──────────
# seg0[6:0] = {A,B,C,D,E,F,G}
set_property PACKAGE_PIN B4 [get_ports {seg0[6]}]   ;# A0
set_property IOSTANDARD LVCMOS33 [get_ports {seg0[6]}]
set_property PACKAGE_PIN A4 [get_ports {seg0[5]}]   ;# B0
set_property IOSTANDARD LVCMOS33 [get_ports {seg0[5]}]
set_property PACKAGE_PIN A3 [get_ports {seg0[4]}]   ;# C0
set_property IOSTANDARD LVCMOS33 [get_ports {seg0[4]}]
set_property PACKAGE_PIN B1 [get_ports {seg0[3]}]   ;# D0
set_property IOSTANDARD LVCMOS33 [get_ports {seg0[3]}]
set_property PACKAGE_PIN A1 [get_ports {seg0[2]}]   ;# E0
set_property IOSTANDARD LVCMOS33 [get_ports {seg0[2]}]
set_property PACKAGE_PIN B3 [get_ports {seg0[1]}]   ;# F0
set_property IOSTANDARD LVCMOS33 [get_ports {seg0[1]}]
set_property PACKAGE_PIN B2 [get_ports {seg0[0]}]   ;# G0
set_property IOSTANDARD LVCMOS33 [get_ports {seg0[0]}]
set_property PACKAGE_PIN D5 [get_ports seg0_dp]      ;# DP0
set_property IOSTANDARD LVCMOS33 [get_ports seg0_dp]

# ── 7-segment block 0 digit selects (DN0_K1~K4) ───────────────────
set_property PACKAGE_PIN G2 [get_ports {dig0_sel[0]}] ;# DN0_K1
set_property IOSTANDARD LVCMOS33 [get_ports {dig0_sel[0]}]
set_property PACKAGE_PIN C2 [get_ports {dig0_sel[1]}] ;# DN0_K2
set_property IOSTANDARD LVCMOS33 [get_ports {dig0_sel[1]}]
set_property PACKAGE_PIN C1 [get_ports {dig0_sel[2]}] ;# DN0_K3
set_property IOSTANDARD LVCMOS33 [get_ports {dig0_sel[2]}]
set_property PACKAGE_PIN H1 [get_ports {dig0_sel[3]}] ;# DN0_K4
set_property IOSTANDARD LVCMOS33 [get_ports {dig0_sel[3]}]

# ── 7-segment block 1 segments (DN1: LED1_CA ~ LED1_DP, unused) ──
set_property PACKAGE_PIN D4 [get_ports {seg1[6]}]   ;# A1
set_property IOSTANDARD LVCMOS33 [get_ports {seg1[6]}]
set_property PACKAGE_PIN E3 [get_ports {seg1[5]}]   ;# B1
set_property IOSTANDARD LVCMOS33 [get_ports {seg1[5]}]
set_property PACKAGE_PIN D3 [get_ports {seg1[4]}]   ;# C1
set_property IOSTANDARD LVCMOS33 [get_ports {seg1[4]}]
set_property PACKAGE_PIN F4 [get_ports {seg1[3]}]   ;# D1
set_property IOSTANDARD LVCMOS33 [get_ports {seg1[3]}]
set_property PACKAGE_PIN F3 [get_ports {seg1[2]}]   ;# E1
set_property IOSTANDARD LVCMOS33 [get_ports {seg1[2]}]
set_property PACKAGE_PIN E2 [get_ports {seg1[1]}]   ;# F1
set_property IOSTANDARD LVCMOS33 [get_ports {seg1[1]}]
set_property PACKAGE_PIN D2 [get_ports {seg1[0]}]   ;# G1
set_property IOSTANDARD LVCMOS33 [get_ports {seg1[0]}]
set_property PACKAGE_PIN H2 [get_ports seg1_dp]      ;# DP1
set_property IOSTANDARD LVCMOS33 [get_ports seg1_dp]

# ── 7-segment block 1 digit selects (DN1_K1~K4, unused) ───────────
set_property PACKAGE_PIN G1 [get_ports {dig1_sel[0]}] ;# DN1_K1
set_property IOSTANDARD LVCMOS33 [get_ports {dig1_sel[0]}]
set_property PACKAGE_PIN F1 [get_ports {dig1_sel[1]}] ;# DN1_K2
set_property IOSTANDARD LVCMOS33 [get_ports {dig1_sel[1]}]
set_property PACKAGE_PIN E1 [get_ports {dig1_sel[2]}] ;# DN1_K3
set_property IOSTANDARD LVCMOS33 [get_ports {dig1_sel[2]}]
set_property PACKAGE_PIN G6 [get_ports {dig1_sel[3]}] ;# DN1_K4
set_property IOSTANDARD LVCMOS33 [get_ports {dig1_sel[3]}]

set_false_path -from [get_ports rst_n]
