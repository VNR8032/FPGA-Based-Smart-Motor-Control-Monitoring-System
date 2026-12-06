// =============================================================================
// uart_cmd_decoder.v
// Decodes a simple 2-byte host protocol (from the STM32/ESP32 or a PC UART
// terminal) into the control signals the FSM and PWM generator need.
//
// Frame format: [CMD_BYTE] [VALUE_BYTE]
//   CMD_SET_DUTY   (0x01) : VALUE = new duty cycle (0-255)
//   CMD_START      (0x02) : VALUE ignored
//   CMD_STOP       (0x03) : VALUE ignored
//   CMD_CLEAR_FAULT(0x04) : VALUE ignored
//
// Any unrecognized CMD byte is ignored (with its VALUE byte consumed too),
// so the decoder can't get permanently out of sync with a garbled stream.
// =============================================================================

module uart_cmd_decoder (
    input  wire       clk,
    input  wire       rst_n,

    input  wire [7:0] rx_data,
    input  wire       rx_valid,

    output reg  [7:0] duty_cycle,
    output reg        start_cmd,     // one-cycle pulse
    output reg        stop_cmd,      // one-cycle pulse
    output reg        clear_fault    // one-cycle pulse
);

    localparam CMD_SET_DUTY    = 8'h01;
    localparam CMD_START       = 8'h02;
    localparam CMD_STOP        = 8'h03;
    localparam CMD_CLEAR_FAULT = 8'h04;

    reg        waiting_for_value;
    reg [7:0]  pending_cmd;

    always @(posedge clk) begin
        if (!rst_n) begin
            duty_cycle        <= 8'd0;
            start_cmd         <= 1'b0;
            stop_cmd          <= 1'b0;
            clear_fault       <= 1'b0;
            waiting_for_value <= 1'b0;
            pending_cmd       <= 8'd0;
        end else begin
            // Default: pulses are one cycle wide, so clear them every cycle
            start_cmd   <= 1'b0;
            stop_cmd    <= 1'b0;
            clear_fault <= 1'b0;

            if (rx_valid) begin
                if (!waiting_for_value) begin
                    // This byte is a command byte
                    pending_cmd <= rx_data;

                    case (rx_data)
                        CMD_START:       start_cmd   <= 1'b1;
                        CMD_STOP:        stop_cmd    <= 1'b1;
                        CMD_CLEAR_FAULT: clear_fault <= 1'b1;
                        default: ; // CMD_SET_DUTY and unknown bytes just wait for VALUE
                    endcase

                    waiting_for_value <= 1'b1;
                end else begin
                    // This byte is the VALUE byte for the previous command
                    if (pending_cmd == CMD_SET_DUTY)
                        duty_cycle <= rx_data;

                    waiting_for_value <= 1'b0;
                end
            end
        end
    end

endmodule
