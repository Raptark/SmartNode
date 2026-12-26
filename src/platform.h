#pragma once
// طبقة توحيد بين ESP32 و ESP8266
#include <Arduino.h>

#if defined(ESP32)
  #include <WiFi.h>
  #include <WebServer.h>
  #include <ESPmDNS.h>
  #include <Update.h>
  typedef WebServer WebServerT;
  #define CHIP_NAME "esp32"
  #define ADC_MAX 4095.0f
  #define SET_HOSTNAME(h) WiFi.setHostname(h)
  #define DEF_SDA 21
  #define DEF_SCL 22
  #define DEF_RFID_SS 5
  #define DEF_RFID_RST 22
#elif defined(ESP8266)
  #include <ESP8266WiFi.h>
  #include <ESP8266WebServer.h>
  #include <ESP8266mDNS.h>
  #include <Updater.h>
  typedef ESP8266WebServer WebServerT;
  #define CHIP_NAME "esp8266"
  #define ADC_MAX 1023.0f
  #define SET_HOSTNAME(h) WiFi.hostname(h)
  #define DEF_SDA 4
  #define DEF_SCL 5
  #define DEF_RFID_SS 15
  #define DEF_RFID_RST 16
#else
  #error "SmartNode supports ESP32 and ESP8266 only"
#endif

#include <LittleFS.h>
#include <DNSServer.h>
#include <ArduinoOTA.h>
#include <ArduinoJson.h>

#define FW_VERSION "0.5.0"

extern uint32_t restartAt;   // لو != 0 الجهاز يعيد التشغيل بعد الوقت ده
