# Out-of-context timing flow for comparing CPU core timing.
#
# This script produces two timing views for each core:
# - full_core: includes all RTL paths, including performance counters.
# - datapath: excludes performance-counter paths so the CPU datapath is visible.
#
# Run from Vivado Tcl Shell:
#   cd //wsl.localhost/Ubuntu/home/anony/cpu-project-deepsleep
#   source scripts/vivado_ooc_core_timing.tcl

set script_dir [file dirname [file normalize [info script]]]
set repo_root [file normalize [file join $script_dir ..]]
set src_dir [file join $repo_root cpu-riscv_vivado cpu-riscv.srcs sources_1 new]
set rpt_root [file join $repo_root vivado_reports ooc_core_timing]

file mkdir $rpt_root

set part_name "xc7a35tcsg324-1"
set clock_period_ns 10.000

set core_tops {
    single_cycle_core
    pipeline_core
}

proc apply_core_clock {period_ns} {
    create_clock -name clk -period $period_ns [get_ports clk]
}

proc exclude_perf_counter_paths {} {
    # Cover every counter the pipeline exposes, not just cycle/inst -- otherwise
    # the misprediction / stall / forward counters can still dominate WNS.
    set perf_regs [get_cells -hier -quiet {
        *perf_cycle_cnt_r_reg*
        *perf_inst_cnt_r_reg*
        *perf_stall_cnt_r_reg*
        *perf_load_use_stall_cnt_r_reg*
        *perf_branch_flush_cnt_r_reg*
        *perf_mispredict_cnt_r_reg*
        *perf_forward_exmem_cnt_r_reg*
        *perf_forward_memwb_cnt_r_reg*
    }]

    if {[llength $perf_regs] > 0} {
        set_false_path -from $perf_regs
        set_false_path -to $perf_regs
        puts "INFO: excluded [llength $perf_regs] performance counter registers from datapath timing"
    } else {
        puts "WARNING: no performance counter registers matched for datapath timing exclusion"
    }
}

foreach top $core_tops {
    set rpt_dir [file join $rpt_root $top]
    file mkdir $rpt_dir

    read_verilog [glob [file join $src_dir *.v]]

    synth_design -top $top -part $part_name -mode out_of_context
    apply_core_clock $clock_period_ns
    opt_design
    place_design
    route_design

    report_timing_summary -file [file join $rpt_dir full_core_timing_summary.rpt]
    report_timing -setup -max_paths 20 -file [file join $rpt_dir full_core_setup_top20.rpt]
    report_utilization -file [file join $rpt_dir full_core_utilization.rpt]

    exclude_perf_counter_paths

    report_timing_summary -file [file join $rpt_dir datapath_timing_summary.rpt]
    report_timing -setup -max_paths 20 -file [file join $rpt_dir datapath_setup_top20.rpt]

    write_checkpoint -force [file join $rpt_dir ${top}_ooc_impl.dcp]
    close_design
}
