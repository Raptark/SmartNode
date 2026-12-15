#pragma once
// طبقة الرجول: الرجول العادية بتروح للبوردة على طول،
// والرجول من 100 لـ 163 افتراضية: مخارج ومداخل على شرائح PCF8574 (زي بوردات KinCony)
// الرجل = 100 + (رقم الشريحة × 8) + رقم الطرف في الشريحة
// الإعدادات:  "system": { "i2c": [[sda, scl], [sda, scl]], "pcf": [{"a": 36, "b": 0}, ...] }
#include <Arduino.h>
#include <ArduinoJson.h>

void ioSetup(JsonObjectConst system);
void ioMode(int pin, uint8_t mode);
void ioWrite(int pin, uint8_t v);
int ioRead(int pin);
