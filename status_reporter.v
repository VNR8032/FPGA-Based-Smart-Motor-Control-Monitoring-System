// =============================================================================
// status_reporter.v
// Periodically transmits a 3-byte status frame over UART so the host
// (STM32/ESP32, PC terminal, or logging dashboard) can monitor the motor
// without polling:
//
//   Byte 0: 0xAA                              (fixed header / frame sync)
//   Byte 1: {2'b00, fault_reason[2:0], motor_enable, state[1:0]}
//   Byte 2: duty_cycle
//
// REPORT_PERIOD is in clock cycles (e.g. CLK_FREQ for a ~1-second interval).
// =============================================================================

module status_reporter #(
    parameter REPORT_PERIOD = 50_000_000   // default: ~1s at a 50MHz clock
)(
    input  wire       clk,
    input  wire       rst_n,

    input  wire [1:0] state,
    input  wire       motor_enable,
    input  wire [2:0] fault_reason,
    input  wire [7:0] duty_cycle,

    output reg  [7:0] tx_data,
    output reg        tx_valid,   // pulse: "send this byte now"
    input  wire       tx_busy     // from uart_tx; wait while high
);

    localparam S_WAIT   = 2'b00;
    localparam S_HEADER = 2'b01;
    localparam S_STATUS = 2'b10;
    localparam S_DUTY   = 2'b11;

    reg [1:0]  send_state;
    reg [31:0] period_count;

    always @(posedge clk) begin
        if (!rst_n) begin
            send_state   <= S_WAIT;
            period_count <= 0;
            tx_data      <= 8'd0;
            tx_valid     <= 1'b0;
        end else begin
            tx_valid <= 1'b0; // default

            case (send_state)
                S_WAIT: begin
                    if (period_count < REPORT_PERIOD - 1) begin
                        period_count <= period_count + 1'b1;
                    end else begin
                        period_count <= 0;
                        send_state   <= S_HEADER;
                    end
                end

                S_HEADER: if (!tx_busy) begin
                    tx_data    <= 8'hAA;
                    tx_valid   <= 1'b1;
                    send_state <= S_STATUS;
                end

                S_STATUS: if (!tx_busy) begin
                    tx_data    <= {2'b00, fault_reason, motor_enable, state};
                    tx_valid   <= 1'b1;
                    send_state <= S_DUTY;
                end

                S_DUTY: if (!tx_busy) begin
                    tx_data    <= duty_cycle;
                    tx_valid   <= 1'b1;
                    send_state <= S_WAIT;
                end

                default: send_state <= S_WAIT;
            endcase
        end
    end

endmodule
