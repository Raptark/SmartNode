// كل المكونات المدعومة. كل مكون بيتعمل من سطر في components[] في الإعدادات.
#include "components.h"
#include <DHT.h>
#include <OneWire.h>
#include <DallasTemperature.h>
#include <Wire.h>
#include <BH1750.h>
#include <SPI.h>
#include <MFRC522.h>

std::vector<Component*> components;

Component* findComponent(const String& id) {
  for (auto c : components) if (c->id == id) return c;
  return nullptr;
}

void describe(Component* c, JsonObject o, bool withState) {
  o["id"] = c->id;
  o["type"] = c->type;
  o["name"] = c->name;
  o["ctrl"] = c->controllable();
  if (withState) c->state(o);
}

static float r1(float v) { return roundf(v * 10.0f) / 10.0f; }

static bool isNumber(const String& s) {
  if (!s.length()) return false;
  for (unsigned i = 0; i < s.length(); i++) if (!isDigit(s[i])) return false;
  return true;
}

// ---------------------------------------------------------------- Threshold
// حدود عليا وسفلى لأي حساس رقمي -> أحداث HIGH / LOW / NORMAL
struct Threshold {
  bool hasHigh = false, hasLow = false;
  float high = 0, low = 0, hyst = 0;
  int zone = 0;  // 1 high, -1 low, 0 normal

  void load(JsonObjectConst o) {
    if (o["high"].is<float>()) { hasHigh = true; high = o["high"]; }
    if (o["low"].is<float>())  { hasLow = true;  low = o["low"]; }
    hyst = o["hyst"] | 0.0f;
  }
  const char* check(float v) {
    if (!hasHigh && !hasLow) return nullptr;
    int z = zone;
    if (hasHigh && v > high) z = 1;
    else if (hasLow && v < low) z = -1;
    else if (zone == 1 && (!hasHigh || v < high - hyst)) z = 0;
    else if (zone == -1 && (!hasLow || v > low + hyst)) z = 0;
    if (z == zone) return nullptr;
    zone = z;
    return z == 1 ? "HIGH" : (z == -1 ? "LOW" : "NORMAL");
  }
};

class NumericSensor : public Component {
protected:
  Threshold th;
  uint32_t interval, last = 0;
  bool first = true;
  NumericSensor(JsonObjectConst o, uint32_t defInterval) {
    th.load(o);
    interval = o["interval"] | defInterval;
    if (interval < 100) interval = 100;
  }
  bool due() {
    if (first || millis() - last >= interval) { last = millis(); first = false; return true; }
    return false;
  }
  void check(float v) { const char* ev = th.check(v); if (ev) emit(ev); }
  void zoneState(JsonObject s) {
    if (th.hasHigh || th.hasLow) s["zone"] = th.zone == 1 ? "HIGH" : (th.zone == -1 ? "LOW" : "NORMAL");
  }
};

// ---------------------------------------------------------------- Relay
class Relay : public Component {
  int pin; bool inv, od; uint32_t pulseMs; bool on; uint32_t onAt = 0;
  // open_drain: لموديول ريلاي 5V بيشتغل LOW على بوردة 3.3V
  // تشغيل = OUTPUT LOW ، إطفاء = INPUT (الموديول يشد الإشارة لفوق لوحده فيقفل صح)
  void apply() {
    if (od) {
      if (on) { pinMode(pin, OUTPUT); digitalWrite(pin, LOW); }
      else pinMode(pin, INPUT);
    } else {
      digitalWrite(pin, (on ^ inv) ? HIGH : LOW);
    }
    if (on) onAt = millis();
    dirty = true;
  }
public:
  Relay(JsonObjectConst o) {
    pin = o["pin"] | -1; inv = o["inverted"] | false; od = o["open_drain"] | false;
    pulseMs = o["pulse_ms"] | 0; on = o["default_on"] | false;
  }
  void begin() override {
    if (pin < 0) return;
    if (!od) { digitalWrite(pin, (on ^ inv) ? HIGH : LOW); pinMode(pin, OUTPUT); }
    apply();
  }
  void set(bool v) {
    if (pin < 0) return;
    if (v == on) { if (v) onAt = millis(); return; }
    on = v; apply(); emit(on ? "ON" : "OFF");
  }
  void loop() override { if (pulseMs && on && millis() - onAt >= pulseMs) set(false); }
  void state(JsonObject s) override { s["state"] = on ? "ON" : "OFF"; }
  bool command(const String& c) override {
    if (c == "ON" || c == "1") set(true);
    else if (c == "OFF" || c == "0") set(false);
    else if (c == "TOGGLE") set(!on);
    else return false;
    return true;
  }
  bool controllable() const override { return true; }
};

