// =============================================================================
// top_motor_control.v
// Top-level FPGA module for the Smart Motor Control & Monitoring System.
//
// Ties together:
//   - uart_rx / uart_cmd_decoder  : receive commands from the host MCU
//   - motor_fsm                   : IDLE / RUNNING / STOPPING / FAULT control
//   - fault_detector               : debounced protection logic
//   - pwm_generator                : motor speed drive signal
//   - status_reporter / uart_tx    : periodic status telemetry back to host
//
// The three *_trip inputs are digital "threshold exceeded" flags. In this
// project they are expected to be driven by the external STM32/ESP32 after
// it reads the analog current / temperature / vibration sensors and applies
// its own configured limits (see firmware/src/sensors.c) - this keeps all
// analog conditioning off the FPGA and keeps this module portable across
// boards that don't have analog input pins wired the same way.
// =============================================================================

module top_motor_control #(
    parameter CLK_FREQ  = 50_000_000,
    parameter BAUD_RATE = 115_200
)(
    input  wire clk,
    input  wire rst_n,

    // Host UART link (to STM32/ESP32)
    input  wire uart_rx_pin,
    output wire uart_tx_pin,

    // Protection inputs (digital trip flags, see header comment above)
    input  wire overcurrent_trip,
    input  wire overtemp_trip,
    input  wire vibration_trip,

    // Motor drive output
    output wire pwm_out,

    // Status LEDs (handy for on-board debug without a UART terminal)
    output wire led_running,
    output wire led_fault
);

    // ------------------------------------------------------------- UART RX
    wire [7:0] rx_data;
    wire       rx_valid;

    uart_rx #(
        .CLK_FREQ (CLK_FREQ),
        .BAUD_RATE(BAUD_RATE)
    ) u_uart_rx (
        .clk       (clk),
        .rst_n     (rst_n),
        .rx        (uart_rx_pin),
        .data_out  (rx_data),
        .data_valid(rx_valid)
    );

    // ------------------------------------------------------- Command decode
    wire [7:0] duty_cycle;
    wire       start_cmd, stop_cmd, clear_fault;

    uart_cmd_decoder u_cmd_decoder (
        .clk        (clk),
        .rst_n      (rst_n),
        .rx_data    (rx_data),
        .rx_valid   (rx_valid),
        .duty_cycle (duty_cycle),
        .start_cmd  (start_cmd),
        .stop_cmd   (stop_cmd),
        .clear_fault(clear_fault)
    );

    // ------------------------------------------------------- Fault handling
    wire       fault_detected;
    wire [2:0] fault_reason;

    fault_detector u_fault_detector (
        .clk             (clk),
        .rst_n           (rst_n),
        .overcurrent_trip(overcurrent_trip),
        .overtemp_trip   (overtemp_trip),
        .vibration_trip  (vibration_trip),
        .fault_detected  (fault_detected),
        .fault_reason    (fault_reason)
    );

    // ------------------------------------------------------------- Main FSM
    wire       motor_enable;
    wire [1:0] state;
    wire       fault_latched;

    motor_fsm u_motor_fsm (
        .clk           (clk),
        .rst_n         (rst_n),
        .start_cmd     (start_cmd),
        .stop_cmd      (stop_cmd),
        .fault_detected(fault_detected),
        .clear_fault   (clear_fault),
        .motor_enable  (motor_enable),
        .state_out     (state),
        .fault_latched (fault_latched)
    );

    // --------------------------------------------------------------- PWM
    pwm_generator #(
        .PWM_RES(8)
    ) u_pwm_generator (
        .clk       (clk),
        .rst_n     (rst_n),
        .enable    (motor_enable),
        .duty_cycle(duty_cycle),
        .pwm_out   (pwm_out)
    );

    // ------------------------------------------------------- Status -> UART
    wire [7:0] status_tx_data;
    wire       status_tx_valid;
    wire       uart_tx_busy;

    status_reporter #(
        .REPORT_PERIOD(CLK_FREQ)   // ~1 status frame per second
    ) u_status_reporter (
        .clk         (clk),
        .rst_n       (rst_n),
        .state       (state),
        .motor_enable(motor_enable),
        .fault_reason(fault_reason),
        .duty_cycle  (duty_cycle),
        .tx_data     (status_tx_data),
        .tx_valid    (status_tx_valid),
        .tx_busy     (uart_tx_busy)
    );

    uart_tx #(
        .CLK_FREQ (CLK_FREQ),
        .BAUD_RATE(BAUD_RATE)
    ) u_uart_tx (
        .clk       (clk),
        .rst_n     (rst_n),
        .data_in   (status_tx_data),
        .data_valid(status_tx_valid),
        .tx        (uart_tx_pin),
        .busy      (uart_tx_busy)
    );

    // ------------------------------------------------------------------ LEDs
    assign led_running = motor_enable;
    assign led_fault   = fault_latched;

endmodule
