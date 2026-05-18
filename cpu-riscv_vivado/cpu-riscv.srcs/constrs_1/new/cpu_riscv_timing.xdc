create_clock -name clk -period 10.000 [get_ports clk]

set_input_delay 0.000 -clock clk [get_ports rst_n]
set_false_path -from [get_ports rst_n]

set_output_delay 0.000 -clock clk [get_ports {dbg_pc[*] dbg_halted dbg_reg_data[*]}]
set_output_delay 0.000 -clock clk [get_ports {perf_cycle_cnt[*] perf_inst_cnt[*]}]
