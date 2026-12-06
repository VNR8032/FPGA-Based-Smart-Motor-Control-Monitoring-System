# Motor FSM State Diagram

`rtl/motor_fsm.v` implements the following state machine:

```
                 ┌────────────────────────────────────────────┐
                 │                                              │
                 ▼                                              │
         ┌───────────────┐   start_cmd    ┌───────────────┐    │
   ──────▶│     IDLE      │───────────────▶│    RUNNING    │    │
   reset  └───────────────┘                └───────────────┘    │
                 ▲                                │  │           │
                 │                        stop_cmd│  │fault_detected
                 │                                ▼  │           │
                 │                        ┌───────────────┐      │
                 │         (1 cycle)      │   STOPPING    │      │
                 └────────────────────────└───────────────┘      │
                                                                   │
                 ┌───────────────┐  fault_detected                │
                 │     FAULT     │◀───────────────────────────────┘
                 └───────────────┘
                        │  ▲
          clear_fault   │  │ fault_detected still asserted -> stays in FAULT
       (& fault cleared)│  │ (start_cmd is ignored while here)
                        ▼  │
                 back to IDLE
```

## State encoding

| State    | Encoding | motor_enable | Notes                                   |
|----------|----------|---------------|------------------------------------------|
| IDLE     | `2'b00`  | 0             | Waiting for `start_cmd`                   |
| RUNNING  | `2'b01`  | 1             | PWM active at the current `duty_cycle`    |
| STOPPING | `2'b10`  | 0             | One-cycle ramp-down state before IDLE     |
| FAULT    | `2'b11`  | 0             | Latched; only `clear_fault` can exit it   |

## Safety rule

`fault_detected` is checked **first**, ahead of every state's normal
transition logic — so a protection trip forces `FAULT` from *any* state,
including `RUNNING`, on the very next clock edge. The FSM cannot leave
`FAULT` while `fault_detected` is still asserted, even if `clear_fault` is
pulsed — the underlying condition has to actually go away first (this
mirrors how the MCU's trip GPIOs work: the MCU keeps a trip pin high for
as long as the sensor is over its limit).
