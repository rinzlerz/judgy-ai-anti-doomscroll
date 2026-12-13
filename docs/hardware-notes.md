# Hardware notes (from the handover)

- Power: USB-C 5 V → TP4056 → 1S LiPo → TPS63020 → 3.3 V (ESP32-S3, OLED, buzzer).
  Vibration motor (and RGB LED, if kept) on VBAT.
- OLED: 1.3" SH1106 128×64 over I2C, module on a header.
- Motor: coin ERM ~3 V, <100 mA, N-MOSFET (AO3400) + flyback diode + gate resistor + pull-down, PWM.
- Buzzer: passive, same MOSFET driver, LEDC PWM.

## Draft pins (ESP32-S3-WROOM-1)

| Function | GPIO |
| --- | --- |
| OLED SDA / SCL | 8 / 9 |
| Touch pad | 4 |
| Battery voltage (ADC1, 100k/100k divider) | 1 |
| TP4056 CHRG / STDBY | 5 / 6 |
| RGB LED data (if kept) | 38 |
| Buzzer | 39 |
| Vibration motor | 40 |
| USB D− / D+ | 19 / 20 |
| Spare | 7, 41, 42 |

## BLE protocol (planned)

| Characteristic | Direction | Payload |
| --- | --- | --- |
| mood | phone → buddy (write) | 4 bytes: meter 0–100, mood index, app ID, flags |
| event | buddy → phone (notify) | head pat, button press |
| heartbeat | phone → buddy | every ~10 s; buddy shows a sleepy face if it stops |

Send mood only when it changes. App IDs match `lib/core/doom_apps.dart`; mood
index matches `Mood.index`. The face's `FaceParams` can drive the OLED eyes.

## Open questions

Servo or not (no 5 V rail), keep the RGB LED, TP4056 load sharing, battery
protection, 1000 vs 2000 mAh, fixed pins in the existing layout, battery extras.
