# Create a Vivado project for the current RTL tree.
#
# Run from the repository root in Vivado Tcl Shell:
#   vivado -mode batch -source scripts/create_vivado_project.tcl
#
# Or from Vivado GUI Tcl Console:
#   cd C:/Users/JLee/cpu-project-deepsleep
#   source scripts/create_vivado_project.tcl

set repo_root [file normalize [pwd]]
set project_dir [file join $repo_root cpu-riscv_vivado cpu-riscv]
set project_name cpu-riscv
set part_name xc7a35tcsg324-1

create_project $project_name $project_dir -part $part_name -force

set rtl_dir [file join $repo_root cpu-riscv_vivado cpu-riscv.srcs sources_1 new]
set constr_file [file join $repo_root cpu-riscv_vivado cpu-riscv.srcs constrs_1 new cpu_riscv_timing.xdc]
set batch_hex [file join $rtl_dir batch_test.mem]

add_files -fileset sources_1 [glob -nocomplain [file join $rtl_dir *.v]]
add_files -fileset sources_1 $batch_hex
set_property file_type {Memory Initialization Files} [get_files [file normalize $batch_hex]]

add_files -fileset constrs_1 $constr_file

set_property top TopDebug [current_fileset]
update_compile_order -fileset sources_1

puts "Created Vivado project:"
puts "  [file join $project_dir ${project_name}.xpr]"
puts "Top module:"
puts "  TopDebug"
puts "Memory init file:"
puts "  $batch_hex"
