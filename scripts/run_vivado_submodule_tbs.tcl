# Batch xsim runner for submodule Vivado testbenches.
#
# Usage from repo root:
#   vivado -mode batch -source scripts/run_vivado_submodule_tbs.tcl
#
# Or from Vivado Tcl Console:
#   cd /home/anony/cpu-project-deepsleep
#   source scripts/run_vivado_submodule_tbs.tcl

set script_dir [file dirname [file normalize [info script]]]
set repo_root [file normalize [file join $script_dir ..]]
set src_dir [file join $repo_root cpu-riscv_vivado cpu-riscv.srcs sources_1 new]
set tb_dir [file join $repo_root cpu-riscv_vivado cpu-riscv.srcs sim_1 new]
set sim_root [file join $repo_root vivado_sim submodule_tbs]

set tb_tops {
    tb_alu
    tb_fetch_unit
    tb_controller
    tb_imm_gen
    tb_lsu
    tb_regfile
    tb_branch_jump_unit
    tb_hazard_forwarding
    tb_pipeline_ctrl_unit
    tb_fib_unit
    tb_popcount8_unit
    tb_fp16_classify_unit
    tb_fp16_q34_unit
}

array set tb_sources {
    tb_alu {
        alu.v
    }
    tb_fetch_unit {
        fetch_unit.v
    }
    tb_controller {
        controller.v
    }
    tb_imm_gen {
        imm_gen.v
    }
    tb_lsu {
        lsu.v
    }
    tb_regfile {
        regfile.v
    }
    tb_branch_jump_unit {
        branch_jump_unit.v
    }
    tb_hazard_forwarding {
        hazard_detect_unit.v
        forwarding_unit.v
    }
    tb_pipeline_ctrl_unit {
        pipeline_ctrl_unit.v
    }
    tb_fib_unit {
        fib_unit.v
    }
    tb_popcount8_unit {
        popcount8_unit.v
    }
    tb_fp16_classify_unit {
        fp16_classify_unit.v
    }
    tb_fp16_q34_unit {
        fp16_q34_unit.v
    }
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

set total_count 0
set pass_count 0
set fail_count 0
set failed_logs {}

puts "============================================================"
puts "Vivado submodule testbench batch"
puts "Repo root : $repo_root"
puts "RTL dir   : $src_dir"
puts "TB dir    : $tb_dir"
puts "Sim root  : $sim_root"
puts "============================================================"

foreach tb_top $tb_tops {
    incr total_count
    puts ""
    puts "RUN $tb_top"

    set tb_file [file join $tb_dir ${tb_top}.v]
    set work_dir [file join $sim_root $tb_top]
    set xvlog_log [file join $work_dir xvlog.log]
    set xelab_log [file join $work_dir xelab.log]
    set xsim_log [file join $work_dir xsim.log]
    set failed 0

    file mkdir $work_dir

    if {![file exists $tb_file]} {
        puts "FAIL $tb_top"
        puts "  missing testbench: $tb_file"
        incr fail_count
        lappend failed_logs "$tb_top missing testbench $tb_file"
        continue
    }

    set verilog_files {}
    foreach src_name $tb_sources($tb_top) {
        set src_file [file join $src_dir $src_name]
        if {![file exists $src_file]} {
            puts "FAIL $tb_top"
            puts "  missing RTL source: $src_file"
            incr fail_count
            lappend failed_logs "$tb_top missing RTL source $src_file"
            set failed 1
            break
        }
        lappend verilog_files $src_file
    }
    if {$failed} {
        continue
    }
    lappend verilog_files $tb_file

    set old_dir [pwd]
    cd $work_dir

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

    if {$xvlog_rc == 0 && $xelab_rc == 0 && $xsim_rc == 0 && $has_pass && !$has_fail} {
        puts "PASS $tb_top"
        incr pass_count
    } else {
        puts "FAIL $tb_top"
        if {$xvlog_rc != 0} {
            puts "  xvlog failed: $xvlog_log"
            lappend failed_logs "$tb_top xvlog $xvlog_log"
        } elseif {$xelab_rc != 0} {
            puts "  xelab failed: $xelab_log"
            lappend failed_logs "$tb_top xelab $xelab_log"
        } else {
            puts "  xsim failed or PASS marker missing: $xsim_log"
            lappend failed_logs "$tb_top xsim $xsim_log"
        }
        incr fail_count
    }
}

puts ""
puts "============================================================"
puts "Vivado submodule testbench summary"
puts "TOTAL: $total_count"
puts "PASS: $pass_count"
puts "FAIL: $fail_count"

if {$fail_count > 0} {
    puts ""
    puts "Failed logs:"
    foreach item $failed_logs {
        puts "  $item"
    }
}
puts "============================================================"

if {$fail_count > 0} {
    return -code error "one or more submodule testbenches failed"
}
