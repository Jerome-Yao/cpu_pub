`timescale 1ns / 1ps

module tb_pipeline_ctrl_unit;
    reg hazard_stall_if;
    reg hazard_stall_id;
    reg hazard_bubble_ex;
    reg acc_stall_ex;
    reg mem_stall_mem;
    reg redirect_valid;
    reg debug_halt;
    reg debug_step;
    wire stall_if;
    wire stall_id;
    wire bubble_ex;
    wire hold_ex;
    wire hold_ifid;
    wire hold_idex;
    wire hold_exmem;
    wire hold_memwb;
    wire flush_ifid;
    wire flush_idex;
    wire pipe_run_en;
    integer errors;

    pipeline_ctrl_unit dut (
        .hazard_stall_if(hazard_stall_if),
        .hazard_stall_id(hazard_stall_id),
        .hazard_bubble_ex(hazard_bubble_ex),
        .acc_stall_ex(acc_stall_ex),
        .mem_stall_mem(mem_stall_mem),
        .redirect_valid(redirect_valid),
        .debug_halt(debug_halt),
        .debug_step(debug_step),
        .stall_if(stall_if),
        .stall_id(stall_id),
        .bubble_ex(bubble_ex),
        .hold_ex(hold_ex),
        .hold_ifid(hold_ifid),
        .hold_idex(hold_idex),
        .hold_exmem(hold_exmem),
        .hold_memwb(hold_memwb),
        .flush_ifid(flush_ifid),
        .flush_idex(flush_idex),
        .pipe_run_en(pipe_run_en)
    );

    task check1;
        input [1023:0] name;
        input got;
        input exp;
        begin
            if (got !== exp) begin
                $display("FAIL %0s: got=%0b expected=%0b", name, got, exp);
                errors = errors + 1;
            end else $display("PASS %0s", name);
        end
    endtask

    initial begin
        errors = 0;
        hazard_stall_if = 1'b1;
        hazard_stall_id = 1'b1;
        hazard_bubble_ex = 1'b1;
        acc_stall_ex = 1'b0;
        mem_stall_mem = 1'b0;
        redirect_valid = 1'b0;
        debug_halt = 1'b0;
        debug_step = 1'b0;
        #1;
        check1("hazard_stall_if", stall_if, 1'b1);
        check1("hazard_bubble_ex", bubble_ex, 1'b1);

        redirect_valid = 1'b1;
        #1;
        check1("redirect_flush_ifid", flush_ifid, 1'b1);
        check1("redirect_flush_idex", flush_idex, 1'b1);

        redirect_valid = 1'b0;
        hazard_stall_if = 1'b0;
        hazard_stall_id = 1'b0;
        hazard_bubble_ex = 1'b0;
        mem_stall_mem = 1'b1;
        #1;
        check1("mem_stall_holds_ex", hold_ex, 1'b1);
        check1("mem_stall_holds_memwb", hold_memwb, 1'b1);

        mem_stall_mem = 1'b0;
        debug_halt = 1'b1;
        debug_step = 1'b0;
        #1;
        check1("debug_halt_stall_if", stall_if, 1'b1);
        check1("debug_halt_pipe_stop", pipe_run_en, 1'b0);

        debug_step = 1'b1;
        #1;
        check1("debug_step_pipe_run", pipe_run_en, 1'b1);

        if (errors == 0) $display("tb_pipeline_ctrl_unit PASS");
        else $display("tb_pipeline_ctrl_unit FAIL errors=%0d", errors);
        $finish;
    end
endmodule
