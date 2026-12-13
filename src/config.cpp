#include "config.h"

JsonDocument cfg;
static const char* CFG_FILE = "/config.json";

String deviceId() {
  static String id;
  if (id.length() == 0) {
    char b[7];
#if defined(ESP32)
    uint64_t m = ESP.getEfuseMac();
    snprintf(b, sizeof(b), "%02x%02x%02x", (uint8_t)(m >> 24), (uint8_t)(m >> 32), (uint8_t)(m >> 40));
#else
    snprintf(b, sizeof(b), "%06x", (unsigned)(ESP.getChipId() & 0xFFFFFF));
#endif
    id = b;
  }
  return id;
}

static void ensureDefaults() {
  if (cfg["name"].isNull())          cfg["name"] = String("smartnode-") + deviceId();
  if (cfg["wifi"]["ssid"].isNull())  cfg["wifi"]["ssid"] = "";
  if (cfg["wifi"]["pass"].isNull())  cfg["wifi"]["pass"] = "";
  if (cfg["mqtt"]["host"].isNull())  cfg["mqtt"]["host"] = "";
  if (cfg["mqtt"]["port"].isNull())  cfg["mqtt"]["port"] = 1883;
  if (cfg["mqtt"]["user"].isNull())  cfg["mqtt"]["user"] = "";
  if (cfg["mqtt"]["pass"].isNull())  cfg["mqtt"]["pass"] = "";
  if (cfg["mqtt"]["tls"].isNull())   cfg["mqtt"]["tls"] = false;
  if (cfg["mqtt"]["prefix"].isNull()) cfg["mqtt"]["prefix"] = "smarthome";
  if (cfg["admin"]["pass"].isNull()) cfg["admin"]["pass"] = "";
  // IP ثابت (اختياري)
  if (cfg["wifi"]["ip"].isNull())      cfg["wifi"]["ip"] = "";
  if (cfg["wifi"]["gateway"].isNull()) cfg["wifi"]["gateway"] = "";
  if (cfg["wifi"]["subnet"].isNull())  cfg["wifi"]["subnet"] = "255.255.255.0";
  if (cfg["wifi"]["dns"].isNull())     cfg["wifi"]["dns"] = "8.8.8.8";
  // باسورد نقطة الواي فاي بتاعة الجهاز (8 حروف أو أكتر، أو فاضي = مفتوحة)
  if (cfg["ap"]["pass"].isNull())      cfg["ap"]["pass"] = "";
  // زرار ضبط المصنع: ضغطة 5 ثواني. GPIO0 = زرار FLASH/BOOT اللي على البوردة نفسها (D3 في NodeMCU)
  if (cfg["system"]["reset_pin"].isNull()) cfg["system"]["reset_pin"] = 0;
  if (!cfg["components"].is<JsonArray>()) cfg["components"].to<JsonArray>();
  if (!cfg["rules"].is<JsonArray>())      cfg["rules"].to<JsonArray>();
  if (!cfg["schedules"].is<JsonArray>())  cfg["schedules"].to<JsonArray>();
  if (cfg["system"]["tz"].isNull())       cfg["system"]["tz"] = "EET-2EEST,M4.5.5/0,M10.5.4/24";
  if (cfg["telegram"]["token"].isNull())  cfg["telegram"]["token"] = "";
  if (cfg["telegram"]["chats"].isNull())  cfg["telegram"]["chats"] = "";
  if (cfg["telegram"]["alerts"].isNull()) cfg["telegram"]["alerts"] = "alarms";
}

bool loadConfig() {
#if defined(ESP32)
  bool ok = LittleFS.begin(true);   // يعمل format لو أول مرة
#else
  bool ok = LittleFS.begin();
#endif
  if (!ok) Serial.println("[CFG] LittleFS mount failed");

  cfg.clear();
  bool loaded = false;
  if (ok && LittleFS.exists(CFG_FILE)) {
    File f = LittleFS.open(CFG_FILE, "r");
    if (f) {
      DeserializationError e = deserializeJson(cfg, f);
      f.close();
      if (e) { Serial.printf("[CFG] bad json: %s\n", e.c_str()); cfg.clear(); }
      else loaded = true;
    }
  }
  ensureDefaults();
  Serial.printf("[CFG] %s, %u components, %u rules\n", loaded ? "loaded" : "defaults",
                (unsigned)cfg["components"].size(), (unsigned)cfg["rules"].size());
  return loaded;
}

bool saveConfig() {
  File f = LittleFS.open(CFG_FILE, "w");
  if (!f) return false;
  serializeJson(cfg, f);
  f.close();
  return true;
}

// بيدمج المفاتيح اللي جاية (مثلاً components و rules بس) مع الإعدادات الحالية
bool saveConfigFromJson(const String& json, String& err) {
  JsonDocument tmp;
  DeserializationError e = deserializeJson(tmp, json);
  if (e) { err = e.c_str(); return false; }
  if (!tmp.is<JsonObject>()) { err = "config must be a JSON object"; return false; }
  for (JsonPairConst kv : tmp.as<JsonObjectConst>()) {
    String k = kv.key().c_str();
    cfg[k] = kv.value();
  }
  ensureDefaults();
  if (!saveConfig()) { err = "filesystem write failed"; return false; }
  return true;
}

void factoryReset() {
  LittleFS.remove(CFG_FILE);
}
