set script_dir [file dirname [file normalize [info script]]]
set repo_root [file normalize [file join $script_dir ..]]
set src_dir [file join $repo_root cpu-riscv_vivado cpu-riscv.srcs sources_1 new]
set xdc_file [file join $repo_root cpu-riscv_vivado cpu-riscv.srcs constrs_1 new cpu_riscv_timing.xdc]
set rpt_dir [file join $repo_root vivado_reports]

file mkdir $rpt_dir

set part_name "xc7a35tcsg324-1"

set tops {
    cpu_riscv_single_timing_wrapper
    cpu_riscv_pipeline_timing_wrapper
}

foreach top $tops {
    set top_rpt_dir [file join $rpt_dir $top]
    file mkdir $top_rpt_dir

    read_verilog [glob [file join $src_dir *.v]]
    synth_design -top $top -part $part_name
    read_xdc $xdc_file
    opt_design
    place_design
    route_design

    report_timing_summary -file [file join $top_rpt_dir timing_summary.rpt]
    report_timing -setup -max_paths 10 -file [file join $top_rpt_dir timing_setup_top10.rpt]
    report_utilization -file [file join $top_rpt_dir utilization.rpt]

    write_checkpoint -force [file join $top_rpt_dir ${top}_impl.dcp]
    close_design
}
