/* =============================================================================
 * sensors.h
 * Reads the three protection sensors and compares them against the
 * thresholds in config.h. Each read_* function hides the actual bus
 * transaction (I2C / ADC / SPI) so main.c only deals in physical units.
 * ===========================================================================*/

#ifndef SENSORS_H
#define SENSORS_H

#include <stdint.h>
#include <stdbool.h>

typedef struct {
    float temperature_c;
    float current_amps;
    float vibration_g;

    bool  overtemp_trip;
    bool  overcurrent_trip;
    bool  vibration_trip;
} sensor_reading_t;

/* Initializes the I2C, ADC and SPI peripherals used by the sensors.
 * Call once at startup before any read_* function. */
void sensors_init(void);

/* Reads all three sensors and evaluates them against the configured
 * thresholds, filling in both the raw values and the *_trip flags. */
void sensors_read_all(sensor_reading_t *out);

/* Individual reads, exposed separately for unit testing / logging. */
float sensors_read_temperature_c(void);
float sensors_read_current_amps(void);
float sensors_read_vibration_g(void);

/* Drives the three FPGA-facing GPIO trip lines to match the given reading.
 * (overcurrent_trip / overtemp_trip / vibration_trip pins in top_motor_control.v) */
void sensors_drive_trip_pins(const sensor_reading_t *reading);

#endif /* SENSORS_H */
