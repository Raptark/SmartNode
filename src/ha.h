#pragma once
#include "platform.h"
// Home Assistant: الجهاز بيعلن عن نفسه (MQTT Discovery) فبيظهر في أي Home Assistant متوصل بنفس السيرفر
// الإعدادات: "ha": {"on": true, "prefix": "homeassistant"}
void haPublish();
