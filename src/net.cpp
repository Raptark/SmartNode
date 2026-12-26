// الواي فاي + نقطة الإعداد (AP) + MQTT + OTA
#include "net.h"
#include "config.h"
#include "components.h"
#include "ha.h"
#include "telegram.h"

#if defined(ESP32)
  #include <WiFiClientSecure.h>
  static WiFiClientSecure tlsClient;
#else
  static BearSSL::WiFiClientSecure tlsClient;
#endif
static WiFiClient netClient;
PubSubClient mqtt(netClient);
static DNSServer dns;
bool apMode = false;

static String base, mqttHost, host;
static bool mqttOn = false;
static uint32_t lastMqttTry = 0;

String baseTopic() { return base; }

static String makeHostName() {
  String n = cfg["name"] | "";
  n.toLowerCase();
  String h;
  for (unsigned i = 0; i < n.length(); i++) {
    char ch = n[i];
    if (isalnum((unsigned char)ch) || ch == '-') h += ch;
    else if (ch == ' ' || ch == '_') h += '-';
  }
  if (h.length() < 3) h = "smartnode-" + deviceId();
  return h;
}

static void startAP() {
  WiFi.mode(WIFI_AP_STA);
  String apPass = cfg["ap"]["pass"] | "";
  if (apPass.length() >= 8) WiFi.softAP(host.c_str(), apPass.c_str());
  else WiFi.softAP(host.c_str());
  dns.start(53, "*", WiFi.softAPIP());
  apMode = true;
  Serial.printf("[WIFI] setup AP '%s' -> http://%s\n", host.c_str(), WiFi.softAPIP().toString().c_str());
}

static void stopAP() {
  dns.stop();
  WiFi.softAPdisconnect(true);
  WiFi.mode(WIFI_STA);
  apMode = false;
  Serial.println("[WIFI] setup AP closed");
}

bool allOn();
static String upper(String s) { s.trim(); s.toUpperCase(); return s; }

static void onMqtt(char* topic, byte* payload, unsigned int len) {
  String t(topic), p;
  p.reserve(len);
  for (unsigned i = 0; i < len; i++) p += (char)payload[i];

  if (t == base + "/cmd") {
    String c = upper(p);
    // ntfy: إشعارات للموبايل حتى والأبلكيشن مقفول.  "NTFY topic" أو "NTFY OFF"
    if (c.startsWith("NTFY")) {
      String topic = p.substring(4); topic.trim();
      if (topic.equalsIgnoreCase("OFF")) cfg["ntfy"].to<JsonObject>();
      else if (topic.length()) cfg["ntfy"]["topic"] = topic;
      saveConfig();
      mqtt.publish((base + "/config/result").c_str(), "ok");
      return;
    }
    if (c == "HA") { haPublish(); return; }
    if (c == "RESTART") restartAt = millis() + 500;
    else if (c == "ALL_ON" || c == "ALL_OFF") {   // كل الريلايهات مرة واحدة
      for (auto comp : components) if (comp->type == "relay" || comp->type == "light") comp->command(c == "ALL_ON" ? "ON" : "OFF");
    }
    else if (c == "INFO") publishInfo();
    else if (c == "CONFIG") {             // يبعت الإعدادات من غير الباسوردات
      JsonDocument d = cfg;
      d["wifi"]["pass"] = "***"; d["mqtt"]["pass"] = "***"; d["admin"]["pass"] = "***";
      String s; serializeJson(d, s);
      mqtt.publish((base + "/config").c_str(), s.c_str());
    }
    return;
  }
  if (t == base + "/config/set") {        // ابلكيشن الموبايل يقدر يغيّر المكونات والأوامر
    String err;
    if (saveConfigFromJson(p, err)) { mqtt.publish((base + "/config/result").c_str(), "ok"); restartAt = millis() + 1000; }
    else mqtt.publish((base + "/config/result").c_str(), err.c_str());
    return;
  }
  if (t == base + "/away/set") { smartAwaySet(p); return; }   // وضع السفر
  if (t == base + "/all/set") {           // مفتاح "الكل" زي S.Garage: ON أو OFF
    String c = upper(p);
    if (c == "ON" || c == "OFF" || c == "TOGGLE") {
      bool on = c == "TOGGLE" ? !allOn() : c == "ON";
      for (auto comp : components) if (comp->type == "relay" || comp->type == "light") comp->command(on ? "ON" : "OFF");
    }
    return;
  }
  String pre = base + "/";
  if (t.startsWith(pre) && t.endsWith("/set")) {
    String id = t.substring(pre.length(), t.length() - 4);
    Component* c = findComponent(id);
    if (c) { c->command(upper(p)); c->dirty = true; }
  }
}

