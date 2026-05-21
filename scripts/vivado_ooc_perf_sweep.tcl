# OOC timing/resource performance sweep for single_cycle_core vs pipeline_core.
#
# Run from Windows Vivado Tcl Shell when this repo is inside WSL:
#   cd //wsl.localhost/Ubuntu/home/anony/cpu-project-deepsleep
#   source scripts/vivado_ooc_perf_sweep.tcl
#
# Or run from Windows cmd/PowerShell:
#   vivado -mode batch -source //wsl.localhost/Ubuntu/home/anony/cpu-project-deepsleep/scripts/vivado_ooc_perf_sweep.tcl
#
# Optional overrides:
#   vivado -mode batch -source //wsl.localhost/Ubuntu/home/anony/cpu-project-deepsleep/scripts/vivado_ooc_perf_sweep.tcl -tclargs xc7a35tcsg324-1 2.000 10.000 0.050
#
# Outputs:
#   vivado_reports/ooc_perf_sweep/period_sweep.csv
#   vivado_reports/ooc_perf_sweep/fmax_search.csv
#   vivado_reports/ooc_perf_sweep/critical_paths_top20.csv
#   vivado_reports/ooc_perf_sweep/utilization.csv
#   vivado_reports/ooc_perf_sweep/final_summary.csv
#   vivado_reports/ooc_perf_sweep/cpi_period_diagnosis.csv

set script_dir [file dirname [file normalize [info script]]]
set repo_root [file normalize [file join $script_dir ..]]
set src_dir [file join $repo_root cpu-riscv_vivado cpu-riscv.srcs sources_1 new]
set rpt_root [file join $repo_root vivado_reports ooc_perf_sweep]
set sim_perf_log [file join $repo_root vivado_reports perf_compare xsim xsim.log]

set part_name "xc7a35tcsg324-1"
set fmax_min_period_ns 2.000
set fmax_max_period_ns 10.000
set fmax_precision_ns 0.050
set sweep_periods {10.000 7.500 5.000 4.000 3.500 3.000 2.500}
set core_tops {single_cycle_core pipeline_core}

if {$argc >= 1} {
    set part_name [lindex $argv 0]
}
if {$argc >= 2} {
    set fmax_min_period_ns [lindex $argv 1]
}
if {$argc >= 3} {
    set fmax_max_period_ns [lindex $argv 2]
}
if {$argc >= 4} {
    set fmax_precision_ns [lindex $argv 3]
}

file mkdir $rpt_root
set rtl_files [lsort [glob [file join $src_dir *.v]]]

proc reset_vivado_design {} {
    catch {close_design}
    catch {remove_files [get_files -quiet *]}
}

