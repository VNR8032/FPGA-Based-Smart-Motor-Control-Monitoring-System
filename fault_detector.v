// =============================================================================
// fault_detector.v
// Combines the three protection inputs (overcurrent, overtemperature,
// excess vibration) into a single latched fault signal for the FSM.
//
// Each *_trip input is expected to already be a clean digital "threshold
// exceeded" flag - either from an on-board comparator, or forwarded by the
// external MCU (STM32/ESP32) after it reads the analog sensor and compares
// it to a configured limit (see firmware/src/sensors.c).
//
// A simple debounce counter is used on each input so a single glitch/noise
// sample can't trip the motor - the condition must hold for DEBOUNCE_CYCLES
// consecutive clocks before it is reported as a real fault.
// =============================================================================

module fault_detector #(
    parameter DEBOUNCE_CYCLES = 16
)(
    input  wire clk,
    input  wire rst_n,

    input  wire overcurrent_trip,   // from current sensor threshold (e.g. ACS712 + MCU)
    input  wire overtemp_trip,      // from temperature sensor threshold (e.g. LM75 + MCU)
    input  wire vibration_trip,     // from vibration/accelerometer threshold (e.g. ADXL345 + MCU)

    output wire fault_detected,
    output wire [2:0] fault_reason  // bit0=overcurrent, bit1=overtemp, bit2=vibration
);

    localparam CNT_W = $clog2(DEBOUNCE_CYCLES + 1);

    reg [CNT_W-1:0] cnt_current, cnt_temp, cnt_vibe;
    reg             flag_current, flag_temp, flag_vibe;

    // Generic debounce-and-latch pattern, repeated per input.
    always @(posedge clk) begin
        if (!rst_n) begin
            cnt_current <= 0; flag_current <= 1'b0;
            cnt_temp    <= 0; flag_temp    <= 1'b0;
            cnt_vibe    <= 0; flag_vibe    <= 1'b0;
        end else begin
            // Overcurrent
            if (overcurrent_trip) begin
                if (cnt_current < DEBOUNCE_CYCLES) cnt_current <= cnt_current + 1'b1;
                else flag_current <= 1'b1;
            end else begin
                cnt_current <= 0;
            end

            // Overtemperature
            if (overtemp_trip) begin
                if (cnt_temp < DEBOUNCE_CYCLES) cnt_temp <= cnt_temp + 1'b1;
                else flag_temp <= 1'b1;
            end else begin
                cnt_temp <= 0;
            end

            // Vibration
            if (vibration_trip) begin
                if (cnt_vibe < DEBOUNCE_CYCLES) cnt_vibe <= cnt_vibe + 1'b1;
                else flag_vibe <= 1'b1;
            end else begin
                cnt_vibe <= 0;
            end
        end
    end

    assign fault_reason   = {flag_vibe, flag_temp, flag_current};
    assign fault_detected = flag_current | flag_temp | flag_vibe;

endmodule
