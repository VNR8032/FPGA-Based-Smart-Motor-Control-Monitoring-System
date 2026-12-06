// =============================================================================
// pwm_generator.v
// Generates a PWM signal with a run-time configurable duty cycle. Used to
// drive the motor's speed (via a gate driver / H-bridge enable pin).
//
// duty_cycle is an 8-bit value: 0 = 0% (off), 255 = ~100% (full speed).
// PWM_RES sets the counter width, so PWM_RES = 8 gives 2^8 = 256 counter
// steps per period, matching the 8-bit duty_cycle input.
// =============================================================================

module pwm_generator #(
    parameter PWM_RES = 8                 // resolution of the PWM counter (bits)
)(
    input  wire                   clk,
    input  wire                   rst_n,      // active-low synchronous reset
    input  wire                   enable,     // gate: PWM only toggles when high
    input  wire [PWM_RES-1:0]     duty_cycle, // 0..2^PWM_RES-1
    output reg                    pwm_out
);

    reg [PWM_RES-1:0] counter;

    always @(posedge clk) begin
        if (!rst_n) begin
            counter <= {PWM_RES{1'b0}};
            pwm_out <= 1'b0;
        end else begin
            counter <= counter + 1'b1;

            if (!enable) begin
                pwm_out <= 1'b0;
            end else begin
                pwm_out <= (counter < duty_cycle);
            end
        end
    end

endmodule
