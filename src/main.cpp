// SmartNode - firmware شامل للبيت الذكي على ESP32 / ESP8266
// بيتحرق مرة واحدة، وبعد كده كل حاجة (المكونات، البنات، الأوامر) بتتظبط من صفحة الجهاز أو من MQTT.
#include "platform.h"
#include "config.h"
#include "components.h"
#include "net.h"
#include "web.h"
#include "telegram.h"
#include "io.h"
#include <time.h>

uint32_t restartAt = 0;
static int evDepth = 0;

// أوامر متأخرة (rule فيها "delay" بالثواني)
struct Pending { uint32_t at; String target, cmd; };
static std::vector<Pending> pending;

static void runCommand(const String& target, String cmd) {
  Component* t = findComponent(target);
  if (!t) return;
  cmd.toUpperCase();
  t->command(cmd);
  t->dirty = true;
}
static int resetPin = -1;
static uint32_t resetDownAt = 0;

// زرار ضبط المصنع: لو اتضغط 5 ثواني الإعدادات تتمسح والجهاز يرجع زي الجديد
// ---------------------------------------------------------------- المواعيد (محتاجة نت عشان الساعة)
// schedules: [{ "time":"18:30", "days":"0123456" (0 = الحد), "do":"light1", "cmd":"ON" }]
static int lastMinuteKey = -1;
static void timeBegin() {
  String tz = cfg["system"]["tz"] | "EET-2EEST,M4.5.5/0,M10.5.4/24";   // توقيت مصر
  static String tzKeep; tzKeep = tz;
#if defined(ESP32)
  configTzTime(tzKeep.c_str(), "pool.ntp.org", "time.google.com");
#else
  configTime(tzKeep.c_str(), "pool.ntp.org", "time.google.com");
#endif
}
static void schedulesLoop() {
  static uint32_t lastCheck = 0;
  if (millis() - lastCheck < 1000) return;
  lastCheck = millis();
  time_t now = time(nullptr);
  if (now < 1700000000) return;   // الساعة لسه متظبطتش
  struct tm tmv; localtime_r(&now, &tmv);
  int key = tmv.tm_yday * 1440 + tmv.tm_hour * 60 + tmv.tm_min;
  if (key == lastMinuteKey) return;
  lastMinuteKey = key;
  char hm[6]; snprintf(hm, sizeof(hm), "%02d:%02d", tmv.tm_hour, tmv.tm_min);
  for (JsonVariantConst v : cfg["schedules"].as<JsonArrayConst>()) {
    if (v["enabled"].is<bool>() && !v["enabled"].as<bool>()) continue;
    if (String(v["time"] | "") != hm) continue;
    String days = v["days"] | "0123456";
    if (days.indexOf(char('0' + tmv.tm_wday)) < 0) continue;
    Serial.printf("[SCHED] %s -> %s %s\n", hm, (const char*)(v["do"] | ""), (const char*)(v["cmd"] | ""));
    runCommand(v["do"] | "", v["cmd"] | "TOGGLE");
  }
}

// ---------------------------------------------------------------- الإعداد بالكابل (من المصمم في Chrome)
// SNINFO           ← يرد  SNINFO:{"id":..,"chip":..,"fw":..}
// SNCFG:{json}     ← يحفظ الإعدادات ويرد SNCFG:OK ويعيد التشغيل
static String serialBuf;
static void serialLoop() {
  while (Serial.available()) {
    char ch = Serial.read();
    if (ch == '\n') {
      serialBuf.trim();
      if (serialBuf == "SNINFO") {
        Serial.printf("SNINFO:{\"id\":\"%s\",\"chip\":\"%s\",\"fw\":\"%s\"}\n", deviceId().c_str(), CHIP_NAME, FW_VERSION);
      } else if (serialBuf.startsWith("SNCFG:")) {
        String err;
        if (saveConfigFromJson(serialBuf.substring(6), err)) { Serial.println("SNCFG:OK"); restartAt = millis() + 800; }
        else { Serial.print("SNCFG:ERR "); Serial.println(err); }
      }
      serialBuf = "";
    } else if (ch != '\r' && serialBuf.length() < 12000) {
      serialBuf += ch;
    }
  }
}

