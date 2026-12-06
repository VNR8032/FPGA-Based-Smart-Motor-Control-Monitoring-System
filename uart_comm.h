/* =============================================================================
 * uart_comm.h
 * Sends commands to the FPGA (rtl/uart_cmd_decoder.v) and parses the status
 * frames the FPGA sends back (rtl/status_reporter.v).
 * ===========================================================================*/

#ifndef UART_COMM_H
#define UART_COMM_H

#include <stdint.h>
#include <stdbool.h>

typedef enum {
    MOTOR_STATE_IDLE     = 0,
    MOTOR_STATE_RUNNING  = 1,
    MOTOR_STATE_STOPPING = 2,
    MOTOR_STATE_FAULT    = 3
} motor_state_t;

typedef struct {
    motor_state_t state;
    bool          motor_enable;
    bool          overcurrent_fault;
    bool          overtemp_fault;
    bool          vibration_fault;
    uint8_t       duty_cycle;
} fpga_status_t;

void uart_comm_init(void);

/* Command helpers - each sends a 2-byte [CMD][VALUE] frame to the FPGA. */
void uart_comm_set_duty(uint8_t duty_cycle);
void uart_comm_start_motor(void);
void uart_comm_stop_motor(void);
void uart_comm_clear_fault(void);

/* Non-blocking: call every loop iteration. Returns true and fills *status
 * exactly once per complete 3-byte status frame received from the FPGA. */
bool uart_comm_poll_status(fpga_status_t *status);

#endif /* UART_COMM_H */
