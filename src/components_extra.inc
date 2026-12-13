// مكونات إضافية (v0.3) - الملف ده بيتضاف جوه components.cpp
// شريط ليد RGB ، سيرفو ، كيباد ، IR استقبال وإرسال ، BME280 ، عداد كهربا PZEM-004T ، حساس تدفق مياه

#include <Adafruit_NeoPixel.h>
#include <Adafruit_BME280.h>
#include <Keypad.h>
#include <IRremoteESP8266.h>
#include <IRrecv.h>
#include <IRsend.h>
#include <IRutils.h>
#include <PZEM004Tv30.h>
#if defined(ESP32)
  #include <ESP32Servo.h>
#else
  #include <Servo.h>
  #include <SoftwareSerial.h>
#endif

static bool parseHexColor(const String& s, uint8_t& r, uint8_t& g, uint8_t& b) {
  if (s.length() != 7 || s[0] != '#') return false;
  long v = strtol(s.c_str() + 1, nullptr, 16);
  r = (v >> 16) & 0xFF; g = (v >> 8) & 0xFF; b = v & 0xFF;
  return true;
}

// ---------------------------------------------------------------- شريط ليد RGB (WS2812 / NeoPixel)
class LedStrip : public Component {
  Adafruit_NeoPixel* px = nullptr; int pin, count; uint8_t r = 255, g = 180, b = 80;
  int level = 0, lastOn = 100; bool rainbow = false; uint16_t hue = 0; uint32_t t = 0;
  void show() {
    if (!px) return;
    px->setBrightness(level * 255 / 100);
    if (!rainbow) { for (int i = 0; i < count; i++) px->setPixelColor(i, px->Color(r, g, b)); }
    px->show(); dirty = true;
  }
  void setLevel(int l) {
    l = constrain(l, 0, 100); bool was = level > 0;
    level = l; if (l > 0) lastOn = l; show();
    if (was != (l > 0)) emit(l > 0 ? "ON" : "OFF");
  }
public:
  LedStrip(JsonObjectConst o) { pin = o["pin"] | -1; count = o["count"] | 30; }
  void begin() override { if (pin < 0) return; px = new Adafruit_NeoPixel(count, pin, NEO_GRB + NEO_KHZ800); px->begin(); show(); }
  void loop() override {
    if (!px || !rainbow || level == 0 || millis() - t < 30) return;
    t = millis(); hue += 256;
    for (int i = 0; i < count; i++) px->setPixelColor(i, px->gamma32(px->ColorHSV(hue + (uint32_t)i * 65536UL / count)));
    px->show();
  }
  bool command(const String& c) override {
    if (!px) return false;
    uint8_t nr, ng, nb;
    if (c == "ON") setLevel(lastOn);
    else if (c == "OFF") setLevel(0);
    else if (c == "TOGGLE") setLevel(level > 0 ? 0 : lastOn);
    else if (c == "RAINBOW") { rainbow = true; if (!level) setLevel(lastOn); else show(); }
    else if (c == "SOLID") { rainbow = false; show(); }
    else if (parseHexColor(c, nr, ng, nb)) { r = nr; g = ng; b = nb; rainbow = false; if (!level) setLevel(lastOn); else show(); }
    else if (c.length() && isDigit(c[0])) setLevel(c.toInt());
    else return false;
    return true;
  }
  void state(JsonObject s) override {
    char hex[8]; snprintf(hex, sizeof(hex), "#%02X%02X%02X", r, g, b);
    s["state"] = level > 0 ? "ON" : "OFF"; s["brightness"] = level; s["color"] = hex; s["effect"] = rainbow ? "RAINBOW" : "SOLID";
  }
  bool controllable() const override { return true; }
};

// ---------------------------------------------------------------- سيرفو (شباك، ستارة صغيرة، قفل)
class ServoComp : public Component {
  Servo* sv = nullptr; int pin, angle, openA, closeA; uint32_t pulseMs, openedAt = 0;
  void go(int a) {
    a = constrain(a, 0, 180); if (a == angle) return;
    angle = a; if (sv) sv->write(a); dirty = true;
    if (a == openA) openedAt = millis();
    emit(a == openA ? "OPEN" : a == closeA ? "CLOSE" : "MOVE");
  }
public:
  ServoComp(JsonObjectConst o) { pin = o["pin"] | -1; openA = o["open"] | 90; closeA = o["close"] | 0; angle = closeA; pulseMs = o["pulse_ms"] | 0; }
  void begin() override { if (pin < 0) return; sv = new Servo(); sv->attach(pin); sv->write(angle); }
  void loop() override { if (pulseMs && angle == openA && millis() - openedAt >= pulseMs) go(closeA); }
  bool command(const String& c) override {
    if (c == "OPEN" || c == "ON") go(openA);
    else if (c == "CLOSE" || c == "OFF") go(closeA);
    else if (c == "TOGGLE") go(angle == openA ? closeA : openA);
    else if (c.length() && isDigit(c[0])) go(c.toInt());
    else return false;
    return true;
  }
  void state(JsonObject s) override { s["angle"] = angle; s["state"] = angle == openA ? "ON" : "OFF"; }
  bool controllable() const override { return true; }
};

