/* =============================================================================
 * config.h
 * Shared protocol definitions and safety thresholds for the motor monitoring
 * firmware. These CMD_* byte values MUST match rtl/uart_cmd_decoder.v.
 * ===========================================================================*/

#ifndef CONFIG_H
#define CONFIG_H

#include <stdint.h>

/* --- UART command protocol (host -> FPGA), 2 bytes: [CMD][VALUE] --------- */
#define CMD_SET_DUTY     0x01u   /* VALUE = new PWM duty cycle, 0-255        */
#define CMD_START        0x02u   /* VALUE ignored                            */
#define CMD_STOP         0x03u   /* VALUE ignored                            */
#define CMD_CLEAR_FAULT  0x04u   /* VALUE ignored                            */

/* --- Status frame (FPGA -> host), 3 bytes --------------------------------- */
#define STATUS_HEADER_BYTE 0xAAu

/* --- Safety thresholds (tune these for your motor / sensors) -------------- */
#define TEMP_LIMIT_CELSIUS      70.0f   /* trip above this temperature        */
#define CURRENT_LIMIT_AMPS      5.0f    /* trip above this current draw       */
#define VIBRATION_LIMIT_G       2.5f    /* trip above this acceleration (g)   */

/* --- Sensor bus addresses --------------------------------------------------*/
#define LM75_I2C_ADDR       0x48u   /* temperature sensor (I2C)              */
#define ADXL345_SPI_CS_PIN  10u     /* vibration sensor chip-select (SPI)    */

/* --- Sampling ----------------------------------------------------------- */
#define SENSOR_POLL_PERIOD_MS  100u

#endif /* CONFIG_H */
