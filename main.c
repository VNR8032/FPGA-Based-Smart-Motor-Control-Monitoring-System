/* =============================================================================
 * main.c
 * Application entry point for the motor monitoring firmware.
 *
 * Responsibilities each loop iteration:
 *   1. Read the three protection sensors (sensors_read_all)
 *   2. Drive the FPGA's overcurrent/overtemp/vibration trip pins directly,
 *      so the FPGA's own debounce+FSM logic is the final safety authority
 *      (see rtl/fault_detector.v and rtl/motor_fsm.v)
 *   3. Forward any pending user command (start/stop/set-duty/clear-fault)
 *      to the FPGA over UART
 *   4. Poll for a status frame back from the FPGA and log it
 *
 * hal_*() functions are implemented per-target (STM32Cube HAL or
 * ESP-IDF/Arduino) - see hal_stm32_example.c for a reference STM32 binding.
 * ===========================================================================*/

#include <stdio.h>
#include "config.h"
#include "sensors.h"
#include "uart_comm.h"

extern void hal_delay_ms(uint32_t ms);
extern uint32_t hal_millis(void);

/* Very small "pending command" queue driven by a UI (buttons / host PC
 * terminal / ESP32 web dashboard) - left as a stub for you to wire up. */
typedef enum { CMD_NONE, CMD_DO_START, CMD_DO_STOP, CMD_DO_CLEAR, CMD_DO_SET_DUTY } pending_cmd_t;

static pending_cmd_t pending_cmd = CMD_NONE;
static uint8_t        pending_duty = 0;

/* Called from your button/UI handler to queue a command for the next
 * loop iteration; kept simple and non-blocking on purpose. */
void app_request_command(pending_cmd_t cmd, uint8_t duty)
{
    pending_cmd  = cmd;
    pending_duty = duty;
}

static void log_status(const fpga_status_t *status)
{
    static const char *state_names[] = {"IDLE", "RUNNING", "STOPPING", "FAULT"};
    printf("[FPGA] state=%s enable=%d duty=%u  faults: overcurrent=%d overtemp=%d vibration=%d\r\n",
           state_names[status->state], status->motor_enable, status->duty_cycle,
           status->overcurrent_fault, status->overtemp_fault, status->vibration_fault);
}

int main(void)
{
    sensor_reading_t reading;
    fpga_status_t    status;
    uint32_t         last_poll_ms = 0;

    sensors_init();
    uart_comm_init();

    for (;;) {
        uint32_t now = hal_millis();

        /* --- 1 & 2: sample sensors and drive trip pins at a fixed rate --- */
        if (now - last_poll_ms >= SENSOR_POLL_PERIOD_MS) {
            last_poll_ms = now;

            sensors_read_all(&reading);
            sensors_drive_trip_pins(&reading);

            if (reading.overcurrent_trip || reading.overtemp_trip || reading.vibration_trip) {
                printf("[SENSOR WARNING] temp=%.1fC current=%.2fA vibe=%.2fg\r\n",
                       reading.temperature_c, reading.current_amps, reading.vibration_g);
            }
        }

        /* --- 3: forward any pending UI command to the FPGA over UART --- */
        switch (pending_cmd) {
            case CMD_DO_START:    uart_comm_start_motor();          break;
            case CMD_DO_STOP:     uart_comm_stop_motor();           break;
            case CMD_DO_CLEAR:    uart_comm_clear_fault();          break;
            case CMD_DO_SET_DUTY: uart_comm_set_duty(pending_duty); break;
            case CMD_NONE:        break;
        }
        pending_cmd = CMD_NONE;

        /* --- 4: poll for a returning status frame and log it --- */
        if (uart_comm_poll_status(&status)) {
            log_status(&status);
        }

        hal_delay_ms(1);
    }
}
