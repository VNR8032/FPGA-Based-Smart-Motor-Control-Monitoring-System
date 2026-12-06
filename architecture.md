# System Architecture

```
                          ┌─────────────────────────────────────────────┐
                          │                   FPGA                       │
                          │                                               │
   overcurrent_trip ─────▶│  ┌────────────────┐                          │
   overtemp_trip    ─────▶│  │ fault_detector  │──fault_detected──┐      │
   vibration_trip   ─────▶│  │  (debounced)    │──fault_reason──┐ │      │
                          │  └────────────────┘                 │ │      │
                          │                                     │ │      │
   uart_rx_pin  ─────────▶│  ┌───────────┐   ┌──────────────────┐│ │     │
   (from MCU)             │  │ uart_rx   │──▶│ uart_cmd_decoder ││ │     │
                          │  └───────────┘   └──────────────────┘│ │     │
                          │        duty_cycle, start/stop/clear  │ │     │
                          │                    │                 ▼ ▼     │
                          │                    │           ┌───────────┐ │
                          │                    │           │ motor_fsm │ │
                          │                    │           └───────────┘ │
                          │                    │             │  │  │     │
                          │                    ▼             │  │  │     │
                          │             ┌───────────────┐    │  │  └───▶ led_fault
                          │             │ pwm_generator │◀───┘  └──────▶ led_running
                          │             └───────────────┘motor_enable   │
                          │                    │                        │
                          │                    ▼                        │
   pwm_out  ◀──────────────────────────────────┘                        │
   (to motor driver)      │                                             │
                          │  ┌─────────────────┐   ┌───────────┐        │
                          │  │ status_reporter │──▶│ uart_tx   │────────┼──▶ uart_tx_pin
                          │  │ (state,fault,   │   └───────────┘        │   (to MCU)
                          │  │  duty snapshot) │                        │
                          │  └─────────────────┘                        │
                          └─────────────────────────────────────────────┘

                          ┌─────────────────────────────────────────────┐
                          │              STM32 / ESP32 (MCU)             │
                          │                                               │
                          │  LM75 (I2C)  ──▶ read_temperature_c() ──┐    │
                          │  ACS712 (ADC)──▶ read_current_amps()  ──┼──▶ sensors_read_all()
                          │  ADXL345(SPI)──▶ read_vibration_g()   ──┘    │        │
                          │                                               │        ▼
                          │                       sensors_drive_trip_pins()  (GPIO out
                          │                                               │   to FPGA)
                          │  uart_comm_* (start/stop/set_duty/clear) ────▶│  UART out
                          │  uart_comm_poll_status() ◀────────────────────│  UART in
                          └─────────────────────────────────────────────┘
```

## Design rationale

- **Analog sensing lives on the MCU, not the FPGA.** Most low-cost FPGA dev
  boards don't expose clean analog input pins, while STM32/ESP32 boards have
  a ready-made ADC, I2C, and SPI stack. The MCU reads the raw sensors,
  applies the configured thresholds, and hands the FPGA simple digital
  "tripped / not tripped" flags. This keeps the FPGA design purely digital
  and portable across boards.
- **The FPGA is the final safety authority.** Even though the MCU decides
  *when* a threshold is crossed, `fault_detector.v` re-debounces every trip
  line and `motor_fsm.v` is what actually disables the PWM output - so a
  slow or crashed MCU can't leave the motor running unprotected, and a
  glitchy trip line can't falsely shut it down.
- **UART is the single link between the two chips**, using a minimal 2-byte
  command protocol one way and a 3-byte status frame the other way (see
  `docs/uart_protocol.md`). This mirrors how a real product would separate
  "high-level supervisory MCU" from "hard-real-time control logic on the FPGA."