// ---------------------------------------------------------------- Dimmer / LED (PWM)
class Dimmer : public Component {
  int pin; bool inv; int level = 0, lastOn = 100;
  void apply() { int v = level * 255 / 100; if (inv) v = 255 - v; analogWrite(pin, v); dirty = true; }
  void setLevel(int l) {
    l = constrain(l, 0, 100);
    if (l == level) return;
    bool wasOn = level > 0;
    level = l; if (l > 0) lastOn = l;
    apply();
    if (wasOn != (l > 0)) emit(l > 0 ? "ON" : "OFF");
  }
public:
  Dimmer(JsonObjectConst o) { pin = o["pin"] | -1; inv = o["inverted"] | false; }
  void begin() override {
    if (pin < 0) return;
    pinMode(pin, OUTPUT);
#if defined(ESP8266)
    analogWriteRange(255);
#endif
    apply();
  }
  void state(JsonObject s) override { s["state"] = level > 0 ? "ON" : "OFF"; s["brightness"] = level; }
  bool command(const String& c) override {
    if (pin < 0) return false;
    if (c == "ON") setLevel(lastOn);
    else if (c == "OFF") setLevel(0);
    else if (c == "TOGGLE") setLevel(level > 0 ? 0 : lastOn);
    else if (isNumber(c)) setLevel(c.toInt());
    else return false;
    return true;
  }
  bool controllable() const override { return true; }
};

// ---------------------------------------------------------------- Button / Switch
class Button : public Component {
  int pin; bool pullup, inv, isSwitch; uint16_t longMs;
  bool raw = false, stable = false, longFired = false;
  uint32_t lastChange = 0, pressAt = 0, releaseAt = 0; uint8_t clicks = 0;
  bool readActive() {
    bool high = digitalRead(pin) == HIGH;
    bool active = pullup ? !high : high;
    return inv ? !active : active;
  }
  void onChange(bool a) {
    if (isSwitch) { emit(a ? "ON" : "OFF"); return; }
    if (a) { pressAt = millis(); longFired = false; }
    else if (!longFired) { clicks++; releaseAt = millis(); }
  }
public:
  Button(JsonObjectConst o, bool sw) {
    pin = o["pin"] | -1; pullup = o["pullup"] | true; inv = o["inverted"] | false;
    longMs = o["long_ms"] | 800; isSwitch = sw;
  }
  void begin() override {
    if (pin < 0) return;
    pinMode(pin, pullup ? INPUT_PULLUP : INPUT);
    raw = stable = readActive();
  }
  void loop() override {
    if (pin < 0) return;
    bool r = readActive();
    if (r != raw) { raw = r; lastChange = millis(); }
    if (millis() - lastChange > 30 && stable != raw) { stable = raw; dirty = true; onChange(stable); }
    if (!isSwitch) {
      if (stable && !longFired && millis() - pressAt > longMs) { longFired = true; clicks = 0; emit("LONG"); }
      if (!stable && clicks > 0 && millis() - releaseAt > 300) { emit(clicks >= 2 ? "DOUBLE" : "PRESS"); clicks = 0; }
    }
  }
  void state(JsonObject s) override { s["state"] = stable ? "ON" : "OFF"; }
};

// ---------------------------------------------------------------- Motion (PIR / RCWL)
class Motion : public Component {
  int pin; bool inv; uint32_t timeoutMs; bool active = false; uint32_t lastSeen = 0;
public:
  Motion(JsonObjectConst o) {
    pin = o["pin"] | -1; inv = o["inverted"] | false;
    timeoutMs = (uint32_t)(o["timeout"] | 0) * 1000UL;
  }
  void begin() override { if (pin >= 0) pinMode(pin, INPUT); }
  void loop() override {
    if (pin < 0) return;
    bool v = digitalRead(pin) == HIGH; if (inv) v = !v;
    if (v) { lastSeen = millis(); if (!active) { active = true; emit("ON"); } }
    else if (active && millis() - lastSeen >= timeoutMs) { active = false; emit("OFF"); }
  }
  void state(JsonObject s) override { s["state"] = active ? "ON" : "OFF"; s["class"] = "motion"; }
};

