# Vivado end-to-end performance comparison for single-cycle vs pipeline cores.
#
# This script uses the project-local RTL directly, so it can be run from the
# Vivado Tcl Shell or in batch mode without opening a .xpr project.
#
# Run from Windows Vivado Tcl Shell when this repo is inside WSL:
#   cd //wsl.localhost/Ubuntu/home/anony/cpu-project-deepsleep
#   source scripts/vivado_perf_compare.tcl
#
# Or run from Windows cmd/PowerShell:
#   vivado -mode batch -source //wsl.localhost/Ubuntu/home/anony/cpu-project-deepsleep/scripts/vivado_perf_compare.tcl
#
# Optional overrides:
#   vivado -mode batch -source //wsl.localhost/Ubuntu/home/anony/cpu-project-deepsleep/scripts/vivado_perf_compare.tcl -tclargs xc7a35tcsg324-1 10.000
#
# Method:
#   1. Implement the single-cycle and pipeline timing wrappers.
#   2. Read routed WNS and estimate each real clock period as:
#        Tclk_ns = constraint_period_ns - WNS
#   3. Run XSim on tb_cpu_riscv_pipeline_perf_metrics.
#   4. The testbench reports:
#        total_time_ns = simulated_cycles * Tclk_ns

set script_dir [file dirname [file normalize [info script]]]
set repo_root [file normalize [file join $script_dir ..]]
set src_dir [file join $repo_root cpu-riscv_vivado cpu-riscv.srcs sources_1 new]
set sim_dir [file join $repo_root cpu-riscv_vivado cpu-riscv.srcs sim_1 new]
set rpt_root [file join $repo_root vivado_reports perf_compare]
set xsim_root [file join $repo_root vivado_reports perf_compare xsim]

set part_name "xc7a35tcsg324-1"
set constraint_period_ns 10.000

if {$argc >= 1} {
    set part_name [lindex $argv 0]
}
if {$argc >= 2} {
    set constraint_period_ns [lindex $argv 1]
}

file mkdir $rpt_root
file mkdir $xsim_root

set rtl_files [lsort [glob [file join $src_dir *.v]]]
set tb_file [file join $sim_dir tb_cpu_riscv_pipeline_perf_metrics.v]

proc reset_vivado_design {} {
    catch {close_design}
    catch {remove_files [get_files -quiet *]}
}

proc impl_and_measure_period {top part_name period_ns rtl_files rpt_root} {
    reset_vivado_design

    set rpt_dir [file join $rpt_root $top]
    file mkdir $rpt_dir

    read_verilog $rtl_files
    synth_design -top $top -part $part_name
    create_clock -name clk -period $period_ns [get_ports clk]
    # Anti-DCE XOR inputs: constrain as 0-input-delay ports so Vivado cannot
    # constant-fold memory contents, but timing reports still reflect the
    # actual CPU datapath (the XOR adds < 1 LUT delay per memory read).
    catch { set_input_delay -clock clk 0.000 [get_ports {imem_runtime_xor[*]}] }
    catch { set_input_delay -clock clk 0.000 [get_ports {dmem_runtime_xor[*]}] }
    opt_design
    place_design
    route_design

    set timing_summary [file join $rpt_dir timing_summary.rpt]
    set timing_top10 [file join $rpt_dir timing_setup_top10.rpt]
    set util_rpt [file join $rpt_dir utilization.rpt]

    report_timing_summary -file $timing_summary
    report_timing -setup -max_paths 10 -file $timing_top10
    report_utilization -file $util_rpt
    write_checkpoint -force [file join $rpt_dir ${top}_routed.dcp]

    set worst_path [lindex [get_timing_paths -setup -max_paths 1] 0]
    if {$worst_path eq ""} {
        error "No setup timing path found for $top"
    }

    set wns [get_property SLACK $worst_path]
    set real_period [expr {$period_ns - $wns}]
    if {$real_period <= 0.0} {
        set real_period 0.001
    }

    set fp [open [file join $rpt_dir period_result.txt] w]
    puts $fp "top=$top"
    puts $fp [format "constraint_period_ns=%.3f" $period_ns]
    puts $fp [format "wns_ns=%.3f" $wns]
    puts $fp [format "estimated_period_ns=%.3f" $real_period]
    puts $fp [format "estimated_freq_mhz=%.3f" [expr {1000.0 / $real_period}]]
    close $fp

    puts [format "TIMING,%s,constraint_ns=%.3f,wns_ns=%.3f,period_ns=%.3f,freq_mhz=%.3f" \
              $top $period_ns $wns $real_period [expr {1000.0 / $real_period}]]

    reset_vivado_design
    return $real_period
}