// ---------------------------------------------------------------- كيباد 4x4 أو 4x3 (كود للباب)
class KeypadComp : public Component {
  Keypad* kp = nullptr; byte rowPins[4], colPins[4]; byte nr = 0, nc = 0;
  char km[16];   // خريطة الزراير (صف ورا صف) حسب عدد الأعمدة
  std::vector<String> codes; String typed, last; uint32_t lastKey = 0;
public:
  KeypadComp(JsonObjectConst o) {
    for (JsonVariantConst v : o["rows"].as<JsonArrayConst>()) if (nr < 4) rowPins[nr++] = v.as<int>();
    for (JsonVariantConst v : o["cols"].as<JsonArrayConst>()) if (nc < 4) colPins[nc++] = v.as<int>();
    if (o["codes"].is<JsonArrayConst>()) { for (JsonVariantConst v : o["codes"].as<JsonArrayConst>()) codes.push_back(v.as<String>()); }
    else if (o["code"].is<const char*>()) codes.push_back(o["code"].as<String>());
  }
  void begin() override {
    if (nr < 4 || nc < 3) { Serial.printf("[KEYPAD] %s needs 4 rows and 3-4 cols\n", id.c_str()); return; }
    const char* full = "123A456B789C*0#D";
    for (byte r = 0; r < 4; r++) for (byte c = 0; c < nc; c++) km[r * nc + c] = full[r * 4 + c];
    kp = new Keypad(km, rowPins, colPins, nr, nc);
  }
  void loop() override {
    if (!kp) return;
    if (typed.length() && millis() - lastKey > 10000) typed = "";   // 10 ثواني من غير ضغط = يمسح
    char k = kp->getKey();
    if (!k) return;
    lastKey = millis();
    if (k == '*') { typed = ""; return; }
    if (k == '#') {
      bool ok = false; for (auto& c : codes) if (c == typed) ok = true;
      last = ok ? "GRANTED" : "DENIED"; typed = "";
      emit(codes.empty() ? "CODE" : last);
      return;
    }
    if (typed.length() < 12) typed += k;
    emit(String("KEY"));
  }
  void state(JsonObject s) override { s["state"] = last.length() ? last.c_str() : "IDLE"; s["typed"] = typed.length(); }
};

// ---------------------------------------------------------------- استقبال ريموت IR (بتعلّم أي ريموت)
class IrRecvComp : public Component {
  IRrecv* rx = nullptr; decode_results res; int pin; String lastCode, lastProto;
public:
  IrRecvComp(JsonObjectConst o) { pin = o["pin"] | -1; }
  void begin() override { if (pin < 0) return; rx = new IRrecv(pin); rx->enableIRIn(); }
  void loop() override {
    if (!rx || !rx->decode(&res)) return;
    if (!res.repeat && res.decode_type != decode_type_t::UNKNOWN) {
      lastProto = typeToString(res.decode_type);
      lastCode = "0x" + uint64ToString(res.value, 16); lastCode.toUpperCase(); lastCode.replace("0X", "0x");
      Serial.printf("[IR] %s %s\n", lastProto.c_str(), lastCode.c_str());
      emit(lastCode);   // الحدث هو الكود نفسه، فتقدر تعمل أمر لكل زرار في الريموت
    }
    rx->resume();
  }
  void state(JsonObject s) override { s["code"] = lastCode; s["protocol"] = lastProto; }
};

// ---------------------------------------------------------------- إرسال IR (تشغيل تكييف أو تلفزيون)
class IrSendComp : public Component {
  IRsend* tx = nullptr; int pin; String last;
public:
  IrSendComp(JsonObjectConst o) { pin = o["pin"] | -1; }
  void begin() override { if (pin < 0) return; tx = new IRsend(pin); tx->begin(); }
  // الأوامر: "NEC:0x20DF10EF" أو "SAMSUNG:0xE0E040BF" أو "LG:0x..." أو "SONY:0x..." (أو الكود لوحده = NEC)
  bool command(const String& c) override {
    if (!tx) return false;
    String proto = "NEC", code = c; int k = c.indexOf(':');
    if (k > 0) { proto = c.substring(0, k); code = c.substring(k + 1); }
    uint64_t v = strtoull(code.c_str(), nullptr, 16);
    if (!v) return false;
    if (proto == "NEC") tx->sendNEC(v, 32);
    else if (proto == "SAMSUNG") tx->sendSAMSUNG(v, 32);
    else if (proto == "LG") tx->sendLG(v, 28);
    else if (proto == "SONY") tx->sendSony(v, 12, 2);
    else return false;
    last = c; dirty = true;
    return true;
  }
  void state(JsonObject s) override { s["last"] = last; }
  bool controllable() const override { return true; }
};

