# create_project_mmio.tcl
# Vivado Tcl script: create EGo1 MMIO project from RTL sources
#
# Usage: vivado -mode batch -source create_project_mmio.tcl

set project_name  cpu_mmio
set project_dir   ./cpu-riscv_vivado
set part_name     xc7a35tcsg324-1

# ── Create project ──────────────────────────────────────────────
create_project -force $project_name $project_dir -part $part_name

# ── Add RTL sources ─────────────────────────────────────────────
set src_dir $project_dir/cpu-riscv.srcs/sources_1/new
add_files -norecurse [glob $src_dir/*.v]

# Set library for all sources
set_property library xil_defaultlib [get_files [glob $src_dir/*.v]]

# ── Add constraints ─────────────────────────────────────────────
set xdc_dir $project_dir/cpu-riscv.srcs/constrs_1/new
add_files -fileset constrs_1 -norecurse [glob $xdc_dir/*.xdc]

# ── Set top module ──────────────────────────────────────────────
set_property top TopDebug [current_fileset]
set_property top_file {$src_dir/TopDebug.v} [current_fileset]

# ── Switch to implementation run ────────────────────────────────
# (skip simulation-only modules if they cause issues)
# launch_runs impl_1 -jobs 4
# wait_on_run impl_1

puts "============================================"
puts "Project created: $project_dir/$project_name.xpr"
puts "Top module: TopDebug"
puts ""
puts "Next steps in Vivado GUI:"
puts "  1. Open $project_dir/$project_name.xpr"
puts "  2. Run Synthesis → Implementation → Generate Bitstream"
puts "  3. Program device"
puts ""
puts "Or in batch mode:"
puts "  launch_runs impl_1 -jobs 4"
puts "  wait_on_run impl_1"
puts "============================================"
