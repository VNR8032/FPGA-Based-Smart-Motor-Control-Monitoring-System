`timescale 1ns/1ps
// =============================================================================
// tb_pwm_generator.v
// Checks that pwm_out is high for `duty_cycle` counts out of every 256, and
// that pwm_out stays low whenever enable is deasserted.
// Run: iverilog -o sim tb_pwm_generator.v ../rtl/pwm_generator.v && vvp sim
// =============================================================================

module tb_pwm_generator;

    reg clk = 0;
    reg rst_n = 0;
    reg enable = 0;
    reg [7:0] duty_cycle = 8'd0;
    wire pwm_out;

    integer high_count;
    integer i;

    pwm_generator #(.PWM_RES(8)) dut (
        .clk(clk),
        .rst_n(rst_n),
        .enable(enable),
        .duty_cycle(duty_cycle),
        .pwm_out(pwm_out)
    );

    always #5 clk = ~clk; // 100MHz test clock

    initial begin
        $dumpfile("tb_pwm_generator.vcd");
        $dumpvars(0, tb_pwm_generator);

        // Reset
        rst_n = 0; enable = 0; duty_cycle = 8'd0;
        repeat (4) @(posedge clk);
        rst_n = 1;

        // Test 1: enable low -> pwm_out must stay low regardless of duty_cycle
        duty_cycle = 8'd200;
        repeat (10) @(posedge clk);
        if (pwm_out !== 1'b0) begin
            $display("FAIL: pwm_out high while enable=0");
            $finish;
        end

        // Test 2: 50% duty cycle -> ~128 high out of 256 cycles
        enable = 1;
        duty_cycle = 8'd128;
        high_count = 0;
        for (i = 0; i < 256; i = i + 1) begin
            @(posedge clk);
            if (pwm_out) high_count = high_count + 1;
        end
        $display("50%% duty: high_count = %0d (expected ~128)", high_count);
        if (high_count < 120 || high_count > 136) begin
            $display("FAIL: duty cycle out of tolerance");
            $finish;
        end

        // Test 3: 0% duty cycle -> pwm_out never high
        duty_cycle = 8'd0;
        high_count = 0;
        for (i = 0; i < 256; i = i + 1) begin
            @(posedge clk);
            if (pwm_out) high_count = high_count + 1;
        end
        if (high_count != 0) begin
            $display("FAIL: pwm_out toggled at 0%% duty cycle");
            $finish;
        end

        $display("PASS: all pwm_generator checks passed");
        $finish;
    end

endmodule