// ---------------------------------------------------------------- Binary (door, water leak, flame, smoke, vibration...)
class BinarySensor : public Component {
  int pin; bool pullup, inv; String cls; bool st = false, raw = false; uint32_t chg = 0; uint16_t debounce;
  bool readV() { bool v = digitalRead(pin) == HIGH; return inv ? !v : v; }
public:
  BinarySensor(JsonObjectConst o, const String& defCls) {
    pin = o["pin"] | -1; pullup = o["pullup"] | false; inv = o["inverted"] | false;
    debounce = o["debounce"] | 50;
    const char* c = o["class"]; cls = c ? String(c) : defCls;
  }
  void begin() override {
    if (pin < 0) return;
    pinMode(pin, pullup ? INPUT_PULLUP : INPUT);
    st = raw = readV();
  }
  void loop() override {
    if (pin < 0) return;
    bool r = readV();
    if (r != raw) { raw = r; chg = millis(); }
    if (st != raw && millis() - chg >= debounce) { st = raw; emit(st ? "ON" : "OFF"); }
  }
  void state(JsonObject s) override { s["state"] = st ? "ON" : "OFF"; s["class"] = cls; }
};

// ---------------------------------------------------------------- Analog (LDR, MQ gas, soil, water level, rain...)
class AnalogSensor : public NumericSensor {
  int pin; bool invert; String cls; float value = NAN; int raw = 0;
public:
  AnalogSensor(JsonObjectConst o, const String& defCls) : NumericSensor(o, 2000) {
    pin = o["pin"] | -1; invert = o["invert"] | false;
    const char* c = o["class"]; cls = c ? String(c) : defCls;
  }
  void loop() override {
    if (pin < 0 || !due()) return;
    long sum = 0;
    for (int i = 0; i < 8; i++) { sum += analogRead(pin); delayMicroseconds(200); }
    raw = sum / 8;
    float p = r1(raw * 100.0f / ADC_MAX);
    if (invert) p = r1(100.0f - p);
    if (isnan(value) || fabsf(p - value) >= 1.0f) { value = p; dirty = true; }
    check(p);
  }
  void state(JsonObject s) override {
    s["class"] = cls;
    if (!isnan(value)) s["value"] = value;
    s["unit"] = "%"; s["raw"] = raw;
    zoneState(s);
  }
};

// ---------------------------------------------------------------- DHT11 / DHT22
class DhtSensor : public NumericSensor {
  DHT* dht = nullptr; int pin, model; bool watchHum; float t = NAN, h = NAN; bool err = false;
public:
  DhtSensor(JsonObjectConst o, int defModel) : NumericSensor(o, 5000) {
    pin = o["pin"] | -1; model = o["model"] | defModel;
    watchHum = String(o["watch"] | "temperature") == "humidity";
    if (interval < 2000) interval = 2000;
  }
  void begin() override {
    if (pin < 0) return;
    dht = new DHT(pin, model == 11 ? DHT11 : DHT22);
    dht->begin();
  }
  void loop() override {
    if (!dht || !due()) return;
    float nt = dht->readTemperature(), nh = dht->readHumidity();
    if (isnan(nt) || isnan(nh)) { if (!err) { err = true; dirty = true; } return; }
    if (err) { err = false; dirty = true; }
    nt = r1(nt); nh = r1(nh);
    if (nt != t || nh != h) { t = nt; h = nh; dirty = true; }
    check(watchHum ? h : t);
  }
  void state(JsonObject s) override {
    if (!isnan(t)) { s["temperature"] = t; s["humidity"] = h; }
    if (err) s["error"] = true;
    zoneState(s);
  }
};

// ---------------------------------------------------------------- DS18B20
class Ds18b20 : public NumericSensor {
  OneWire* ow = nullptr; DallasTemperature* dt = nullptr; int pin;
  float t = NAN; bool pending = false, err = false; uint32_t reqAt = 0;
public:
  Ds18b20(JsonObjectConst o) : NumericSensor(o, 5000) { pin = o["pin"] | -1; if (interval < 1000) interval = 1000; }
  void begin() override {
    if (pin < 0) return;
    ow = new OneWire(pin); dt = new DallasTemperature(ow);
    dt->begin(); dt->setWaitForConversion(false);
  }
  void loop() override {
    if (!dt) return;
    if (pending) {
      if (millis() - reqAt < 800) return;
      pending = false;
      float v = dt->getTempCByIndex(0);
      if (v == DEVICE_DISCONNECTED_C) { if (!err) { err = true; dirty = true; } return; }
      if (err) { err = false; dirty = true; }
      v = r1(v);
      if (v != t) { t = v; dirty = true; }
      check(t);
      return;
    }
    if (due()) { dt->requestTemperatures(); pending = true; reqAt = millis(); }
  }
  void state(JsonObject s) override { if (!isnan(t)) s["temperature"] = t; if (err) s["error"] = true; zoneState(s); }
};

