// ---------------- MQTT: البوابة جوه أبلكيشن بيتي (SmartNode) ----------------
// بنفس توبيكات SmartNode، فالبوابة بتظهر في الأبلكيشن لوحدها، وزرار "افتح" بيشتغل من أي مكان.
//   {prefix}/{id}/info      وصف الجهاز (retained)        {prefix}/{id}/status  online / offline
//   {prefix}/{id}/door/set  أي رسالة = افتح الباب        {prefix}/{id}/door/state
//   {prefix}/{id}/event     فتح أو رفض (كارت، كود، موبايل...)
#include <PubSubClient.h>
#include <ESP8266HTTPClient.h>
#include <functional>

#define GATE_FW "gate-1.2"
static BearSSL::WiFiClientSecure mqTls;
static WiFiClient mqPlain;
static PubSubClient mq;
static unsigned long mqLastTry = 0;
static String mqBase;
static bool mqDoorOn = false;

String gateId() { return "gate" + String(ESP.getChipId(), HEX); }

static void mqDoorState(bool on) {
  if (!mq.connected()) return;
  mq.publish((mqBase + "/door/state").c_str(), on ? "{\"state\":\"ON\"}" : "{\"state\":\"OFF\"}", true);
}

static void mqInfo() {
  JsonDocument d;
  d["id"] = gateId(); d["name"] = "بوابة الباب"; d["chip"] = "ESP8266"; d["fw"] = GATE_FW; d["kind"] = "gate";
  d["ip"] = WiFi.localIP().toString();
  JsonArray a = d["components"].to<JsonArray>();
  JsonObject o = a.add<JsonObject>(); o["id"] = "door"; o["type"] = "relay"; o["name"] = "الباب"; o["ctrl"] = true; o["pulse"] = true;
  d["guest"] = true;
  JsonObject r = a.add<JsonObject>(); r["id"] = "reader"; r["type"] = "rfid"; r["name"] = "القارئ";
  String s; serializeJson(d, s);
  mq.publish((mqBase + "/info").c_str(), s.c_str(), true);
}

// ---------------- Home Assistant (MQTT Discovery) ----------------
static void haDev(JsonObject e) {
  JsonObject dev = e["dev"].to<JsonObject>();
  dev["ids"].to<JsonArray>().add("smartnode_" + gateId());
  dev["name"] = "بوابة الباب"; dev["mf"] = "SmartNode"; dev["mdl"] = "Gate (DoorKit)"; dev["sw"] = GATE_FW;
  dev["cu"] = "http://" + WiFi.localIP().toString();
  e["avty_t"] = mqBase + "/status";
}
static void haOne(const char* kind, const char* obj, std::function<void(JsonObject)> fill) {
  JsonDocument d; JsonObject e = d.to<JsonObject>();
  e["uniq_id"] = "sn_" + gateId() + "_" + obj; e["obj_id"] = "sn_" + gateId() + "_" + obj;
  haDev(e); fill(e);
  String s; serializeJson(d, s);
  mq.publish((String("homeassistant/") + kind + "/smartnode_" + gateId() + "/" + obj + "/config").c_str(), s.c_str(), true);
}
static void haPublish() {
  if (!cfg.haOn) return;
  haOne("button", "open", [](JsonObject e) { e["name"] = "افتح الباب"; e["cmd_t"] = mqBase + "/door/set"; e["pl_prs"] = "OPEN"; e["ic"] = "mdi:door-open"; });
  haOne("binary_sensor", "door", [](JsonObject e) { e["name"] = "الباب"; e["stat_t"] = mqBase + "/door/state"; e["val_tpl"] = "{{ value_json.state }}"; e["pl_on"] = "ON"; e["pl_off"] = "OFF"; e["dev_cla"] = "door"; });
  haOne("sensor", "last", [](JsonObject e) { e["name"] = "آخر محاولة"; e["stat_t"] = mqBase + "/reader/state"; e["val_tpl"] = "{{ value_json.state }}"; e["json_attr_t"] = mqBase + "/reader/state"; e["ic"] = "mdi:card-account-details"; });
}