void publishInfo() {
  if (!mqtt.connected()) return;
  JsonDocument d;
  d["id"] = deviceId(); d["name"] = cfg["name"]; d["chip"] = CHIP_NAME; d["fw"] = FW_VERSION;
  d["ip"] = WiFi.localIP().toString();
  JsonArray a = d["components"].to<JsonArray>();
  for (auto c : components) describe(c, a.add<JsonObject>(), false);
  String s; serializeJson(d, s);
  mqtt.publish((base + "/info").c_str(), s.c_str(), true);
}

// كل الريلايهات والنور شغالين؟ (لحالة مفتاح "الكل")
bool allOn() {
  bool any = false;
  for (auto c : components) {
    if (c->type != "relay" && c->type != "light") continue;
    JsonDocument d; c->state(d.to<JsonObject>());
    if (String(d["state"] | "") != "ON") return false;
    any = true;
  }
  return any;
}

static int lastAll = -1;   // آخر حالة اتبعتت لـ all/state

void publishDirty() {
  if (!mqtt.connected()) { lastAll = -1; return; }   // تفضل dirty لحد ما يتصل
  bool relayChanged = false;
  for (auto c : components) {
    if (!c->dirty) continue;
    if (c->type == "relay" || c->type == "light") relayChanged = true;
    c->dirty = false;
    JsonDocument d; c->state(d.to<JsonObject>());
    String s; serializeJson(d, s);
    mqtt.publish((base + "/" + c->id + "/state").c_str(), s.c_str(), true);
  }
  // حالة "الكل": ON لو كلهم شغالين، OFF لو فيه واحد مطفي (رسالة عادية مش JSON)
  if (relayChanged || lastAll < 0) {
    int now = allOn() ? 1 : 0;
    bool hasRelay = false;
    for (auto c : components) if (c->type == "relay" || c->type == "light") hasRelay = true;
    if (hasRelay && now != lastAll) {
      lastAll = now;
      mqtt.publish((base + "/all/state").c_str(), now ? "ON" : "OFF", true);
    }
  }
}

void mqttPublishEvent(Component* c, const String& ev) {
  if (!mqtt.connected()) return;
  JsonDocument d;
  d["c"] = c->id; d["name"] = c->name; d["t"] = c->type; d["e"] = ev;
  if (isAlert(c, ev)) d["alert"] = true;
  c->state(d["s"].to<JsonObject>());
  String s; serializeJson(d, s);
  mqtt.publish((base + "/event").c_str(), s.c_str());
}

static void mqttLoop() {
  if (!mqttOn || WiFi.status() != WL_CONNECTED) return;
  if (mqtt.connected()) { mqtt.loop(); return; }
  if (lastMqttTry && millis() - lastMqttTry < 5000) return;
  lastMqttTry = millis();

  String cid = host + "-" + deviceId();
  String will = base + "/status";
  String u = cfg["mqtt"]["user"] | "", pw = cfg["mqtt"]["pass"] | "";
  bool ok = u.length()
    ? mqtt.connect(cid.c_str(), u.c_str(), pw.c_str(), will.c_str(), 1, true, "offline")
    : mqtt.connect(cid.c_str(), will.c_str(), 1, true, "offline");
  if (!ok) { Serial.printf("[MQTT] connect failed rc=%d\n", mqtt.state()); return; }

  Serial.printf("[MQTT] connected, topic %s\n", base.c_str());
  mqtt.publish(will.c_str(), "online", true);
  mqtt.subscribe((base + "/+/set").c_str());   // يشمل config/set
  mqtt.subscribe((base + "/cmd").c_str());
  publishInfo();
  haPublish();   // Home Assistant يشوف الجهاز لوحده
  smartOnline();
  for (auto c : components) c->dirty = true;
}

