## constraints_example.xdc
## Example pin constraints for a Xilinx Artix-7 based board (e.g. Digilent
## Basys 3 / Nexys A7). Pin numbers are illustrative - replace them with your
## actual board's pin assignments from its master XDC/UCF file.

## 100 MHz onboard oscillator
set_property PACKAGE_PIN W5 [get_ports clk]
set_property IOSTANDARD LVCMOS33 [get_ports clk]
create_clock -period 10.000 -name sys_clk [get_ports clk]

## Active-low reset button
set_property PACKAGE_PIN U18 [get_ports rst_n]
set_property IOSTANDARD LVCMOS33 [get_ports rst_n]

## UART to the STM32/ESP32 (through a level shifter if the MCU is 3.3V-safe
## logic already, otherwise route via the board's USB-UART bridge for bring-up)
set_property PACKAGE_PIN A18 [get_ports uart_rx_pin]
set_property IOSTANDARD LVCMOS33 [get_ports uart_rx_pin]
set_property PACKAGE_PIN B18 [get_ports uart_tx_pin]
set_property IOSTANDARD LVCMOS33 [get_ports uart_tx_pin]

## Protection trip inputs (driven by the MCU's GPIOs)
set_property PACKAGE_PIN V17 [get_ports overcurrent_trip]
set_property IOSTANDARD LVCMOS33 [get_ports overcurrent_trip]
set_property PACKAGE_PIN V16 [get_ports overtemp_trip]
set_property IOSTANDARD LVCMOS33 [get_ports overtemp_trip]
set_property PACKAGE_PIN W16 [get_ports vibration_trip]
set_property IOSTANDARD LVCMOS33 [get_ports vibration_trip]

## PWM output to the motor driver / H-bridge enable pin
set_property PACKAGE_PIN U16 [get_ports pwm_out]
set_property IOSTANDARD LVCMOS33 [get_ports pwm_out]

## Status LEDs
set_property PACKAGE_PIN U16 [get_ports led_running]
set_property IOSTANDARD LVCMOS33 [get_ports led_running]
set_property PACKAGE_PIN E19 [get_ports led_fault]
set_property IOSTANDARD LVCMOS33 [get_ports led_fault]