// ---------------- ntfy: إشعار للموبايل حتى والأبلكيشن مقفول ----------------
static std::vector<String> ntfyQ;
void ntfyQueue(const String& msg) { if (cfg.ntfyTopic.length() && ntfyQ.size() < 5) ntfyQ.push_back(msg); }
static void ntfyLoop() {
  if (ntfyQ.empty() || WiFi.status() != WL_CONNECTED) return;
  String msg = ntfyQ.front(); ntfyQ.erase(ntfyQ.begin());
  String url = cfg.ntfyServer; if (url.endsWith("/")) url.remove(url.length() - 1);
  url += "/" + cfg.ntfyTopic;
  BearSSL::WiFiClientSecure cli; cli.setInsecure(); cli.setBufferSizes(4096, 1024);
  WiFiClient plain;
  HTTPClient http;
  if (!(url.startsWith("https") ? http.begin(cli, url) : http.begin(plain, url))) return;
  http.setTimeout(6000);
  http.addHeader("Content-Type", "text/plain; charset=utf-8");
  bool alarm = msg.indexOf("⚠️") >= 0;
  http.addHeader("X-Priority", alarm ? "5" : "3");
  http.addHeader("X-Tags", alarm ? "warning,door" : "door");
  int code = http.POST("🚪 بوابة الباب\n" + msg);
  Serial.printf("ntfy %d\n", code);
  http.end();
}

static void onMq(char* topic, byte* payload, unsigned int len) {
  String t(topic), p; for (unsigned i = 0; i < len; i++) p += (char)payload[i];
  p.toUpperCase();
  if (t == mqBase + "/door/set") { if (p != "OFF") pulseRelay(0, "أبلكيشن بيتي"); }
  else if (t == mqBase + "/cmd" && p.startsWith("GUEST")) {   // كود ضيف من أبلكيشن بيتي: GUEST {"code":"4821","name":"..","mins":60,"once":true}
    JsonDocument d; const char* e = "json";
    if (!deserializeJson(d, (const char*)payload + 5, len - 5)) {
      if (d["del"] | false) { String c = d["code"] | ""; e = "الكود مش موجود"; for (size_t i = 0; i < codes.size(); i++) if (codes[i].code == c) { codes.erase(codes.begin() + i); saveData(); e = nullptr; break; } }
      else e = addCode(d["code"] | "", d["name"] | "", d["mins"] | 0, d["once"] | false);
    }
    mq.publish((mqBase + "/config/result").c_str(), e ? e : "ok");
  }
  else if (t == mqBase + "/cmd" && p == "INFO") mqInfo();
  else if (t == mqBase + "/cmd" && p.startsWith("NTFY")) {   // من أبلكيشن بيتي: "NTFY topic" أو "NTFY OFF"
    String raw; for (unsigned i = 4; i < len; i++) raw += (char)payload[i];
    raw.trim();
    cfg.ntfyTopic = raw.equalsIgnoreCase("OFF") ? "" : raw;
    saveData();
    mq.publish((mqBase + "/config/result").c_str(), "ok");
  }
}

void mqttBegin() {
  mqBase = cfg.mqttPrefix + "/" + gateId();
  if (cfg.mqttTls) { mqTls.setInsecure(); mqTls.setBufferSizes(4096, 1024); mq.setClient(mqTls); }
  else mq.setClient(mqPlain);
  mq.setServer(cfg.mqttHost.c_str(), cfg.mqttPort);
  mq.setCallback(onMq);
  mq.setBufferSize(1024);
  mq.setSocketTimeout(5);
}

void mqttLoop() {
  ntfyLoop();
  if (!cfg.mqttOn || !cfg.mqttHost.length() || WiFi.status() != WL_CONNECTED) return;
  if (mqDoorOn != relayActive[0]) { mqDoorOn = relayActive[0]; mqDoorState(mqDoorOn); }
  if (mq.connected()) { mq.loop(); return; }
  if (mqLastTry && millis() - mqLastTry < 30000) return;   // محاولة كل 30 ثانية عشان القارئ مايقفش
  mqLastTry = millis();
  String will = mqBase + "/status";
  bool okc = cfg.mqttUser.length()
    ? mq.connect(gateId().c_str(), cfg.mqttUser.c_str(), cfg.mqttPass.c_str(), will.c_str(), 1, true, "offline")
    : mq.connect(gateId().c_str(), will.c_str(), 1, true, "offline");
  if (!okc) { Serial.printf("MQTT failed rc=%d heap=%u\n", mq.state(), ESP.getFreeHeap()); return; }
  mq.publish(will.c_str(), "online", true);
  mq.subscribe((mqBase + "/door/set").c_str());
  mq.subscribe((mqBase + "/cmd").c_str());
  mqInfo(); mqDoorState(relayActive[0]); haPublish();
  addLog("اتصل بسيرفر MQTT (أبلكيشن بيتي)");
}