void netBegin() {
  host = makeHostName();
  String ssid = cfg["wifi"]["ssid"] | "", pass = cfg["wifi"]["pass"] | "";

  WiFi.persistent(false);
  WiFi.mode(WIFI_OFF);
  SET_HOSTNAME(host.c_str());
  WiFi.mode(WIFI_STA);
  WiFi.setAutoReconnect(true);

  // IP ثابت لو متحدد
  String sip = cfg["wifi"]["ip"] | "";
  if (sip.length()) {
    IPAddress ip, gw, sn, dn;
    bool ok = ip.fromString(sip) && gw.fromString(String(cfg["wifi"]["gateway"] | "")) &&
              sn.fromString(String(cfg["wifi"]["subnet"] | "255.255.255.0"));
    if (!dn.fromString(String(cfg["wifi"]["dns"] | "8.8.8.8"))) dn = gw;
    if (ok && WiFi.config(ip, gw, sn, dn)) Serial.printf("[WIFI] static IP %s\n", sip.c_str());
    else Serial.println("[WIFI] static IP invalid, using DHCP");
  }

  if (ssid.length()) {
    Serial.printf("[WIFI] connecting to '%s'", ssid.c_str());
    WiFi.begin(ssid.c_str(), pass.c_str());
    uint32_t t = millis();
    while (WiFi.status() != WL_CONNECTED && millis() - t < 20000) { delay(250); Serial.print('.'); }
    Serial.println();
  }
  if (WiFi.status() == WL_CONNECTED) Serial.printf("[WIFI] IP %s  http://%s.local\n", WiFi.localIP().toString().c_str(), host.c_str());
  else startAP();

  MDNS.begin(host.c_str());
  MDNS.addService("http", "tcp", 80);

  ArduinoOTA.setHostname(host.c_str());
  String ap = cfg["admin"]["pass"] | "";
  if (ap.length()) ArduinoOTA.setPassword(ap.c_str());
  ArduinoOTA.begin();

  base = String(cfg["mqtt"]["prefix"] | "smarthome") + "/" + deviceId();
  mqttHost = cfg["mqtt"]["host"] | "";
  if (mqttHost.length()) {
    bool tls = cfg["mqtt"]["tls"] | false;
    if (tls) {
      // تشفير من غير التحقق من الشهادة (كفاية لأغلب السيرفرات السحابية)
      tlsClient.setInsecure();
#if defined(ESP8266)
      tlsClient.setBufferSizes(4096, 1024);   // توفير رامات على ESP8266
#endif
      mqtt.setClient(tlsClient);
    }
    mqtt.setServer(mqttHost.c_str(), cfg["mqtt"]["port"] | (tls ? 8883 : 1883));
    Serial.printf("[MQTT] %s:%d %s\n", mqttHost.c_str(), (int)(cfg["mqtt"]["port"] | 0), tls ? "TLS" : "plain");
    mqtt.setBufferSize(4096);
    mqtt.setCallback(onMqtt);
    mqttOn = true;
  }
}

static uint32_t lostSince = 0;

void netLoop() {
  // لو الواي فاي فصل أكتر من دقيقتين نفتح نقطة الإعداد (والجهاز يفضل يحاول يرجع)
  String wssid = cfg["wifi"]["ssid"] | "";
  if (!apMode && wssid.length()) {
    if (WiFi.status() == WL_CONNECTED) lostSince = 0;
    else if (!lostSince) lostSince = millis();
    else if (millis() - lostSince > 120000UL) { Serial.println("[WIFI] lost for 2 min"); startAP(); lostSince = 0; }
  }
  if (apMode) {
    dns.processNextRequest();
    String ssid = cfg["wifi"]["ssid"] | "";
    // لو الشبكة رجعت ومحدش متصل بنقطة الإعداد نقفلها
    if (ssid.length() && WiFi.status() == WL_CONNECTED && WiFi.softAPgetStationNum() == 0) stopAP();
  }
  ArduinoOTA.handle();
#if defined(ESP8266)
  MDNS.update();
#endif
  mqttLoop();
}