// ---------------------------------------------------------------- BME280 (حرارة + رطوبة + ضغط)
class Bme280Comp : public NumericSensor {
  Adafruit_BME280 bme; int sda, scl; uint8_t addr; bool ok = false; float t = NAN, h = NAN, p = NAN;
public:
  Bme280Comp(JsonObjectConst o) : NumericSensor(o, 5000) { sda = o["sda"] | DEF_SDA; scl = o["scl"] | DEF_SCL; addr = o["address"] | 0x76; }
  void begin() override { Wire.begin(sda, scl); ok = bme.begin(addr, &Wire); if (!ok) Serial.printf("[BME280] %s not found\n", id.c_str()); }
  void loop() override {
    if (!ok || !due()) return;
    float nt = r1(bme.readTemperature()), nh = r1(bme.readHumidity()), np = r1(bme.readPressure() / 100.0f);
    if (nt != t || nh != h || fabsf(np - p) >= 1 || isnan(p)) { t = nt; h = nh; p = np; dirty = true; }
    check(t);
  }
  void state(JsonObject s) override { if (!isnan(t)) { s["temperature"] = t; s["humidity"] = h; s["pressure"] = p; } if (!ok) s["error"] = true; zoneState(s); }
};

// ---------------------------------------------------------------- عداد كهربا PZEM-004T v3
class PzemComp : public NumericSensor {
  PZEM004Tv30* pz = nullptr; int rx, tx; float v = NAN, a = NAN, w = NAN, kwh = NAN, hz = NAN, pf = NAN;
#if !defined(ESP32)
  SoftwareSerial* ss = nullptr;
#endif
public:
  PzemComp(JsonObjectConst o) : NumericSensor(o, 5000) { rx = o["rx"] | -1; tx = o["tx"] | -1; }
  void begin() override {
    if (rx < 0 || tx < 0) return;
#if defined(ESP32)
    pz = new PZEM004Tv30(Serial2, rx, tx);
#else
    ss = new SoftwareSerial(rx, tx);
    pz = new PZEM004Tv30(*ss);
#endif
  }
  void loop() override {
    if (!pz || !due()) return;
    float nv = pz->voltage();
    if (isnan(nv)) { if (!isnan(v)) { v = NAN; dirty = true; } return; }
    v = r1(nv); a = roundf(pz->current() * 100) / 100; w = r1(pz->power()); kwh = roundf(pz->energy() * 100) / 100; hz = r1(pz->frequency()); pf = roundf(pz->pf() * 100) / 100;
    dirty = true;
    check(w);   // الحدود على الواط: مثلاً تنبيه لو الاستهلاك عدّى 3000W
  }
  bool command(const String& c) override { if (c == "RESET" && pz) { pz->resetEnergy(); return true; } return false; }
  void state(JsonObject s) override {
    if (isnan(v)) { s["error"] = true; return; }
    s["voltage"] = v; s["current"] = a; s["power"] = w; s["energy"] = kwh; s["frequency"] = hz; s["pf"] = pf; zoneState(s);
  }
};

// ---------------------------------------------------------------- حساس تدفق مياه YF-S201
class FlowComp : public NumericSensor {
  int pin; float k; volatile uint32_t pulses = 0; uint32_t lastPulses = 0, lastT = 0; float lpm = 0, liters = 0;
  static void IRAM_ATTR isr(void* arg) { static_cast<FlowComp*>(arg)->pulses++; }
public:
  FlowComp(JsonObjectConst o) : NumericSensor(o, 2000) { pin = o["pin"] | -1; k = o["factor"] | 7.5f; }
  void begin() override { if (pin < 0) return; pinMode(pin, INPUT_PULLUP); attachInterruptArg(digitalPinToInterrupt(pin), isr, this, FALLING); lastT = millis(); }
  void loop() override {
    if (pin < 0 || !due()) return;
    uint32_t p = pulses, dp = p - lastPulses, dt = millis() - lastT; lastPulses = p; lastT = millis();
    if (!dt) return;
    float nl = r1((dp * 1000.0f / dt) / k);   // لتر في الدقيقة
    liters += dp / (k * 60.0f);
    if (nl != lpm) { lpm = nl; dirty = true; }
    check(lpm);
  }
  bool command(const String& c) override { if (c == "RESET") { liters = 0; dirty = true; return true; } return false; }
  void state(JsonObject s) override { s["flow"] = lpm; s["liters"] = roundf(liters * 10) / 10; zoneState(s); }
};

static Component* createExtraComponent(const String& t, JsonObjectConst o) {
  if (t == "ws2812" || t == "rgb" || t == "neopixel") return new LedStrip(o);
  if (t == "servo") return new ServoComp(o);
  if (t == "keypad") return new KeypadComp(o);
  if (t == "ir_rx") return new IrRecvComp(o);
  if (t == "ir_tx") return new IrSendComp(o);
  if (t == "bme280") return new Bme280Comp(o);
  if (t == "pzem") return new PzemComp(o);
  if (t == "flow") return new FlowComp(o);
  return nullptr;
}