// ---------------------------------------------------------------- BH1750 (lux, I2C)
class Bh1750Sensor : public NumericSensor {
  BH1750 meter; int sda, scl; uint8_t addr; float lux = NAN; bool ok = false;
public:
  Bh1750Sensor(JsonObjectConst o) : NumericSensor(o, 2000) {
    sda = o["sda"] | DEF_SDA; scl = o["scl"] | DEF_SCL; addr = o["address"] | 0x23;
  }
  void begin() override {
    Wire.begin(sda, scl);
    ok = meter.begin(BH1750::CONTINUOUS_HIGH_RES_MODE, addr, &Wire);
    if (!ok) Serial.printf("[BH1750] %s not found\n", id.c_str());
  }
  void loop() override {
    if (!ok || !due()) return;
    float v = meter.readLightLevel();
    if (v < 0) return;
    v = r1(v);
    if (isnan(lux) || fabsf(v - lux) >= 1.0f) { lux = v; dirty = true; }
    check(v);
  }
  void state(JsonObject s) override { if (!isnan(lux)) s["lux"] = lux; if (!ok) s["error"] = true; zoneState(s); }
};

// ---------------------------------------------------------------- HC-SR04 ultrasonic
class Ultrasonic : public NumericSensor {
  int trig, echo; float cm = NAN; bool err = false;
public:
  Ultrasonic(JsonObjectConst o) : NumericSensor(o, 1000) { trig = o["trig"] | -1; echo = o["echo"] | -1; }
  void begin() override {
    if (trig < 0 || echo < 0) return;
    pinMode(trig, OUTPUT); pinMode(echo, INPUT); digitalWrite(trig, LOW);
  }
  void loop() override {
    if (trig < 0 || echo < 0 || !due()) return;
    digitalWrite(trig, LOW); delayMicroseconds(2);
    digitalWrite(trig, HIGH); delayMicroseconds(10);
    digitalWrite(trig, LOW);
    unsigned long d = pulseIn(echo, HIGH, 30000UL);
    if (!d) { if (!err) { err = true; dirty = true; } return; }
    if (err) { err = false; dirty = true; }
    float v = r1(d * 0.0343f / 2.0f);
    if (isnan(cm) || fabsf(v - cm) >= 1.0f) { cm = v; dirty = true; }
    check(v);
  }
  void state(JsonObject s) override { if (!isnan(cm)) s["distance"] = cm; if (err) s["error"] = true; zoneState(s); }
};

// ---------------------------------------------------------------- Buzzer
class Buzzer : public Component {
  enum Mode { M_OFF, M_ON, M_BEEP, M_ALARM };
  int pin; bool passive, inv; int freq; Mode mode = M_OFF; bool out = false; int left = 0; uint32_t t = 0;
  void setOut(bool v) {
    out = v;
    if (passive) { if (v) tone(pin, freq); else noTone(pin); }
    else digitalWrite(pin, (v ^ inv) ? HIGH : LOW);
  }
  void setMode(Mode m) { mode = m; dirty = true; }
public:
  Buzzer(JsonObjectConst o) {
    pin = o["pin"] | -1; passive = o["passive"] | false; inv = o["inverted"] | false; freq = o["freq"] | 2000;
  }
  void begin() override { if (pin < 0) return; pinMode(pin, OUTPUT); setOut(false); }
  void loop() override {
    if (pin < 0) return;
    if (mode == M_BEEP && millis() - t >= 150) {
      t = millis(); setOut(!out);
      if (--left <= 0) { setOut(false); setMode(M_OFF); }
    } else if (mode == M_ALARM && millis() - t >= 400) {
      t = millis(); setOut(!out);
    }
  }
  bool command(const String& c) override {
    if (pin < 0) return false;
    if (c == "OFF" || c == "0") { setOut(false); setMode(M_OFF); }
    else if (c == "ON" || c == "1") { setOut(true); setMode(M_ON); }
    else if (c.startsWith("BEEP")) {
      int n = 2; int k = c.indexOf(':'); if (k > 0) n = constrain(c.substring(k + 1).toInt(), 1, 20);
      setOut(true); t = millis(); left = n * 2 - 1; setMode(M_BEEP);
    }
    else if (c == "ALARM") { setOut(true); t = millis(); setMode(M_ALARM); }
    else if (c == "TOGGLE") return command(mode == M_OFF ? "ON" : "OFF");
    else return false;
    return true;
  }
  void state(JsonObject s) override {
    static const char* names[] = {"OFF", "ON", "BEEP", "ALARM"};
    s["state"] = mode == M_OFF ? "OFF" : "ON"; s["mode"] = names[mode];
  }
  bool controllable() const override { return true; }
};

