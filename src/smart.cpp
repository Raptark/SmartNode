// سجل التشغيل وساعات التشغيل ووضع السفر. كله على الجهاز نفسه، فبيشتغل والموبايل مقفول
//   {base}/hist   (retained)  {"e":[[1766700000,"light1",1], ...]}    آخر 40 تشغيل وإطفاء
//   {base}/stats  (retained)  {"light1":12345, ...}                   إجمالي ثواني التشغيل لكل مكون
//   {base}/away/set           {"on":true,"c":["light1"],"from":1080,"to":1410}   {base}/away (retained)
#include "net.h"
#include "config.h"
#include "components.h"
#include <time.h>

struct HistItem { uint32_t t; uint8_t idx; bool on; };
static std::vector<HistItem> hist;
static std::vector<int8_t> lastOn;        // -1 = لسه مش معروف
static std::vector<uint32_t> onSec;
static uint32_t histAt = 0, statsAt = 0, saveAt = 0, secAt = 0;
static bool histDirty = false;
static const char* STATS_FILE = "/stats.json";

static bool tracked(Component* c) {
  return c->controllable() && c->type != "buzzer" && c->type != "ir_tx";
}
static bool isOn(Component* c) {
  JsonDocument d; c->state(d.to<JsonObject>());
  return String(d["state"] | "") == "ON";
}

void smartBegin() {
  lastOn.assign(components.size(), -1);
  onSec.assign(components.size(), 0);
  File f = LittleFS.open(STATS_FILE, "r");
  if (f) {
    JsonDocument d;
    if (!deserializeJson(d, f)) for (size_t i = 0; i < components.size(); i++) onSec[i] = d[components[i]->id] | 0;
    f.close();
  }
  saveAt = statsAt = secAt = millis();
}

static void statsDoc(JsonDocument& d) {
  JsonObject o = d.to<JsonObject>();
  for (size_t i = 0; i < components.size(); i++) if (tracked(components[i])) o[components[i]->id] = onSec[i];
}

static void publishStats() {
  JsonDocument d; statsDoc(d);
  String s; serializeJson(d, s);
  mqtt.publish((baseTopic() + "/stats").c_str(), s.c_str(), true);
}
static void publishHist() {
  JsonDocument d; JsonArray a = d["e"].to<JsonArray>();
  for (auto& h : hist) { JsonArray r = a.add<JsonArray>(); r.add(h.t); r.add(components[h.idx]->id); r.add(h.on ? 1 : 0); }
  String s; serializeJson(d, s);
  mqtt.publish((baseTopic() + "/hist").c_str(), s.c_str(), true);
}
static void publishAway() {
  JsonDocument d;
  if (cfg["away"].is<JsonObject>()) d = cfg["away"]; else d["on"] = false;
  String s; serializeJson(d, s);
  mqtt.publish((baseTopic() + "/away").c_str(), s.c_str(), true);
}

// بعد كل اتصال بالسيرفر
void smartOnline() { publishStats(); publishAway(); if (hist.size()) publishHist(); }

// ساعات الصيانة بتترجع من الأبلكيشن (بيحفظ الرقم اللي بدأ منه)، فمفيش مسح هنا
void smartAwaySet(const String& json) {
  JsonDocument d;
  if (deserializeJson(d, json) || !d.is<JsonObject>()) return;
  cfg["away"] = d;
  saveConfig();
  if (!(d["on"] | false)) for (JsonVariantConst v : d["c"].as<JsonArrayConst>()) { Component* c = findComponent(v | ""); if (c) { c->command("OFF"); c->dirty = true; } }
  publishAway();
}

// وضع السفر: في الوقت المحدد كل لمبة بتنوّر وتطفي لوحدها على مدد عشوائية
struct AwayItem { String id; uint32_t next; bool on; };
static std::vector<AwayItem> away;
static void awayLoop() {
  if (!(cfg["away"]["on"] | false)) { away.clear(); return; }
  time_t now = time(nullptr);
  if (now < 1700000000) return;
  struct tm t; localtime_r(&now, &t);
  int m = t.tm_hour * 60 + t.tm_min, from = cfg["away"]["from"] | 1080, to = cfg["away"]["to"] | 1410;
  bool in = from <= to ? (m >= from && m < to) : (m >= from || m < to);
  if (away.empty())
    for (JsonVariantConst v : cfg["away"]["c"].as<JsonArrayConst>()) away.push_back({String(v | ""), (uint32_t)(millis() + random(5, 600) * 1000UL), false});
  for (auto& a : away) {
    if (!in) { if (a.on) { Component* c = findComponent(a.id); if (c) { c->command("OFF"); c->dirty = true; } a.on = false; a.next = millis() + random(5, 900) * 1000UL; } continue; }
    if ((int32_t)(millis() - a.next) < 0) continue;
    a.on = !a.on;
    Component* c = findComponent(a.id);
    if (c) { c->command(a.on ? "ON" : "OFF"); c->dirty = true; }
    a.next = millis() + (a.on ? random(900, 3600) : random(300, 1800)) * 1000UL;
  }
}

void smartLoop() {
  uint32_t ms = millis();
  if (ms - secAt < 1000) return;
  uint32_t secs = (ms - secAt) / 1000; secAt += secs * 1000;
  uint32_t now = (uint32_t)time(nullptr);
  for (size_t i = 0; i < components.size(); i++) {
    if (!tracked(components[i])) continue;
    bool on = isOn(components[i]);
    if (on) onSec[i] += secs;
    if (lastOn[i] != (int8_t)on) {
      bool first = lastOn[i] < 0;
      lastOn[i] = on;
      if (now > 1700000000 && !(first && !on)) {
        if (hist.size() >= 40) hist.erase(hist.begin());
        hist.push_back({now, (uint8_t)i, on});
        histDirty = true; histAt = ms;
      } else if (now <= 1700000000) lastOn[i] = -1;   // الساعة لسه متظبطتش: نسجله أول ما تتظبط
    }
  }
  if (histDirty && ms - histAt > 2000 && mqtt.connected()) { histDirty = false; publishHist(); }
  if (ms - statsAt > 600000UL && mqtt.connected()) { statsAt = ms; publishStats(); }
  if (ms - saveAt > 1800000UL) {            // كل نص ساعة على الفلاش
    saveAt = ms;
    JsonDocument d; statsDoc(d);
    File f = LittleFS.open(STATS_FILE, "w");
    if (f) { serializeJson(d, f); f.close(); }
  }
  awayLoop();
}
