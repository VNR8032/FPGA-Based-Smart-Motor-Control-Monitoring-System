/* =============================================================================
 * uart_comm.c
 * Implementation targets STM32 HAL's UART peripheral by default (swap
 * hal_uart_send_byte / hal_uart_try_receive_byte for Serial.write() /
 * Serial.available()+Serial.read() to port to Arduino/ESP32).
 * ===========================================================================*/

#include "uart_comm.h"
#include "config.h"

extern void hal_uart_send_byte(uint8_t byte);
extern bool hal_uart_try_receive_byte(uint8_t *byte); /* non-blocking */

static void send_frame(uint8_t cmd, uint8_t value)
{
    hal_uart_send_byte(cmd);
    hal_uart_send_byte(value);
}

void uart_comm_init(void)
{
    /* UART peripheral itself is brought up by CubeMX-generated code;
     * nothing additional needed here. */
}

void uart_comm_set_duty(uint8_t duty_cycle) { send_frame(CMD_SET_DUTY, duty_cycle); }
void uart_comm_start_motor(void)            { send_frame(CMD_START, 0x00); }
void uart_comm_stop_motor(void)             { send_frame(CMD_STOP, 0x00); }
void uart_comm_clear_fault(void)            { send_frame(CMD_CLEAR_FAULT, 0x00); }

/* Tiny receive state machine: HEADER -> STATUS_BYTE -> DUTY_BYTE.
 * Re-synchronizes automatically on the next 0xAA if a byte gets corrupted,
 * since we always start over waiting for STATUS_HEADER_BYTE. */
typedef enum { WAIT_HEADER, WAIT_STATUS, WAIT_DUTY } rx_state_t;

static rx_state_t rx_state = WAIT_HEADER;
static uint8_t    status_byte;

bool uart_comm_poll_status(fpga_status_t *status)
{
    uint8_t b;

    if (!hal_uart_try_receive_byte(&b))
        return false;

    switch (rx_state) {
        case WAIT_HEADER:
            if (b == STATUS_HEADER_BYTE)
                rx_state = WAIT_STATUS;
            /* else: not a header byte yet, keep waiting */
            return false;

        case WAIT_STATUS:
            status_byte = b;
            rx_state = WAIT_DUTY;
            return false;

        case WAIT_DUTY:
            rx_state = WAIT_HEADER;

            /* Layout from status_reporter.v:
             *   {2'b00, fault_reason[2:0], motor_enable, state[1:0]} */
            status->state             = (motor_state_t)(status_byte & 0x03u);
            status->motor_enable      = (status_byte >> 2) & 0x01u;
            status->overcurrent_fault = (status_byte >> 3) & 0x01u;
            status->overtemp_fault    = (status_byte >> 4) & 0x01u;
            status->vibration_fault   = (status_byte >> 5) & 0x01u;
            status->duty_cycle        = b;
            return true;

        default:
            rx_state = WAIT_HEADER;
            return false;
    }
}