static void resetButtonLoop() {
  if (resetPin < 0) return;
  bool down = digitalRead(resetPin) == LOW;
  if (!down) { resetDownAt = 0; return; }
  if (!resetDownAt) { resetDownAt = millis(); Serial.println("[RESET] button pressed... hold 5s"); return; }
  if (millis() - resetDownAt > 5000UL) {
    Serial.println("[RESET] factory reset!");
    factoryReset();
    delay(200);
    ESP.restart();
  }
}

// أي حدث من أي مكون بيعدّي هنا: يتبعت للموبايل، وبعدين ننفذ الأوامر التلقائية
// rule: {"when":"btn1","event":"PRESS","do":"relay1","cmd":"TOGGLE"}   (event "*" = أي حدث)
void emitEvent(Component* c, const String& ev) {
  Serial.printf("[EV] %s -> %s\n", c->id.c_str(), ev.c_str());
  mqttPublishEvent(c, ev);
  tgEvent(c, ev);
  ntfyEvent(c, ev);
  if (evDepth > 3) return;           // حماية من اللف في دواير
  evDepth++;
  for (JsonVariantConst rv : cfg["rules"].as<JsonArrayConst>()) {
    JsonObjectConst r = rv.as<JsonObjectConst>();
    if (r["enabled"].is<bool>() && !r["enabled"].as<bool>()) continue;
    String when = r["when"] | "", e = r["event"] | "*";
    if (when != c->id) continue;
    if (e != "*" && e != ev) continue;
    String target = r["do"] | "", cmd = r["cmd"] | "TOGGLE";
    uint32_t delaySec = r["delay"] | 0;
    // أي أمر جديد لنفس المكون بيلغي الأوامر المتأخرة القديمة بتاعته
    for (size_t i = 0; i < pending.size();) { if (pending[i].target == target) pending.erase(pending.begin() + i); else i++; }
    if (delaySec) pending.push_back({millis() + delaySec * 1000UL, target, cmd});
    else runCommand(target, cmd);
  }
  evDepth--;
}

void setup() {
#if defined(ESP32)
  Serial.setRxBufferSize(4096);
#endif
  Serial.begin(115200);
#if defined(ESP8266)
  Serial.setRxBufferSize(4096);
#endif
  delay(200);
  Serial.printf("\n[BOOT] SmartNode %s on %s, id %s\n", FW_VERSION, CHIP_NAME, deviceId().c_str());

  loadConfig();

  ioSetup(cfg["system"].as<JsonObjectConst>());   // شرائح PCF8574 (بوردات KinCony) قبل المكونات
  size_t i = 0;
  for (JsonVariantConst v : cfg["components"].as<JsonArrayConst>()) {
    JsonObjectConst o = v.as<JsonObjectConst>();
    Component* c = createComponent(o, i++);
    if (c) components.push_back(c);
    else Serial.printf("[CMP] unknown type '%s' - skipped\n", (const char*)(o["type"] | "?"));
  }
  for (auto c : components) { c->begin(); Serial.printf("[CMP] %s (%s) ready\n", c->id.c_str(), c->type.c_str()); }

  resetPin = cfg["system"]["reset_pin"] | -1;
  if (resetPin >= 0) {
    // لو في مكون مستخدم نفس الرجل، نسيبها له
    for (JsonVariantConst v : cfg["components"].as<JsonArrayConst>())
      for (const char* k : {"pin", "ss", "rst", "trig", "echo", "sda", "scl"})
        if ((v[k] | -100) == resetPin) resetPin = -1;
    if (resetPin >= 0) pinMode(resetPin, INPUT_PULLUP);
  }

  smartBegin();
  netBegin();
  webBegin();
  timeBegin();
  tgBegin();
}

void loop() {
  netLoop();
  webLoop();
  for (auto c : components) c->loop();
  publishDirty();
  resetButtonLoop();
  serialLoop();
  schedulesLoop();
  smartLoop();
  tgLoop();
  for (size_t i = 0; i < pending.size();) {
    if ((int32_t)(millis() - pending[i].at) >= 0) { Pending p = pending[i]; pending.erase(pending.begin() + i); runCommand(p.target, p.cmd); }
    else i++;
  }
  if (restartAt && (int32_t)(millis() - restartAt) >= 0) { Serial.println("[BOOT] restarting"); delay(100); ESP.restart(); }
  yield();
}
