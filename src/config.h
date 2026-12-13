#pragma once
#include "platform.h"

// كل إعدادات الجهاز في ملف واحد /config.json على الـ LittleFS
// { name, wifi{ssid,pass}, mqtt{host,port,user,pass,prefix}, admin{pass}, components[], rules[] }
extern JsonDocument cfg;

String deviceId();                 // آخر 6 حروف من الـ MAC
bool loadConfig();
bool saveConfig();
bool saveConfigFromJson(const String& json, String& err);  // دمج + حفظ
void factoryReset();
