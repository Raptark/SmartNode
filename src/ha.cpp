// Home Assistant MQTT Discovery: كل مكون بيظهر في Home Assistant لوحده، من غير أي YAML
#include "ha.h"
#include "config.h"
#include "components.h"
#include "net.h"

extern PubSubClient mqtt;

static String node() { return "smartnode_" + deviceId(); }

// entity واحد. kind: switch / light / binary_sensor / sensor / cover
static void entity(Component* c, const char* kind, const String& suffix, const String& label,
                   void (*fill)(JsonObject e, Component* c, const String& st, const String& set, void* x), void* x) {
  const String base = baseTopic();
  const String obj = c->id + (suffix.length() ? "_" + suffix : "");
  JsonDocument d;
  JsonObject e = d.to<JsonObject>();
  e["name"] = label.length() ? c->name + " " + label : c->name;
  e["uniq_id"] = "sn_" + deviceId() + "_" + obj;
  e["obj_id"] = "sn_" + deviceId() + "_" + obj;
  e["avty_t"] = base + "/status";
  JsonObject dev = e["dev"].to<JsonObject>();
  dev["ids"].to<JsonArray>().add(node());
  dev["name"] = cfg["name"] | "SmartNode";
  dev["mf"] = "SmartNode"; dev["mdl"] = CHIP_NAME; dev["sw"] = FW_VERSION;
  if (WiFi.isConnected()) dev["cu"] = "http://" + WiFi.localIP().toString();
  fill(e, c, base + "/" + c->id + "/state", base + "/" + c->id + "/set", x);
  String prefix = cfg["ha"]["prefix"] | "homeassistant";
  String topic = prefix + "/" + kind + "/" + node() + "/" + obj + "/config";
  String s; serializeJson(d, s);
  mqtt.publish(topic.c_str(), s.c_str(), true);
}

static void fSwitch(JsonObject e, Component*, const String& st, const String& set, void*) {
  e["stat_t"] = st; e["cmd_t"] = set; e["val_tpl"] = "{{ value_json.state }}"; e["pl_on"] = "ON"; e["pl_off"] = "OFF";
}
static void fDimmer(JsonObject e, Component*, const String& st, const String& set, void*) {
  e["stat_t"] = st; e["cmd_t"] = set; e["stat_val_tpl"] = "{{ value_json.state }}"; e["pl_on"] = "ON"; e["pl_off"] = "OFF";
  e["bri_cmd_t"] = set; e["bri_stat_t"] = st; e["bri_val_tpl"] = "{{ value_json.brightness }}"; e["bri_scl"] = 100;
  e["on_cmd_type"] = "brightness";
}
static void fRgb(JsonObject e, Component* c, const String& st, const String& set, void* x) {
  fDimmer(e, c, st, set, x);
  e["rgb_cmd_t"] = set;
  e["rgb_cmd_tpl"] = "{{ '#%02x%02x%02x' | format(red, green, blue) }}";
  JsonArray fx = e["fx_list"].to<JsonArray>(); fx.add("RAINBOW");
  e["fx_cmd_t"] = set;
}
static void fBinary(JsonObject e, Component*, const String& st, const String&, void* x) {
  e["stat_t"] = st; e["val_tpl"] = "{{ value_json.state }}"; e["pl_on"] = "ON"; e["pl_off"] = "OFF";
  if (x) e["dev_cla"] = (const char*)x;
}
struct Num { const char* field; const char* unit; const char* cls; };
static void fSensor(JsonObject e, Component*, const String& st, const String&, void* x) {
  Num* n = (Num*)x;
  e["stat_t"] = st;
  e["val_tpl"] = String("{{ value_json.") + n->field + " | default(none) }}";
  if (n->unit && *n->unit) e["unit_of_meas"] = n->unit;
  if (n->cls && *n->cls) e["dev_cla"] = n->cls;
  if (n->unit && *n->unit) e["stat_cla"] = String(n->field) == "energy" || String(n->field) == "liters" ? "total_increasing" : "measurement";
}
static void fText(JsonObject e, Component*, const String& st, const String&, void*) {
  e["stat_t"] = st; e["val_tpl"] = "{{ value_json.state }}"; e["json_attr_t"] = st;
}
static void fCover(JsonObject e, Component*, const String&, const String& set, void*) {
  e["cmd_t"] = set; e["pl_open"] = "OPEN"; e["pl_cls"] = "CLOSE"; e["pl_stop"] = nullptr; e["optimistic"] = true;
}

static void sensors(Component* c, std::initializer_list<Num> list) {
  for (auto& n : list) { Num* p = new Num(n); entity(c, "sensor", n.field, "", fSensor, p); delete p; }
}

void haPublish() {
  if (!mqtt.connected() || !(cfg["ha"]["on"] | true)) return;
  for (auto c : components) {
    const String& t = c->type;
    if (t == "relay" || t == "buzzer") entity(c, "switch", "", "", fSwitch, nullptr);
    else if (t == "light") entity(c, "light", "", "", fSwitch, nullptr);
    else if (t == "dimmer" || t == "led" || t == "pwm") entity(c, "light", "", "", fDimmer, nullptr);
    else if (t == "ws2812" || t == "neopixel") entity(c, "light", "", "", fRgb, nullptr);
    else if (t == "pir" || t == "motion") entity(c, "binary_sensor", "", "", fBinary, (void*)"motion");
    else if (t == "door" || t == "reed") entity(c, "binary_sensor", "", "", fBinary, (void*)"door");
    else if (t == "water") entity(c, "binary_sensor", "", "", fBinary, (void*)"moisture");
    else if (t == "smoke" || t == "flame") entity(c, "binary_sensor", "", "", fBinary, (void*)"smoke");
    else if (t == "vibration") entity(c, "binary_sensor", "", "", fBinary, (void*)"vibration");
    else if (t == "switch" || t == "binary") entity(c, "binary_sensor", "", "", fBinary, nullptr);
    else if (t == "soil") sensors(c, {{"value", "%", "moisture"}});
    else if (t == "analog" || t == "ldr" || t == "gas" || t == "water_level" || t == "rain") sensors(c, {{"value", "%", ""}});
    else if (t == "dht" || t == "dht22" || t == "dht11") sensors(c, {{"temperature", "°C", "temperature"}, {"humidity", "%", "humidity"}});
    else if (t == "ds18b20") sensors(c, {{"temperature", "°C", "temperature"}});
    else if (t == "bme280") sensors(c, {{"temperature", "°C", "temperature"}, {"humidity", "%", "humidity"}, {"pressure", "hPa", "atmospheric_pressure"}});
    else if (t == "bh1750") sensors(c, {{"lux", "lx", "illuminance"}});
    else if (t == "ultrasonic" || t == "hcsr04") sensors(c, {{"distance", "cm", "distance"}});
    else if (t == "pzem") sensors(c, {{"voltage", "V", "voltage"}, {"current", "A", "current"}, {"power", "W", "power"}, {"energy", "kWh", "energy"}, {"frequency", "Hz", "frequency"}});
    else if (t == "flow") sensors(c, {{"flow", "L/min", ""}, {"liters", "L", "water"}});
    else if (t == "servo") entity(c, "cover", "", "", fCover, nullptr);
    else if (t == "rfid" || t == "rc522" || t == "keypad" || t == "ir_rx") entity(c, "sensor", "", "", fText, nullptr);
  }
}
