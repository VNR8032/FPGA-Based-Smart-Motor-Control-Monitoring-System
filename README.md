# FPGA-Based Smart Motor Control & Monitoring System

A DC motor control and protection system split across an **FPGA** (real-time
control) and an **ESP32 MCU** (sensor acquisition), connected over
**UART**. Built as a project combining RTL design, digital
protection logic, and embedded C sensor interfacing.

## Features

- 🧠 **FSM-based motor control** — `IDLE → RUNNING → STOPPING → FAULT`, written in Verilog, with a fault state that overrides every other transition
- ⚡ **PWM speed control** — 8-bit resolution duty cycle, runtime-adjustable over UART
- 🌡️ **Multi-sensor protection** — overcurrent (ACS712), overtemperature (LM75), and vibration (ADXL345) monitoring, with a debounced fault detector on the FPGA side
- 🔌 **UART link between MCU and FPGA** — a minimal 2-byte command protocol and a 3-byte status telemetry frame, both hand-written in Verilog (no vendor UART IP)
- 🧪 **Self-checking testbenches** — for the PWM generator, the FSM, the fault debounce logic, the UART TX/RX pair, and a full end-to-end integration test
- 📄 **Documented architecture** — block diagram, FSM diagram, and UART protocol spec in `docs/`

## Repository Structure

```
fpga-motor-control-system/
├── rtl/                        # Synthesizable Verilog
│   ├── top_motor_control.v      # Top-level integration
│   ├── motor_fsm.v               # IDLE/RUNNING/STOPPING/FAULT control
│   ├── pwm_generator.v           # Configurable-duty-cycle PWM
│   ├── fault_detector.v          # Debounced overcurrent/overtemp/vibration logic
│   ├── uart_rx.v / uart_tx.v     # 8N1 UART, written from scratch
│   ├── uart_cmd_decoder.v        # Parses the 2-byte host command protocol
│   └── status_reporter.v         # Sends periodic 3-byte status frames
├── tb/                          # Testbenches (Icarus Verilog compatible)
│   ├── tb_pwm_generator.v
│   ├── tb_motor_fsm.v
│   ├── tb_fault_detector.v
│   ├── tb_uart_loopback.v
│   └── tb_top_motor_control.v
├── firmware/                   # STM32/ESP32 side (portable C)
│   ├── inc/  (config.h, sensors.h, uart_comm.h)
│   └── src/  (main.c, sensors.c, uart_comm.c, hal_stm32_example.c)
├── docs/
│   ├── architecture.md          # Block diagram + design rationale
│   ├── fsm_diagram.md            # FSM state diagram + encoding table
│   └── uart_protocol.md          # Byte-level protocol spec
├── constraints_example.xdc      # Example Xilinx Artix-7 pin constraints
├── LICENSE
└── README.md
```

## Why split the design this way?

Most low-cost FPGA boards don't expose clean analog inputs, while
STM32/ESP32 boards have a ready ADC/I2C/SPI stack. So the **MCU reads the
raw sensors** (temperature, current, vibration) and forwards simple digital
trip flags to the FPGA; the **FPGA is the final safety authority** — it
re-debounces every trip line itself and its FSM is what actually disables
the PWM output. A slow, crashed, or compromised MCU can't leave the motor
running unprotected. See `docs/architecture.md` for the full block diagram.

## Simulating the RTL

The testbenches are written for **Icarus Verilog** (free, open-source):

```bash
# Install (Ubuntu/Debian)
sudo apt-get install iverilog gtkwave

# Run any single testbench, e.g. the FSM:
cd tb
iverilog -g2012 -o sim tb_motor_fsm.v ../rtl/motor_fsm.v
vvp sim

# Full integration test (bit-bangs UART commands into the top module):
iverilog -g2012 -o sim tb_top_motor_control.v \
  ../rtl/top_motor_control.v ../rtl/uart_tx.v ../rtl/uart_rx.v \
  ../rtl/uart_cmd_decoder.v ../rtl/motor_fsm.v ../rtl/fault_detector.v \
  ../rtl/pwm_generator.v ../rtl/status_reporter.v
vvp sim

# Inspect waveforms
gtkwave tb_motor_fsm.vcd
```

Every testbench prints `PASS: ...` on success or `FAIL: ...` with the
mismatched signal if something regresses.

## Synthesizing for real hardware

The RTL is written in plain, vendor-neutral Verilog-2001 (with one
SystemVerilog `$clog2` call in `fault_detector.v`, which both Vivado and
Quartus support). To try it on real hardware:

1. Create a new project in Xilinx Vivado (or Intel Quartus) targeting your
   board.
2. Add every file under `rtl/` as a design source.
3. Add `constraints_example.xdc` and edit the pin numbers to match your
   board's actual UART, LED, and GPIO pins.
4. Set `top_motor_control` as the top module, run synthesis + implementation,
   and generate the bitstream.

## Firmware (ESP32)

`firmware/` is written as portable C with a small hardware-abstraction
layer (`hal_i2c_read`, `hal_spi_read`, `hal_adc_read_channel`,
`hal_gpio_write`, `hal_uart_send_byte`, `hal_uart_try_receive_byte`).
`hal_stm32_example.c` shows how these map onto STM32Cube HAL calls; to
target ESP32/Arduino instead, implement the same function signatures using
`Wire.h`, `SPI.h`, `analogRead()`, and `Serial`.

Sensor thresholds and the UART command bytes live in `firmware/inc/config.h`
— **the `CMD_*` values there must match `rtl/uart_cmd_decoder.v`** if you
change either side.

## Possible Future Enhancements

- Closed-loop speed control (PID on an encoder/tachometer input, not just open-loop PWM)
- Bidirectional motor control (add a direction pin / full H-bridge control)
- ESP32 Wi-Fi dashboard for remote monitoring, using the same UART status frames
- Formal verification (SymbiYosys) on the FSM's safety property: "FAULT can only be exited via clear_fault, and never while fault_detected is asserted"