void mqttDoor(const char* ev, const String& who) {
  if (!cfg.mqttOn || !mq.connected()) return;
  JsonDocument d;
  d["c"] = "reader"; d["name"] = "القارئ"; d["e"] = ev;
  d["s"]["last"] = who; d["s"]["state"] = ev;
  String s; serializeJson(d, s);
  mq.publish((mqBase + "/event").c_str(), s.c_str());
  String st; serializeJson(d["s"], st);
  mq.publish((mqBase + "/reader/state").c_str(), st.c_str(), true);
}

// ---------------- API زيادة: القارئ البعيد و MQTT ----------------
void extraRoutes() {
  server.on("/api/info", HTTP_GET, [] {   // من غير دخول: عشان الأبلكيشن يعرف إن ده جهاز بوابة
    JsonDocument d; d["kind"] = "gate"; d["fw"] = GATE_FW; d["id"] = gateId(); d["name"] = "بوابة الباب"; sendDoc(d);
  });
  server.on("/api/readers", HTTP_GET, [] {
    if (!auth(true)) return;
    JsonDocument d; d["pairing"] = readerPair && millis() < readerPairUntil;
    JsonArray a = d["list"].to<JsonArray>();
    for (auto& r : readers) {
      JsonObject o = a.add<JsonObject>(); o["id"] = String(r.id, HEX); o["name"] = r.name;
      o["online"] = r.seen && millis() - r.seen < 35000; o["ago"] = r.seen ? (millis() - r.seen) / 1000 : -1;
    }
    sendDoc(d);
  });
  server.on("/api/readers/pair", HTTP_POST, [] {
    if (!auth(true)) return;
    JsonDocument d; if (!body(d)) return;
    readerPairName = d["name"] | ""; readerPair = true; readerPairUntil = millis() + 60000;
    addLog("وضع ربط القارئ البعيد شغال (دقيقة)"); ok();
  });
  server.on("/api/readers/del", HTTP_POST, [] {
    if (!auth(true)) return;
    JsonDocument d; if (!body(d)) return;
    uint32_t id = strtoul((d["id"] | "0"), nullptr, 16);
    for (size_t i = 0; i < readers.size(); i++) if (readers[i].id == id) { addLog("اتشال القارئ: " + readers[i].name); readers.erase(readers.begin() + i); saveData(); ok(); return; }
    err("مش موجود");
  });
  server.on("/api/mqtt", HTTP_GET, [] {
    if (!auth(true)) return;
    JsonDocument d;
    d["on"] = cfg.mqttOn; d["host"] = cfg.mqttHost; d["port"] = cfg.mqttPort; d["tls"] = cfg.mqttTls;
    d["user"] = cfg.mqttUser; d["prefix"] = cfg.mqttPrefix; d["hasPass"] = cfg.mqttPass.length() > 0;
    d["connected"] = mq.connected(); d["id"] = gateId(); d["heap"] = ESP.getFreeHeap();
    d["ha"] = cfg.haOn; d["ntfy"] = cfg.ntfyTopic; d["ntfyServer"] = cfg.ntfyServer;
    sendDoc(d);
  });
  server.on("/api/mqtt", HTTP_POST, [] {
    if (!auth(true)) return;
    JsonDocument d; if (!body(d)) return;
    if (d["on"].is<bool>()) cfg.mqttOn = d["on"];
    if (d["host"].is<const char*>()) { String h = d["host"].as<String>(); h.trim(); h.replace("mqtts://", ""); h.replace("mqtt://", ""); cfg.mqttHost = h; }
    if (d["port"].is<int>()) cfg.mqttPort = d["port"];
    if (d["tls"].is<bool>()) cfg.mqttTls = d["tls"];
    if (d["user"].is<const char*>()) cfg.mqttUser = d["user"].as<String>();
    if (d["pass"].is<const char*>() && String((const char*)d["pass"]).length()) cfg.mqttPass = d["pass"].as<String>();
    if (d["prefix"].is<const char*>() && String((const char*)d["prefix"]).length()) cfg.mqttPrefix = d["prefix"].as<String>();
    if (d["ha"].is<bool>()) cfg.haOn = d["ha"];
    if (d["ntfy"].is<const char*>()) { cfg.ntfyTopic = d["ntfy"].as<String>(); cfg.ntfyTopic.trim(); }
    if (d["ntfyServer"].is<const char*>() && String((const char*)d["ntfyServer"]).length()) cfg.ntfyServer = d["ntfyServer"].as<String>();
    saveData(); mq.disconnect(); mqttBegin(); mqLastTry = 0;
    addLog("اتغيرت إعدادات MQTT"); ok();
  });
}
