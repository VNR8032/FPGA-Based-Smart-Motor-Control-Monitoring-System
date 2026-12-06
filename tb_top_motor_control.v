`timescale 1ns/1ps
// =============================================================================
// tb_top_motor_control.v
// End-to-end smoke test: bit-bangs a serial command stream into uart_rx_pin
// (as the STM32/ESP32 would) and checks the motor actually starts, that a
// forced overcurrent_trip stops it (after the debounce window) and lights
// led_fault, and that clear_fault + a restart brings it back to RUNNING.
//
// Run:
//   iverilog -o sim tb_top_motor_control.v ../rtl/top_motor_control.v \
//     ../rtl/uart_tx.v ../rtl/uart_rx.v ../rtl/uart_cmd_decoder.v \
//     ../rtl/motor_fsm.v ../rtl/fault_detector.v ../rtl/pwm_generator.v \
//     ../rtl/status_reporter.v
//   vvp sim
// =============================================================================

module tb_top_motor_control;

    localparam CLK_FREQ  = 1_000_000;  // scaled down so the sim finishes fast
    localparam BAUD_RATE = 115_200;
    localparam BIT_PERIOD_NS = 1_000_000_000 / BAUD_RATE;

    reg clk = 0;
    reg rst_n = 0;
    reg uart_rx_pin = 1; // idle high
    reg overcurrent_trip = 0;
    reg overtemp_trip = 0;
    reg vibration_trip = 0;

    wire uart_tx_pin, pwm_out, led_running, led_fault;

    top_motor_control #(.CLK_FREQ(CLK_FREQ), .BAUD_RATE(BAUD_RATE)) dut (
        .clk(clk), .rst_n(rst_n),
        .uart_rx_pin(uart_rx_pin), .uart_tx_pin(uart_tx_pin),
        .overcurrent_trip(overcurrent_trip),
        .overtemp_trip(overtemp_trip),
        .vibration_trip(vibration_trip),
        .pwm_out(pwm_out),
        .led_running(led_running),
        .led_fault(led_fault)
    );

    always #500 clk = ~clk; // 1MHz

    // Bit-bang one byte, 8N1, onto uart_rx_pin
    task send_byte(input [7:0] value);
        integer i;
        begin
            uart_rx_pin = 0;                      // start bit
            #(BIT_PERIOD_NS);
            for (i = 0; i < 8; i = i + 1) begin
                uart_rx_pin = value[i];
                #(BIT_PERIOD_NS);
            end
            uart_rx_pin = 1;                      // stop bit
            #(BIT_PERIOD_NS);
        end
    endtask

    initial begin
        $dumpfile("tb_top_motor_control.vcd");
        $dumpvars(0, tb_top_motor_control);

        rst_n = 0;
        repeat (4) @(posedge clk);
        rst_n = 1;
        repeat (4) @(posedge clk);

        // 1) Set duty cycle to 0x80 (CMD_SET_DUTY = 0x01)
        send_byte(8'h01);
        send_byte(8'h80);

        // 2) Start the motor (CMD_START = 0x02)
        send_byte(8'h02);
        send_byte(8'h00);

        repeat (20) @(posedge clk);
        if (led_running !== 1'b1) begin
            $display("FAIL: motor did not start after CMD_START");
            $finish;
        end
        $display("OK: motor started, led_running=1");

        // 3) Force a sustained overcurrent trip -> should latch a fault
        overcurrent_trip = 1;
        repeat (40) @(posedge clk); // > DEBOUNCE_CYCLES in fault_detector
        if (led_fault !== 1'b1 || led_running !== 1'b0) begin
            $display("FAIL: fault did not stop the motor (led_fault=%b led_running=%b)",
                      led_fault, led_running);
            $finish;
        end
        $display("OK: overcurrent correctly tripped the motor off");

        // 4) Clear the physical trip, then send CMD_CLEAR_FAULT = 0x04
        overcurrent_trip = 0;
        repeat (5) @(posedge clk);
        send_byte(8'h04);
        send_byte(8'h00);
        repeat (10) @(posedge clk);
        if (led_fault !== 1'b0) begin
            $display("FAIL: fault did not clear after CMD_CLEAR_FAULT");
            $finish;
        end
        $display("OK: fault cleared, back to IDLE");

        // 5) Restart the motor
        send_byte(8'h02);
        send_byte(8'h00);
        repeat (20) @(posedge clk);
        if (led_running !== 1'b1) begin
            $display("FAIL: motor did not restart after clearing fault");
            $finish;
        end
        $display("OK: motor restarted successfully");

        $display("PASS: all top_motor_control integration checks passed");
        $finish;
    end

endmodule