// ---------------------------------------------------------------- RFID RC522
class Rfid : public Component {
  MFRC522* r = nullptr; int ss, rst, sck, miso, mosi;
  std::vector<String> allowed; String lastUid, lastResult; uint32_t lastRead = 0, lastPoll = 0;
  static String norm(String u) { u.trim(); u.replace(" ", ""); u.replace(":", ""); u.toUpperCase(); return u; }
public:
  Rfid(JsonObjectConst o) {
    ss = o["ss"] | DEF_RFID_SS; rst = o["rst"] | DEF_RFID_RST;
    sck = o["sck"] | -1; miso = o["miso"] | -1; mosi = o["mosi"] | -1;
    if (o["allowed"].is<JsonArrayConst>()) {
      for (JsonVariantConst v : o["allowed"].as<JsonArrayConst>()) {
        const char* s = v.as<const char*>(); if (s && *s) allowed.push_back(norm(s));
      }
    } else if (o["allowed"].is<const char*>()) {
      String s = o["allowed"].as<const char*>(); int from = 0;
      while (from <= (int)s.length()) {
        int k = s.indexOf(',', from); if (k < 0) k = s.length();
        String u = norm(s.substring(from, k)); if (u.length()) allowed.push_back(u);
        from = k + 1;
      }
    }
  }
  void begin() override {
#if defined(ESP32)
    if (sck >= 0 && miso >= 0 && mosi >= 0) SPI.begin(sck, miso, mosi, ss); else SPI.begin();
#else
    SPI.begin();
#endif
    r = new MFRC522((uint8_t)ss, (uint8_t)rst);
    r->PCD_Init();
  }
  void loop() override {
    if (!r || millis() - lastPoll < 100) return;
    lastPoll = millis();
    if (!r->PICC_IsNewCardPresent() || !r->PICC_ReadCardSerial()) return;
    String uid;
    for (byte i = 0; i < r->uid.size; i++) {
      if (r->uid.uidByte[i] < 0x10) uid += '0';
      uid += String(r->uid.uidByte[i], HEX);
    }
    uid.toUpperCase();
    r->PICC_HaltA(); r->PCD_StopCrypto1();
    if (uid == lastUid && millis() - lastRead < 2000) { lastRead = millis(); return; }
    lastUid = uid; lastRead = millis();
    if (allowed.empty()) lastResult = "CARD";
    else {
      lastResult = "DENIED";
      for (auto& a : allowed) if (a == uid) { lastResult = "GRANTED"; break; }
    }
    Serial.printf("[RFID] %s %s\n", uid.c_str(), lastResult.c_str());
    emit(lastResult);
  }
  void state(JsonObject s) override {
    s["state"] = lastResult.length() ? lastResult.c_str() : "IDLE";
    if (lastUid.length()) s["uid"] = lastUid;
  }
};

#include "components_extra.inc"

// ---------------------------------------------------------------- Factory
Component* createComponent(JsonObjectConst o, size_t index) {
  String t = o["type"] | "";
  t.toLowerCase();
  Component* c = nullptr;

  if (t == "relay" || t == "light")                      c = new Relay(o);
  else if (t == "dimmer" || t == "led" || t == "pwm")    c = new Dimmer(o);
  else if (t == "button")                                c = new Button(o, false);
  else if (t == "switch")                                c = new Button(o, true);
  else if (t == "pir" || t == "motion")                  c = new Motion(o);
  else if (t == "binary" || t == "door" || t == "reed" || t == "water" ||
           t == "flame" || t == "smoke" || t == "vibration")
                                                         c = new BinarySensor(o, t == "binary" ? "generic" : t);
  else if (t == "analog" || t == "ldr" || t == "gas" || t == "soil" ||
           t == "water_level" || t == "rain")
                                                         c = new AnalogSensor(o, t == "analog" ? "generic" : t);
  else if (t == "dht" || t == "dht22")                   c = new DhtSensor(o, 22);
  else if (t == "dht11")                                 c = new DhtSensor(o, 11);
  else if (t == "ds18b20")                               c = new Ds18b20(o);
  else if (t == "bh1750")                                c = new Bh1750Sensor(o);
  else if (t == "ultrasonic" || t == "hcsr04")           c = new Ultrasonic(o);
  else if (t == "buzzer")                                c = new Buzzer(o);
  else if (t == "rfid" || t == "rc522")                  c = new Rfid(o);
  else                                                   c = createExtraComponent(t, o);

  if (!c) return nullptr;
  c->type = t;
  const char* id = o["id"];
  c->id = (id && *id) ? String(id) : t + String(index + 1);
  const char* nm = o["name"];
  c->name = (nm && *nm) ? String(nm) : c->id;
  return c;
}
