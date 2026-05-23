# Batch xsim runner for the CPU top integration Vivado testbench.
#
# Usage from repo root:
#   vivado -mode batch -source scripts/run_vivado_cpu_integration_tb.tcl
#
# Or from Vivado Tcl Console:
#   cd C:/Users/Anony/Workspace/cpu-project-deepsleep
#   source scripts/run_vivado_cpu_integration_tb.tcl

set script_dir [file dirname [file normalize [info script]]]
set repo_root [file normalize [file join $script_dir ..]]
set src_dir [file join $repo_root cpu-riscv_vivado cpu-riscv.srcs sources_1 new]
set tb_dir [file join $repo_root cpu-riscv_vivado cpu-riscv.srcs sim_1 new]
set asm_dir [file join $repo_root assembly]
set sim_root [file join $repo_root vivado_sim cpu_integration]
set tb_top tb_cpu_riscv_top_integration

set rtl_sources {
    cpu_riscv_top.v
    single_cycle_core.v
    pipeline_core.v
    fetch_unit.v
    decode_unit.v
    controller.v
    regfile.v
    imm_gen.v
    alu.v
    mdu_unit.v
    branch_jump_unit.v
    lsu.v
    wb_mux.v
    fib_unit.v
    popcount8_unit.v
    fp16_classify_unit.v
    fp16_q34_unit.v
    hazard_detect_unit.v
    forwarding_unit.v
    pipeline_ctrl_unit.v
    debug_ctrl.v
    debug_snapshot.v
}

proc read_text_file {path} {
    set fh [open $path r]
    set data [read $fh]
    close $fh
    return $data
}

proc file_contains {path pattern} {
    if {![file exists $path]} {
        return 0
    }
    set data [read_text_file $path]
    return [expr {[string first $pattern $data] >= 0}]
}

proc run_cmd_to_log {cmd log_path} {
    set fh [open $log_path w]
    puts $fh "COMMAND: $cmd"
    puts $fh ""
    close $fh

    set rc [catch {exec {*}$cmd 2>@1} output options]
    set fh [open $log_path a]
    puts $fh $output
    close $fh
    return $rc
}

file mkdir $sim_root

set work_dir [file join $sim_root $tb_top]
set xvlog_log [file join $work_dir xvlog.log]
set xelab_log [file join $work_dir xelab.log]
set xsim_log [file join $work_dir xsim.log]
set hex_file [file join $asm_dir cpu_integration_basic.hex]
set tb_file [file join $tb_dir ${tb_top}.v]

file mkdir $work_dir

puts "============================================================"
puts "Vivado CPU top integration test"
puts "Repo root : $repo_root"
puts "RTL dir   : $src_dir"
puts "TB file   : $tb_file"
puts "HEX file  : $hex_file"
puts "Sim dir   : $work_dir"
puts "============================================================"

set verilog_files {}
foreach src_name $rtl_sources {
    set src_file [file join $src_dir $src_name]
    if {![file exists $src_file]} {
        error "missing RTL source: $src_file"
    }
    lappend verilog_files $src_file
}
if {![file exists $tb_file]} {
    error "missing testbench: $tb_file"
}
if {![file exists $hex_file]} {
    error "missing hex file: $hex_file"
}
lappend verilog_files $tb_file
file copy -force $hex_file [file join $work_dir cpu_integration_basic.hex]

set old_dir [pwd]
cd $work_dir

puts "RUN $tb_top"
set xvlog_cmd [concat [list xvlog -sv -nolog] $verilog_files]
set xvlog_rc [run_cmd_to_log $xvlog_cmd $xvlog_log]

if {$xvlog_rc == 0} {
    set xelab_cmd [list xelab -nolog -debug typical $tb_top -s ${tb_top}_sim]
    set xelab_rc [run_cmd_to_log $xelab_cmd $xelab_log]
} else {
    set xelab_rc 1
}

if {$xvlog_rc == 0 && $xelab_rc == 0} {
    set xsim_cmd [list xsim -nolog ${tb_top}_sim -R]
    set xsim_rc [run_cmd_to_log $xsim_cmd $xsim_log]
} else {
    set xsim_rc 1
}

cd $old_dir

set pass_marker "${tb_top} PASS"
set has_pass [file_contains $xsim_log $pass_marker]
set has_fail [file_contains $xsim_log "FAIL"]

puts ""
puts "============================================================"
puts "Vivado CPU top integration summary"

if {$xvlog_rc == 0 && $xelab_rc == 0 && $xsim_rc == 0 && $has_pass && !$has_fail} {
    puts "PASS: $tb_top"
    puts "LOG : $xsim_log"
    puts "============================================================"
} else {
    puts "FAIL: $tb_top"
    if {$xvlog_rc != 0} {
        puts "xvlog log: $xvlog_log"
    } elseif {$xelab_rc != 0} {
        puts "xelab log: $xelab_log"
    } else {
        puts "xsim log : $xsim_log"
    }
    puts "============================================================"
    return -code error "CPU top integration test failed"
}
