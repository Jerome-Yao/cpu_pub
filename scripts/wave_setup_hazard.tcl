# wave_setup_hazard.tcl
#
# One-click waveform setup for hazard demo capture.
#
# After Run Behavioral Simulation opens with tb_topdebug_hazard_wave as top,
# run in Tcl Console:
#     source scripts/wave_setup_hazard.tcl
# It will: (1) add all 7 signals, (2) restart, (3) run 5us.
# Then zoom to the three regions described in docs/video-script.html.

set PIPE  /tb_topdebug_hazard_wave/dut/u_top_debug_system/u_cpu_riscv_top/u_pipeline_core
set DMEM  /tb_topdebug_hazard_wave/dut/u_top_debug_system/u_data_memory

# ---- pipeline + hazard signals ----
add_wave -divider "PC + IMEM"
add_wave -radix hex      ${PIPE}/u_fetch/pc_if
add_wave -radix hex      ${PIPE}/idex_pc
add_wave -radix hex      ${PIPE}/exmem_pc

add_wave -divider "Hazard control"
add_wave -radix unsigned ${PIPE}/u_hdu/hazard_hit
add_wave -radix binary   ${PIPE}/u_fwd_alu/fwd_a_sel
add_wave -radix binary   ${PIPE}/u_fwd_alu/fwd_b_sel
add_wave -radix unsigned ${PIPE}/redirect_valid_ex_raw
add_wave -radix unsigned ${PIPE}/flush_ifid_local
add_wave -radix unsigned ${PIPE}/flush_idex_local

add_wave -divider "Regfile values"
add_wave -radix unsigned ${PIPE}/u_regfile/regs[10]
add_wave -radix unsigned ${PIPE}/u_regfile/regs[11]
add_wave -radix unsigned ${PIPE}/u_regfile/regs[4]
add_wave -radix unsigned ${PIPE}/u_regfile/regs[15]

add_wave -divider "DMEM observation points"
add_wave -radix unsigned ${DMEM}/mem[128]
add_wave -radix unsigned ${DMEM}/mem[129]
add_wave -radix unsigned ${DMEM}/mem[130]
add_wave -radix unsigned ${DMEM}/mem[131]

restart
run 5us

puts ""
puts "================================================================"
puts " Wave setup done. Three regions to screenshot:"
puts "  1) load-use  : find pc_if showing 0x20 for 2 consecutive cycles"
puts "  2) forwarding: find fwd_a_sel transition from 00 to 10"
puts "  3) branch    : find redirect_valid_ex_raw + flush_*_local both high"
puts ""
puts " DMEM final values (should be):"
puts "   mem[128] (0x200) = 25"
puts "   mem[129] (0x204) = 32"
puts "   mem[130] (0x208) = 100"
puts "   mem[131] (0x20C) = 0"
puts "================================================================"
