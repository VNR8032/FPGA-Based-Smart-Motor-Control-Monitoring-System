// =============================================================================
// motor_fsm.v
// Top-level motor control state machine.
//
// States:
//   IDLE     - motor stopped, waiting for a start command
//   RUNNING  - motor enabled, PWM active
//   FAULT    - a protection trip occurred (overcurrent / overtemp / vibration);
//              motor is force-disabled and stays latched here until clear_fault
//   STOPPING - brief controlled ramp-down state before returning to IDLE
//
// Safety rule: fault_detected overrides everything, in any state, and drives
// the FSM straight to FAULT on the next clock edge.
// =============================================================================

module motor_fsm (
    input  wire clk,
    input  wire rst_n,          // active-low synchronous reset
    input  wire start_cmd,      // pulse/level: request to start the motor
    input  wire stop_cmd,       // pulse/level: request to stop the motor
    input  wire fault_detected, // combinational OR of all protection trips
    input  wire clear_fault,    // explicit acknowledgement to leave FAULT

    output reg        motor_enable, // gates the PWM generator
    output reg [1:0]  state_out,    // current state, exposed for status/LEDs/UART
    output reg        fault_latched
);

    localparam S_IDLE     = 2'b00;
    localparam S_RUNNING  = 2'b01;
    localparam S_STOPPING = 2'b10;
    localparam S_FAULT    = 2'b11;

    reg [1:0] state, next_state;

    // -------------------------------------------------------------- state reg
    always @(posedge clk) begin
        if (!rst_n)
            state <= S_IDLE;
        else
            state <= next_state;
    end

    // ------------------------------------------------------------ next-state
    always @(*) begin
        if (fault_detected) begin
            next_state = S_FAULT;
        end else begin
            case (state)
                S_IDLE:     next_state = start_cmd ? S_RUNNING : S_IDLE;
                S_RUNNING:  next_state = stop_cmd   ? S_STOPPING : S_RUNNING;
                S_STOPPING: next_state = S_IDLE;               // one-cycle ramp-down
                S_FAULT:    next_state = clear_fault ? S_IDLE : S_FAULT;
                default:    next_state = S_IDLE;
            endcase
        end
    end

    // ---------------------------------------------------------------- outputs
    always @(posedge clk) begin
        if (!rst_n) begin
            motor_enable  <= 1'b0;
            fault_latched <= 1'b0;
        end else begin
            motor_enable  <= (next_state == S_RUNNING);
            fault_latched <= (next_state == S_FAULT);
        end
    end

    always @(*) begin
        state_out = state;
    end

endmodule
