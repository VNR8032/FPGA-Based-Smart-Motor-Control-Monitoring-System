/* =============================================================================
 * sensors.c
 * Implementation targets STM32 (HAL library calls) by default. To port to
 * ESP32/Arduino, swap the HAL_I2C_* / HAL_SPI_* / HAL_ADC_* calls for the
 * equivalent Wire.h / SPI.h / analogRead() calls - the thresholding logic
 * in sensors_read_all() does not need to change.
 *
 * Sensors used in this reference design:
 *   - LM75   : I2C temperature sensor, 9-bit reading, 0.5 C resolution
 *   - ACS712 : analog Hall-effect current sensor, read via the ADC
 *   - ADXL345: SPI 3-axis accelerometer, used here for vibration magnitude
 * ===========================================================================*/

#include "sensors.h"
#include "config.h"
#include <math.h>

/* --- Board-specific handles (defined in main.c, wired up by CubeMX) ------- */
extern void     hal_i2c_read(uint8_t addr, uint8_t reg, uint8_t *buf, uint16_t len);
extern uint16_t hal_adc_read_channel(uint8_t channel);
extern void     hal_spi_read(uint8_t cs_pin, uint8_t reg, uint8_t *buf, uint16_t len);
extern void     hal_gpio_write(uint8_t pin, uint8_t level);

/* GPIO pins wired to the FPGA's overcurrent_trip / overtemp_trip / vibration_trip inputs */
#define GPIO_TRIP_OVERCURRENT  1u
#define GPIO_TRIP_OVERTEMP     2u
#define GPIO_TRIP_VIBRATION    3u

#define ACS712_ADC_CHANNEL     0u
#define ACS712_SENSITIVITY_V_PER_A  0.100f   /* 100 mV/A for the 20A variant */
#define ACS712_ZERO_CURRENT_V       1.65f    /* Vcc/2 offset                 */
#define ADC_VREF                    3.3f
#define ADC_MAX_COUNTS               4095u   /* 12-bit ADC                   */

void sensors_init(void)
{
    /* Board bring-up (I2C/SPI/ADC peripheral init) happens in CubeMX-generated
     * code; nothing additional required here beyond making sure the trip
     * GPIOs start low (no fault) before the FSM comes out of reset. */
    hal_gpio_write(GPIO_TRIP_OVERCURRENT, 0);
    hal_gpio_write(GPIO_TRIP_OVERTEMP, 0);
    hal_gpio_write(GPIO_TRIP_VIBRATION, 0);
}

float sensors_read_temperature_c(void)
{
    uint8_t raw[2] = {0};
    hal_i2c_read(LM75_I2C_ADDR, 0x00 /* LM75 temperature register */, raw, 2);

    /* LM75: 9-bit signed value, left-justified in the top 9 bits of a 16-bit
     * word, 0.5 C per LSB. */
    int16_t combined = (int16_t)((raw[0] << 8) | raw[1]);
    return (combined >> 7) * 0.5f;
}

float sensors_read_current_amps(void)
{
    uint16_t counts = hal_adc_read_channel(ACS712_ADC_CHANNEL);
    float voltage = ((float)counts / (float)ADC_MAX_COUNTS) * ADC_VREF;
    return (voltage - ACS712_ZERO_CURRENT_V) / ACS712_SENSITIVITY_V_PER_A;
}

float sensors_read_vibration_g(void)
{
    uint8_t raw[6] = {0};
    /* ADXL345 DATAX0..DATAZ1 registers (0x32-0x37), full-res +/-2g range */
    hal_spi_read(ADXL345_SPI_CS_PIN, 0x32, raw, 6);

    int16_t x = (int16_t)((raw[1] << 8) | raw[0]);
    int16_t y = (int16_t)((raw[3] << 8) | raw[2]);
    int16_t z = (int16_t)((raw[5] << 8) | raw[4]);

    const float scale = 0.0039f; /* g per LSB in full-resolution mode */
    float gx = x * scale, gy = y * scale, gz = z * scale;

    return sqrtf(gx * gx + gy * gy + gz * gz);
}

void sensors_read_all(sensor_reading_t *out)
{
    out->temperature_c = sensors_read_temperature_c();
    out->current_amps   = sensors_read_current_amps();
    out->vibration_g     = sensors_read_vibration_g();

    out->overtemp_trip    = (out->temperature_c > TEMP_LIMIT_CELSIUS);
    out->overcurrent_trip = (out->current_amps   > CURRENT_LIMIT_AMPS);
    out->vibration_trip   = (out->vibration_g     > VIBRATION_LIMIT_G);
}

void sensors_drive_trip_pins(const sensor_reading_t *reading)
{
    hal_gpio_write(GPIO_TRIP_OVERCURRENT, reading->overcurrent_trip ? 1 : 0);
    hal_gpio_write(GPIO_TRIP_OVERTEMP,    reading->overtemp_trip    ? 1 : 0);
    hal_gpio_write(GPIO_TRIP_VIBRATION,   reading->vibration_trip   ? 1 : 0);
}
