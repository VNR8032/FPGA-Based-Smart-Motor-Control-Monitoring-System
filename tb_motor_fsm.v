`timescale 1ns/1ps
// =============================================================================
// tb_motor_fsm.v
// Walks the FSM through IDLE -> RUNNING -> STOPPING -> IDLE, then forces a
// fault mid-run and checks it latches until clear_fault, and that
// fault_detected overrides start_cmd.
// Run: iverilog -o sim tb_motor_fsm.v ../rtl/motor_fsm.v && vvp sim
// =============================================================================

module tb_motor_fsm;

    localparam S_IDLE = 2'b00, S_RUNNING = 2'b01, S_STOPPING = 2'b10, S_FAULT = 2'b11;

    reg clk = 0;
    reg rst_n = 0;
    reg start_cmd = 0;
    reg stop_cmd = 0;
    reg fault_detected = 0;
    reg clear_fault = 0;

    wire motor_enable;
    wire [1:0] state_out;
    wire fault_latched;

    motor_fsm dut (
        .clk(clk), .rst_n(rst_n),
        .start_cmd(start_cmd), .stop_cmd(stop_cmd),
        .fault_detected(fault_detected), .clear_fault(clear_fault),
        .motor_enable(motor_enable), .state_out(state_out), .fault_latched(fault_latched)
    );

    always #5 clk = ~clk;

    task check_state(input [1:0] expected, input [127:0] label);
        begin
            if (state_out !== expected) begin
                $display("FAIL [%0s]: state=%0d expected=%0d", label, state_out, expected);
                $finish;
            end else begin
                $display("OK   [%0s]: state=%0d", label, state_out);
            end
        end
    endtask

    initial begin
        $dumpfile("tb_motor_fsm.vcd");
        $dumpvars(0, tb_motor_fsm);

        rst_n = 0;
        repeat (2) @(posedge clk);
        rst_n = 1;
        @(posedge clk);
        check_state(S_IDLE, "after reset");

        // Start the motor
        start_cmd = 1;
        @(posedge clk);
        start_cmd = 0;
        @(posedge clk); // one extra cycle for the registered output to update
        check_state(S_RUNNING, "after start_cmd");
        if (motor_enable !== 1'b1) begin
            $display("FAIL: motor_enable not asserted while RUNNING");
            $finish;
        end

        // Stop the motor -> STOPPING -> IDLE
        stop_cmd = 1;
        @(posedge clk);
        stop_cmd = 0;
        @(posedge clk);
        check_state(S_STOPPING, "after stop_cmd");
        @(posedge clk);
        check_state(S_IDLE, "after stopping ramp-down");

        // Start again, then trigger a fault mid-run
        start_cmd = 1;
        @(posedge clk);
        start_cmd = 0;
        @(posedge clk);
        check_state(S_RUNNING, "running again");

        fault_detected = 1;
        @(posedge clk);
        @(posedge clk);
        check_state(S_FAULT, "fault forces FAULT state");
        if (motor_enable !== 1'b0) begin
            $display("FAIL: motor_enable still high during FAULT");
            $finish;
        end

        // start_cmd should NOT escape FAULT while fault_detected is still asserted
        start_cmd = 1;
        @(posedge clk);
        @(posedge clk);
        check_state(S_FAULT, "start_cmd ignored while faulted");
        start_cmd = 0;

        // Now clear the fault condition and acknowledge it
        fault_detected = 0;
        clear_fault = 1;
        @(posedge clk);
        clear_fault = 0;
        @(posedge clk);
        check_state(S_IDLE, "after clear_fault");

        $display("PASS: all motor_fsm checks passed");
        $finish;
    end

endmodule
