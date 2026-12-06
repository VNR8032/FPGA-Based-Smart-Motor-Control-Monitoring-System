# UART Protocol (MCU ↔ FPGA)

Both sides run 8N1 at 115200 baud by default (`BAUD_RATE` parameter in
`top_motor_control.v` and `config.h` must match on both ends).

## Host (MCU) → FPGA: 2-byte command frames

| Byte 0 (CMD) | Byte 1 (VALUE)      | Meaning                        |
|--------------|---------------------|--------------------------------|
| `0x01`       | duty cycle (0-255)  | Set PWM duty cycle             |
| `0x02`       | ignored             | Start the motor                |
| `0x03`       | ignored             | Stop the motor (ramps to IDLE) |
| `0x04`       | ignored             | Clear a latched fault           |

Any other CMD byte is silently ignored (its VALUE byte is still consumed,
so the decoder can't get permanently out of sync with a corrupted stream).

## FPGA → Host (MCU): 3-byte status frames, sent once per second

| Byte 0   | Byte 1                                          | Byte 2      |
|----------|--------------------------------------------------|-------------|
| `0xAA`   | `{2'b00, vibe_fault, temp_fault, oc_fault, motor_enable, state[1:0]}` | duty_cycle |

Byte 1 bit layout (MSB to LSB): `00 V T C E SS`
- `V` = vibration fault latched
- `T` = overtemperature fault latched
- `C` = overcurrent fault latched
- `E` = motor_enable
- `SS` = current state (`00`=IDLE, `01`=RUNNING, `10`=STOPPING, `11`=FAULT)

This exact framing is implemented on the FPGA side in
`rtl/status_reporter.v` and parsed on the MCU side in
`firmware/src/uart_comm.c` (`uart_comm_poll_status`).

## Quick manual test with a USB-UART adapter and a terminal

You can exercise the protocol without any MCU at all - just a USB-UART
adapter wired to the FPGA's `uart_rx_pin` / `uart_tx_pin`, and a serial
terminal (PuTTY, `screen`, or `minicom`) configured for 115200 8N1.
Send hex bytes `01 80` then `02 00` to set 50% duty and start the motor,
then watch the status bytes come back once per second.
