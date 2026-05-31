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
    # Anti-DCE inputs: single-bit ports constrain timing so Vivado cannot
    # constant-fold memory contents.  The XOR adds ≤ 1 LUT delay.
    catch { set_input_delay -clock clk 0.000 [get_ports imem_runtime_xor] }
    catch { set_input_delay -clock clk 0.000 [get_ports dmem_runtime_xor] }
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

proc run_xsim_perf {rtl_files tb_file src_dir xsim_root single_period pipe_period {bench_mask 0x1F}} {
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

    # Normalize bench_mask to hex string without 0x prefix (e.g. "1F", "04")
    set mask_int [expr {$bench_mask}]
    set mask_hex [format "%X" $mask_int]
    puts [format "XSIM running with SINGLE_CLK_NS=%.3f PIPE_CLK_NS=%.3f BENCH_MASK=0x%s" \
              $single_period $pipe_period $mask_hex]
    if {[catch {exec xsim tb_cpu_riscv_pipeline_perf_metrics -tclbatch $run_tcl \
        -testplusarg [format "SINGLE_CLK_NS=%.3f" $single_period] \
        -testplusarg [format "PIPE_CLK_NS=%.3f" $pipe_period] \
        -testplusarg [format "BENCH_MASK=%s" $mask_hex] \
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

# ----------------------------------------------------------------------------
# Parse PERFCSV rows printed by tb_cpu_riscv_pipeline_perf_metrics, print a
# human-readable table to the Tcl Console, and write a clean perf_summary.csv.
# Columns mirror the answering-screen layout:
#   Benchmark | Single cycles | Pipe cycles | CPI ratio | Single time | Pipe time | Speedup
# ----------------------------------------------------------------------------
proc report_perf_summary {xsim_log_path rpt_root single_period pipe_period} {
    if {![file exists $xsim_log_path]} {
        puts "WARNING: $xsim_log_path not found, skipping perf summary"
        return
    }

    set perf_rows {}
    set fp [open $xsim_log_path r]
    while {[gets $fp line] >= 0} {
        # XSim may prepend timestamps; locate "PERFCSV," substring and split from there
        set idx [string first "PERFCSV," $line]
        if {$idx < 0} { continue }
        set csv_line [string range $line $idx end]
        set parts [split $csv_line ","]
        if {[llength $parts] < 11} { continue }
        lappend perf_rows $parts
    }
    close $fp

    if {[llength $perf_rows] == 0} {
        puts "WARNING: no PERFCSV rows found in $xsim_log_path"
        return
    }

    set single_freq [expr {1000.0 / $single_period}]
    set pipe_freq   [expr {1000.0 / $pipe_period}]
    set freq_ratio  [expr {$single_period / $pipe_period}]

    puts ""
    puts "================================================================================"
    puts " CPU Performance Comparison Summary"
    puts "================================================================================"
    puts [format " Clock period : single = %7.3f ns  (%6.2f MHz)" $single_period $single_freq]
    puts [format "                pipe   = %7.3f ns  (%6.2f MHz)" $pipe_period $pipe_freq]
    puts [format " Freq ratio   : pipeline / single = %.3fx" $freq_ratio]
    puts "--------------------------------------------------------------------------------"
    puts [format " %-26s %6s %6s %7s %11s %11s %8s" \
              "Benchmark" "S.cyc" "P.cyc" "CPI" "S.time(ns)" "P.time(ns)" "Speedup"]
    puts "--------------------------------------------------------------------------------"

    set summary_csv [file join $rpt_root perf_summary.csv]
    set out [open $summary_csv w]
    puts $out "benchmark,single_cycles,pipe_cycles,cpi_ratio,single_time_ns,pipe_time_ns,speedup"

    set total_speedup 0.0
    set count 0
    foreach row $perf_rows {
        set bench    [lindex $row 1]
        set s_cycles [lindex $row 2]
        set p_cycles [lindex $row 3]
        set s_cpi    [lindex $row 6]
        set p_cpi    [lindex $row 7]
        set s_time   [lindex $row 8]
        set p_time   [lindex $row 9]
        set speedup  [lindex $row 10]
        if {$s_cpi == 0.0} {
            set cpi_ratio 0.0
        } else {
            set cpi_ratio [expr {double($p_cpi) / double($s_cpi)}]
        }
        puts [format " %-26s %6d %6d %6.2fx %11.2f %11.2f %7.2fx" \
                  $bench $s_cycles $p_cycles $cpi_ratio $s_time $p_time $speedup]
        puts $out [format "%s,%d,%d,%.3f,%.3f,%.3f,%.3f" \
                       $bench $s_cycles $p_cycles $cpi_ratio $s_time $p_time $speedup]
        set total_speedup [expr {$total_speedup + $speedup}]
        incr count
    }
    close $out

    puts "--------------------------------------------------------------------------------"
    if {$count > 0} {
        set avg [expr {$total_speedup / $count}]
        puts [format " Average speedup over %d benchmarks: %.3fx" $count $avg]
    }
    puts "================================================================================"
    puts ""
    puts "Output files:"
    puts "  Fmax    : [file join $rpt_root timing_periods.csv]"
    puts "  Perf    : $summary_csv"
    puts "  XSim log: $xsim_log_path"
    puts ""
}

puts "Repo root: $repo_root"
puts "Part: $part_name"
puts [format "Constraint period: %.3f ns" $constraint_period_ns]

# ----------------------------------------------------------------------------
# Mode + benchmark selection (set these BEFORE `source`-ing this script)
#   set ::PERF_MODE       "xsim_only"   ;# skip synth, reuse timing_periods.csv
#   set ::PERF_BENCH_MASK 0x04          ;# 5-bit mask, 0x04 = only load_use_loop
# Defaults: full flow, all 5 benchmarks
# ----------------------------------------------------------------------------
set perf_mode "full"
set perf_bench_mask 0x1F
if {[info exists ::PERF_MODE]}       { set perf_mode       $::PERF_MODE }
if {[info exists ::PERF_BENCH_MASK]} { set perf_bench_mask $::PERF_BENCH_MASK }
puts "PERF mode: $perf_mode  | bench_mask: [format {0x%02X} [expr {$perf_bench_mask}]]"

set summary_file [file join $rpt_root timing_periods.csv]

if {$perf_mode eq "xsim_only"} {
    # Reuse Tclk from the previously-written timing_periods.csv
    if {![file exists $summary_file]} {
        error "xsim_only mode requires $summary_file from a previous full run"
    }
    set fp [open $summary_file r]
    gets $fp ;# discard header
    set line [gets $fp]; set parts [split $line ","]; set single_period [lindex $parts 1]
    set line [gets $fp]; set parts [split $line ","]; set pipe_period   [lindex $parts 1]
    close $fp
    puts [format "PERF: reusing cached Tclk single=%.3fns pipe=%.3fns (skipping synth ~10min)" \
              $single_period $pipe_period]
} else {
    # Full flow: synth both wrappers
    set single_period [impl_and_measure_period cpu_riscv_single_timing_wrapper \
                           $part_name $constraint_period_ns $rtl_files $rpt_root]
    set pipe_period [impl_and_measure_period cpu_riscv_pipeline_timing_wrapper \
                         $part_name $constraint_period_ns $rtl_files $rpt_root]

    set fp [open $summary_file w]
    puts $fp "core,period_ns,freq_mhz"
    puts $fp [format "single,%.3f,%.3f" $single_period [expr {1000.0 / $single_period}]]
    puts $fp [format "pipeline,%.3f,%.3f" $pipe_period [expr {1000.0 / $pipe_period}]]
    close $fp
}

run_xsim_perf $rtl_files $tb_file $src_dir $xsim_root $single_period $pipe_period $perf_bench_mask

# Parse XSim PERFCSV output, print a summary table to the Tcl Console,
# and emit perf_summary.csv next to timing_periods.csv.
report_perf_summary [file join $xsim_root xsim.log] $rpt_root $single_period $pipe_period