proc csv_escape {value} {
    set s "$value"
    regsub -all {"} $s {""} s
    return "\"$s\""
}

proc safe_prop {obj prop default_value} {
    set value $default_value
    if {[catch {set value [get_property $prop $obj]}]} {
        set value $default_value
    }
    if {$value eq ""} {
        set value $default_value
    }
    return $value
}

proc parse_design_summary_numbers {summary_text fallback_wns} {
    set in_design_summary 0
    foreach line [split $summary_text "\n"] {
        if {[string first "Design Timing Summary" $line] >= 0} {
            set in_design_summary 1
            continue
        }
        if {!$in_design_summary} {
            continue
        }
        if {[regexp {^\s*(-?[0-9]+(?:\.[0-9]+)?)\s+(-?[0-9]+(?:\.[0-9]+)?)\s+([0-9]+)\s+} $line -> wns tns failing_endpoints]} {
            return [dict create wns $wns tns $tns failing_endpoints $failing_endpoints]
        }
    }

    set fallback_tns 0.000
    set fallback_failing 0
    if {$fallback_wns < 0.0} {
        set fallback_tns $fallback_wns
        set fallback_failing 1
    }
    return [dict create wns $fallback_wns tns $fallback_tns failing_endpoints $fallback_failing]
}

proc classify_path_type {source dest} {
    set text [string tolower "$source $dest"]
    set base "other"

    if {[regexp {debug|dbg_|snapshot|perf_} $text]} {
        set base "debug-perf"
    } elseif {[regexp {forward|fwd} $text]} {
        set base "forwarding"
    } elseif {[regexp {hazard|stall|flush|bubble|hold|pipeline_ctrl|ctrl_} $text]} {
        set base "hazard"
    } elseif {[regexp {branch|jal|jalr|redirect|bju} $text]} {
        set base "branch"
    } elseif {[regexp {alu|adder|add|sub|sll|sra} $text]} {
        set base "ALU"
    } elseif {[regexp {pc_|pc_if|fetch|imem_addr} $text]} {
        set base "PC update"
    }

    if {[regexp {/(ce|cen)$} [string tolower $dest]]} {
        if {$base eq "other"} {
            set base "CE"
        } else {
            set base "${base}+CE"
        }
    }

    return $base
}

proc count_cells_by_ref {pattern} {
    return [llength [get_cells -hier -quiet -filter "REF_NAME =~ $pattern"]]
}

proc collect_utilization {} {
    set lut [count_cells_by_ref {LUT*}]
    set ff [count_cells_by_ref {FD*}]
    set carry [expr {[count_cells_by_ref {CARRY4}] + [count_cells_by_ref {CARRY8}]}]
    set bram [expr {[count_cells_by_ref {RAMB18*}] + [count_cells_by_ref {RAMB36*}]}]
    set dsp [count_cells_by_ref {DSP*}]
    return [dict create lut $lut ff $ff carry $carry bram $bram dsp $dsp]
}

proc run_ooc_route {top period_ns part_name rtl_files rpt_root tag keep_checkpoint} {
    reset_vivado_design

    set run_dir [file join $rpt_root $top $tag]
    file mkdir $run_dir

    read_verilog $rtl_files
    synth_design -top $top -part $part_name -mode out_of_context
    create_clock -name clk -period $period_ns [get_ports clk]
    opt_design
    place_design
    route_design

    set summary_file [file join $run_dir timing_summary.rpt]
    set setup_file [file join $run_dir setup_top20.rpt]
    set util_file [file join $run_dir utilization.rpt]

    if {[catch {set summary_text [report_timing_summary -return_string]}]} {
        report_timing_summary -file $summary_file
        set fp [open $summary_file r]
        set summary_text [read $fp]
        close $fp
    }
    set fp [open $summary_file w]
    puts $fp $summary_text
    close $fp

    report_timing -setup -max_paths 20 -file $setup_file
    report_utilization -file $util_file

    set worst_path [lindex [get_timing_paths -setup -max_paths 1] 0]
    if {$worst_path eq ""} {
        error "No setup timing path found for $top at ${period_ns}ns"
    }

    set fallback_wns [safe_prop $worst_path SLACK 0.000]
    set timing_numbers [parse_design_summary_numbers $summary_text $fallback_wns]
    set wns [dict get $timing_numbers wns]
    set tns [dict get $timing_numbers tns]
    set failing_endpoints [dict get $timing_numbers failing_endpoints]
    set pass [expr {($wns >= 0.0) && ($tns == 0.0)}]
    set util [collect_utilization]

    if {$keep_checkpoint} {
        write_checkpoint -force [file join $run_dir ${top}_${tag}.dcp]
    }

    set paths {}
    set path_index 0
    foreach path [get_timing_paths -setup -max_paths 20] {
        incr path_index
        set src [safe_prop $path STARTPOINT_PIN "unknown"]
        set dst [safe_prop $path ENDPOINT_PIN "unknown"]
        set slack [safe_prop $path SLACK "NA"]
        set levels [safe_prop $path LOGIC_LEVELS "NA"]
        set data_delay [safe_prop $path DATAPATH_DELAY "NA"]
        set path_type [classify_path_type $src $dst]
        lappend paths [dict create index $path_index source $src dest $dst slack $slack \
                           logic_levels $levels data_delay $data_delay path_type $path_type]
    }

    set result [dict create top $top period_ns $period_ns tag $tag wns $wns tns $tns \
                    failing_endpoints $failing_endpoints pass $pass util $util paths $paths \
                    run_dir $run_dir]

    reset_vivado_design
    return $result
}

proc append_sweep_csv {csv_file result} {
    set top [dict get $result top]
    set period [dict get $result period_ns]
    set wns [dict get $result wns]
    set tns [dict get $result tns]
    set failing [dict get $result failing_endpoints]
    set pass [dict get $result pass]
    set util [dict get $result util]
    set fp [open $csv_file a]
    puts $fp [format "%s,%.3f,%.3f,%.3f,%s,%s,%d,%d,%d,%d,%d" \
                  $top $period $wns $tns $failing $pass \
                  [dict get $util lut] [dict get $util ff] [dict get $util carry] \
                  [dict get $util bram] [dict get $util dsp]]
    close $fp
}

proc append_paths_csv {csv_file result} {
    set fp [open $csv_file a]
    set top [dict get $result top]
    set period [dict get $result period_ns]
    set tag [dict get $result tag]
    foreach path [dict get $result paths] {
        puts $fp [join [list \
            [csv_escape $top] \
            [format "%.3f" $period] \
            [csv_escape $tag] \
            [dict get $path index] \
            [csv_escape [dict get $path path_type]] \
            [csv_escape [dict get $path source]] \
            [csv_escape [dict get $path dest]] \
            [dict get $path slack] \
            [dict get $path logic_levels] \
            [dict get $path data_delay]] ","]
    }
    close $fp
}

proc append_util_csv {csv_file result} {
    set fp [open $csv_file a]
    set top [dict get $result top]
    set period [dict get $result period_ns]
    set tag [dict get $result tag]
    set util [dict get $result util]
    puts $fp [format "%s,%.3f,%s,%d,%d,%d,%d,%d" \
                  $top $period $tag [dict get $util lut] [dict get $util ff] \
                  [dict get $util carry] [dict get $util bram] [dict get $util dsp]]
    close $fp
}

proc binary_search_fmax {top part_name rtl_files rpt_root min_period max_period precision search_csv paths_csv util_csv} {
    set low $min_period
    set high $max_period
    set best_result ""
    set last_result ""
    set iter 0

    while {($high - $low) > $precision} {
        incr iter
        set mid [expr {round((($low + $high) / 2.0) * 1000.0) / 1000.0}]
        set tag [format "fmax_iter_%02d_%0.3fns" $iter $mid]
        puts "FMAX search $top period=${mid}ns"

        set result [run_ooc_route $top $mid $part_name $rtl_files $rpt_root $tag 0]
        set last_result $result

        set fp [open $search_csv a]
        puts $fp [format "%s,%d,%.3f,%.3f,%.3f,%s,%s" \
                      $top $iter $mid [dict get $result wns] [dict get $result tns] \
                      [dict get $result failing_endpoints] [dict get $result pass]]
        close $fp

        if {[dict get $result pass]} {
            set best_result $result
            set high $mid
        } else {
            set low $mid
        }
    }

    if {$best_result eq ""} {
        puts "WARNING: $top did not pass in ${min_period}ns..${max_period}ns; keeping last search result"
        set best_period $max_period
    } else {
        set best_period [dict get $best_result period_ns]
    }

    set final_tag [format "fmax_final_%0.3fns" $best_period]
    puts "FMAX final characterization $top period=${best_period}ns"
    set final_result [run_ooc_route $top $best_period $part_name $rtl_files $rpt_root $final_tag 1]
    append_paths_csv $paths_csv $final_result
    append_util_csv $util_csv $final_result
    return $final_result
}

proc worst_path_type {result} {
    set paths [dict get $result paths]
    if {[llength $paths] == 0} {
        return "unknown"
    }
    return [dict get [lindex $paths 0] path_type]
}

proc worst_path_desc {result} {
    set paths [dict get $result paths]
    if {[llength $paths] == 0} {
        return "unknown"
    }
    set p [lindex $paths 0]
    return "[dict get $p path_type]: [dict get $p source] -> [dict get $p dest]"
}

proc write_cpi_period_diagnosis {sim_log single_period pipe_period out_csv} {
    set fp [open $out_csv w]
    puts $fp "bench,single_cycles,pipeline_cycles,cycle_required_freq_ratio,ooc_actual_freq_ratio,diagnosis"

    if {![file exists $sim_log]} {
        puts $fp "NO_SIM_LOG,,,,,run scripts/vivado_perf_compare.tcl first to generate cycle data"
        close $fp
        return [dict create cpi_limited 0 period_wins 0 missing 1]
    }

    set actual_freq_ratio [expr {$single_period / $pipe_period}]
    set cpi_limited 0
    set period_wins 0

    set in [open $sim_log r]
    while {[gets $in line] >= 0} {
        if {![string match "PERFCSV,*" $line]} {
            continue
        }
        set fields [split $line ","]
        if {[llength $fields] < 4} {
            continue
        }
        set bench [lindex $fields 1]
        set single_cycles [lindex $fields 2]
        set pipe_cycles [lindex $fields 3]
        set required_ratio [expr {1.0 * $pipe_cycles / $single_cycles}]
        if {$actual_freq_ratio >= $required_ratio} {
            set diagnosis "period_advantage_offsets_CPI"
            incr period_wins
        } else {
            set diagnosis "CPI_cycle_overhead_dominates"
            incr cpi_limited
        }
        puts $fp [format "%s,%s,%s,%.3f,%.3f,%s" \
                      $bench $single_cycles $pipe_cycles $required_ratio $actual_freq_ratio $diagnosis]
    }
    close $in
    close $fp

    return [dict create cpi_limited $cpi_limited period_wins $period_wins missing 0]
}

set sweep_csv [file join $rpt_root period_sweep.csv]
set search_csv [file join $rpt_root fmax_search.csv]
set paths_csv [file join $rpt_root critical_paths_top20.csv]
set util_csv [file join $rpt_root utilization.csv]
set summary_csv [file join $rpt_root final_summary.csv]
set cpi_csv [file join $rpt_root cpi_period_diagnosis.csv]

set fp [open $sweep_csv w]
puts $fp "core,period_ns,wns_ns,tns_ns,failing_endpoints,pass,lut,ff,carry,bram,dsp"
close $fp

set fp [open $search_csv w]
puts $fp "core,iteration,period_ns,wns_ns,tns_ns,failing_endpoints,pass"
close $fp

set fp [open $paths_csv w]
puts $fp "core,period_ns,tag,rank,path_type,source,dest,slack_ns,logic_levels,data_delay_ns"
close $fp

set fp [open $util_csv w]
puts $fp "core,period_ns,tag,lut,ff,carry,bram,dsp"
close $fp

puts "Repo root: $repo_root"
puts "Part: $part_name"
puts "Sweep periods: $sweep_periods"
puts [format "Fmax search range: %.3f..%.3f ns, precision %.3f ns" \
          $fmax_min_period_ns $fmax_max_period_ns $fmax_precision_ns]

foreach top $core_tops {
    foreach period $sweep_periods {
        set tag [format "sweep_%0.3fns" $period]
        puts "PERIOD sweep $top period=${period}ns"
        set result [run_ooc_route $top $period $part_name $rtl_files $rpt_root $tag 0]
        append_sweep_csv $sweep_csv $result
        append_paths_csv $paths_csv $result
        append_util_csv $util_csv $result
    }
}

array set final_results {}
foreach top $core_tops {
    set final_results($top) [binary_search_fmax $top $part_name $rtl_files $rpt_root \
                                 $fmax_min_period_ns $fmax_max_period_ns $fmax_precision_ns \
                                 $search_csv $paths_csv $util_csv]
}

set single_period [dict get $final_results(single_cycle_core) period_ns]
set pipe_period [dict get $final_results(pipeline_core) period_ns]
set single_fmax [expr {1000.0 / $single_period}]
set pipe_fmax [expr {1000.0 / $pipe_period}]
set fmax_ratio [expr {$pipe_fmax / $single_fmax}]
set pipeline_not_worse [expr {$pipe_fmax >= $single_fmax}]

set single_util [dict get $final_results(single_cycle_core) util]
set pipe_util [dict get $final_results(pipeline_core) util]
set lut_delta [expr {[dict get $pipe_util lut] - [dict get $single_util lut]}]
set ff_delta [expr {[dict get $pipe_util ff] - [dict get $single_util ff]}]
set carry_delta [expr {[dict get $pipe_util carry] - [dict get $single_util carry]}]
set bram_delta [expr {[dict get $pipe_util bram] - [dict get $single_util bram]}]
set dsp_delta [expr {[dict get $pipe_util dsp] - [dict get $single_util dsp]}]

set diagnosis [write_cpi_period_diagnosis $sim_perf_log $single_period $pipe_period $cpi_csv]

set fp [open $summary_csv w]
puts $fp "metric,value"
puts $fp [format "single_min_passing_period_ns,%.3f" $single_period]
puts $fp [format "pipeline_min_passing_period_ns,%.3f" $pipe_period]
puts $fp [format "single_fmax_mhz,%.3f" $single_fmax]
puts $fp [format "pipeline_fmax_mhz,%.3f" $pipe_fmax]
puts $fp [format "pipeline_fmax_div_single_fmax,%.3f" $fmax_ratio]
puts $fp "pipeline_fmax_not_worse_than_single,$pipeline_not_worse"
puts $fp "single_worst_path_type,[csv_escape [worst_path_type $final_results(single_cycle_core)]]"
puts $fp "pipeline_worst_path_type,[csv_escape [worst_path_type $final_results(pipeline_core)]]"
puts $fp "single_worst_path,[csv_escape [worst_path_desc $final_results(single_cycle_core)]]"
puts $fp "pipeline_worst_path,[csv_escape [worst_path_desc $final_results(pipeline_core)]]"
puts $fp "pipeline_extra_lut,$lut_delta"
puts $fp "pipeline_extra_ff,$ff_delta"
puts $fp "pipeline_extra_carry,$carry_delta"
puts $fp "pipeline_extra_bram,$bram_delta"
puts $fp "pipeline_extra_dsp,$dsp_delta"
if {[dict get $diagnosis missing]} {
    puts $fp "cpi_vs_period_answer,[csv_escape {cycle data missing; run scripts/vivado_perf_compare.tcl first}]"
} elseif {[dict get $diagnosis cpi_limited] > [dict get $diagnosis period_wins]} {
    puts $fp "cpi_vs_period_answer,[csv_escape {mostly CPI/cycle overhead limited at OOC Fmax periods}]"
} else {
    puts $fp "cpi_vs_period_answer,[csv_escape {period advantage usually offsets CPI/cycle overhead at OOC Fmax periods}]"
}
close $fp

puts "OOC performance sweep complete"
puts "Summary: $summary_csv"
puts "Period sweep: $sweep_csv"
puts "Fmax search: $search_csv"
puts "Critical paths: $paths_csv"
puts "Utilization: $util_csv"
puts "CPI/period diagnosis: $cpi_csv"