proc run_xsim_perf {rtl_files tb_file src_dir xsim_root single_period pipe_period} {
    file mkdir $xsim_root

    set xvlog_log [file join $xsim_root xvlog.log]
    set xelab_log [file join $xsim_root xelab.log]
    set xsim_log [file join $xsim_root xsim.log]
    set transcript_log [file join $xsim_root xsim_transcript.log]
    set status_file [file join $xsim_root xsim_status.txt]
    set run_tcl [file join $xsim_root run_all.tcl]

    set fp [open $status_file w]
    puts $fp "status=starting"
    close $fp

    set fp [open $run_tcl w]
    puts $fp "run all"
    puts $fp "quit"
    close $fp

    set files [concat $rtl_files [list $tb_file]]
    set old_cwd [pwd]
    cd $xsim_root

    puts "XSIM compiling RTL and performance testbench"
    if {[catch {exec xvlog -sv -i $src_dir {*}$files -log $xvlog_log} err]} {
        set fp [open $status_file w]
        puts $fp "status=xvlog_failed"
        puts $fp $err
        close $fp
        cd $old_cwd
        error "xvlog failed; see $xvlog_log"
    }

    puts "XSIM elaborating tb_cpu_riscv_pipeline_perf_metrics"
    if {[catch {exec xelab tb_cpu_riscv_pipeline_perf_metrics -snapshot tb_cpu_riscv_pipeline_perf_metrics \
        -debug typical -log $xelab_log} err]} {
        set fp [open $status_file w]
        puts $fp "status=xelab_failed"
        puts $fp $err
        close $fp
        cd $old_cwd
        error "xelab failed; see $xelab_log"
    }

    puts [format "XSIM running with SINGLE_CLK_NS=%.3f PIPE_CLK_NS=%.3f" $single_period $pipe_period]
    if {[catch {exec xsim tb_cpu_riscv_pipeline_perf_metrics -tclbatch $run_tcl \
        -testplusarg [format "SINGLE_CLK_NS=%.3f" $single_period] \
        -testplusarg [format "PIPE_CLK_NS=%.3f" $pipe_period] \
        -log $xsim_log > $transcript_log 2>@1} err]} {
        set fp [open $status_file w]
        puts $fp "status=xsim_failed"
        puts $fp $err
        close $fp
        cd $old_cwd
        error "xsim failed; see $xsim_log and $transcript_log"
    }

    set fp [open $status_file w]
    puts $fp "status=ok"
    puts $fp "xsim_log=$xsim_log"
    puts $fp "transcript_log=$transcript_log"
    close $fp

    cd $old_cwd
    puts "XSIM log: $xsim_log"
    puts "XSIM transcript: $transcript_log"
}

puts "Repo root: $repo_root"
puts "Part: $part_name"
puts [format "Constraint period: %.3f ns" $constraint_period_ns]

set single_period [impl_and_measure_period cpu_riscv_single_timing_wrapper \
                       $part_name $constraint_period_ns $rtl_files $rpt_root]
set pipe_period [impl_and_measure_period cpu_riscv_pipeline_timing_wrapper \
                     $part_name $constraint_period_ns $rtl_files $rpt_root]

set summary_file [file join $rpt_root timing_periods.csv]
set fp [open $summary_file w]
puts $fp "core,period_ns,freq_mhz"
puts $fp [format "single,%.3f,%.3f" $single_period [expr {1000.0 / $single_period}]]
puts $fp [format "pipeline,%.3f,%.3f" $pipe_period [expr {1000.0 / $pipe_period}]]
close $fp

run_xsim_perf $rtl_files $tb_file $src_dir $xsim_root $single_period $pipe_period

puts "Summary CSV: $summary_file"
puts "Performance rows are printed as PERFCSV lines in:"
puts "  [file join $xsim_root xsim.log]"
