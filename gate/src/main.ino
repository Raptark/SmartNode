/*
  SmartNode Gate (DoorKit) - فتح بوابة البيت بالكروت (RFID) والموبايل
  الإضافات على DoorKit: قارئ بعيد بـ ESP-NOW (z_remote.ino) و MQTT لأبلكيشن بيتي (z_mqtt.ino)
  البوردة : NodeMCU / Wemos D1 mini (ESP8266)
  المكونات: RC522 RFID + Relay 1CH Active-LOW (5V) + Buzzer + زرار Reset

  المكتبات المطلوبة (Library Manager):
    - MFRC522  (by GithubCommunity / miguelbalboa)
    - ArduinoJson (by Benoit Blanchon) الإصدار 7
  (تليجرام شغال بمكتبات البوردة نفسها، مش محتاج مكتبة زيادة)
  ESP8266 core 3.x  (Boards Manager: esp8266 by ESP8266 Community)
  Board: "NodeMCU 1.0 (ESP-12E Module)"   Flash Size: "4MB (FS:2MB OTA:~1019KB)"

  التوصيل:
    RC522  SDA->D8  SCK->D5  MOSI->D7  MISO->D6  RST->D3  3.3V->3V3  GND->GND
    Relay  IN->D1  VCC(DC+)->5V  GND(DC-)->GND   (ريلاي قناة واحدة)
           D2 فاضي: ممكن تستخدمه لريلاي تاني بعدين وتشغّله من الإعدادات
    Buzzer عن طريق ترانزستور NPN: القاعدة <- D0 عبر 1k
    زرار Reset: بين D4 و GND
      - ضغطة 5 ثواني  : الأدمن الرئيسي يرجع admin/admin1234 + باسورد نقطة الواي فاي يرجع 12345678
                        (الكروت والأكواد واليوزرات التانيين وواي فاي البيت وتليجرام يفضلوا زي ما هما)
      - ضغطة 10 ثواني : مسح كامل (كروت + أكواد + يوزرات + واي فاي + تليجرام)

  الافتراضي:
    يوزر: admin   باسورد: admin1234
    نقطة الواي فاي: DoorKit-XXXX   باسورد: 12345678   الصفحة: http://192.168.4.1
*/

#include <ESP8266WiFi.h>
#include <ESP8266WebServer.h>
#include <ESP8266mDNS.h>
#include <ESP8266HTTPClient.h>
#include <WiFiClientSecureBearSSL.h>
#include <ArduinoOTA.h>
#include <LittleFS.h>
#include <SPI.h>
#include <MFRC522.h>
#include <MFRC522Extended.h>   // بييجي مع مكتبة MFRC522 نفسها (عشان قراءة الموبايل)
#include <ArduinoJson.h>
#include <bearssl/bearssl_hash.h>
#include <bearssl/bearssl_hmac.h>
#include <time.h>
#include <vector>
#include "webapp.h"
#include "types.h"

// ---------------- الأطراف ----------------
#define PIN_RELAY1   D1
#define PIN_RELAY2   D2
#define PIN_BUZZER   D0
#define PIN_RESETBTN D4
#define PIN_RFID_SS  D8
#define PIN_RFID_RST D3

// الريلاي Active-LOW ومتوصل على 5V. البوردة بتطلّع 3.3V بس، و3.3V مش كفاية تقفل الريلاي.
// الحل (Open-drain): للتشغيل نخلي الطرف OUTPUT LOW، وللإيقاف نخليه INPUT (مفصول)،
// فالموديول يشد الإشارة لفوق لوحده والريلاي يقفل صح.
void relayWrite(int pin, bool on) {
  if (on) { digitalWrite(pin, LOW); pinMode(pin, OUTPUT); }
  else    { pinMode(pin, INPUT); }
}

// ---------------- الافتراضي ----------------
const char* DEF_USER   = "admin";
const char* DEF_PASS   = "admin1234";
const char* DEF_APPASS = "12345678";
const char* FILE_DATA  = "/data.json";
const char* TZ_EGYPT   = "EET-2EEST,M4.5.5/0,M10.5.4/24";

Config cfg;

std::vector<User> users;
std::vector<Card> cards;
std::vector<WebSession> sessions;
std::vector<LogItem> logs;
std::vector<PinCode> codes;
std::vector<TgUser> tgUsers;
std::vector<TgMsg> tgOut;
std::vector<Phone> phones;
bool phoneLearn = false; String phoneLearnName; unsigned long phoneLearnUntil = 0;
String linkCode; bool linkAdmin = false; unsigned long linkUntil = 0;

ESP8266WebServer server(80);
MFRC522Extended rfid(PIN_RFID_SS, PIN_RFID_RST);

unsigned long relayOffAt[2] = {0, 0};
bool relayActive[2] = {false, false};
int failedLogins = 0;
int keyFails = 0;                 // محاولات غلط بمفتاح الاختصارات
unsigned long keyLockUntil = 0;
unsigned long lockoutUntil = 0;
bool learnMode = false;
String learnName;
unsigned long learnUntil = 0;
String lastUid;
unsigned long lastUidAt = 0;

// ---------------- Buzzer (غير معطّل) ----------------
std::vector<uint16_t> beepSeq;   // on, off, on, off ...
size_t beepIdx = 0;
unsigned long beepNext = 0;

void beep(std::initializer_list<uint16_t> pattern) {
  if (!cfg.beepOnCard) { beepSeq.clear(); beepIdx = 0; return; }   // البازر اختياري ومقفول من الإعدادات
  beepSeq.assign(pattern.begin(), pattern.end());
  beepIdx = 0; beepNext = 0;
}
void beepLoop() {
  if (!cfg.beepOnCard) return;   // مفيش بازر: D0 فاضل ومش بيتلمس
  if (beepIdx >= beepSeq.size()) { digitalWrite(PIN_BUZZER, LOW); return; }
  if (millis() < beepNext) return;
  digitalWrite(PIN_BUZZER, (beepIdx % 2 == 0) ? HIGH : LOW);
  beepNext = millis() + beepSeq[beepIdx];
  beepIdx++;
}
void beepOpen()  { beep({80, 70, 80}); }          // صفارتين قصار = فتح
void beepLock()  { beep({250}); }                 // صفارة متوسطة = قفل/ريلاي 2
void beepDeny()  { beep({700}); mqttDoor("DENIED", logs.empty() ? String("") : logs.back().text); }   // صفارة طويلة = مرفوض
void beepLearn() { beep({60, 60, 60, 60, 60}); }  // 3 قصار = اتسجل كارت

// ---------------- أدوات ----------------
String sha256Hex(const String& s) {
  br_sha256_context ctx; uint8_t out[32];
  br_sha256_init(&ctx);
  br_sha256_update(&ctx, s.c_str(), s.length());
  br_sha256_out(&ctx, out);
  char hex[65];
  for (int i = 0; i < 32; i++) sprintf(hex + i * 2, "%02x", out[i]);
  hex[64] = 0;
  return String(hex);
}
String hashPass(const String& user, const String& pass) {
  return sha256Hex(String(ESP.getChipId()) + ":" + user + ":" + pass);
}
String randomToken() {
  String t; for (int i = 0; i < 4; i++) t += String(RANDOM_REG32, HEX);
  return t;
}
String normUid(String s) {
  s.toUpperCase(); String o;
  for (unsigned i = 0; i < s.length(); i++) if (isxdigit(s[i])) o += s[i];
  return o;
}
String nowStr() {
  time_t t = time(nullptr);
  if (t > 1700000000) {
    struct tm* tm = localtime(&t); char b[24];
    strftime(b, sizeof(b), "%Y-%m-%d %H:%M:%S", tm);
    return String(b);
  }
  unsigned long s = millis() / 1000;
  return "+" + String(s / 3600) + "h" + String((s / 60) % 60) + "m";
}
void addLog(const String& text) {
  logs.push_back({nowStr(), text});
  if (logs.size() > 40) logs.erase(logs.begin());
  Serial.println(text);
}

// ---------------- التخزين ----------------
void setDefaultsAdmin() {
  // الأدمن الافتراضي موجود دايماً في أول اللستة
  bool found = false;
  for (auto& u : users) if (u.admin && !found) { found = true; u.name = DEF_USER; u.hash = hashPass(DEF_USER, DEF_PASS); }
  if (!found) users.insert(users.begin(), {DEF_USER, hashPass(DEF_USER, DEF_PASS), true});
  // شيل أي يوزر تاني بنفس الاسم
  for (size_t i = 1; i < users.size();) { if (users[i].name == DEF_USER) users.erase(users.begin() + i); else i++; }
  cfg.apPass = DEF_APPASS;
}

void saveData() {
  JsonDocument doc;
  JsonObject c = doc["cfg"].to<JsonObject>();
  c["ssid"] = cfg.wifiSsid; c["wpass"] = cfg.wifiPass;
  c["sip"] = cfg.sip; c["sgw"] = cfg.sgw; c["ssn"] = cfg.ssn; c["sdns"] = cfg.sdns;
  c["apSsid"] = cfg.apSsid; c["apPass"] = cfg.apPass;
  c["pulse"] = cfg.pulseMs; c["r2"] = cfg.relay2Enabled; c["r2label"] = cfg.relay2Label;
  c["beep"] = cfg.beepOnCard;
  c["tgToken"] = cfg.tgToken; c["tgOn"] = cfg.tgEnabled; c["tgNotify"] = cfg.tgNotify; c["tgGuest"] = cfg.tgGuestCodes;
  JsonArray pa = doc["codes"].to<JsonArray>();
  for (auto& k : codes) { JsonObject o = pa.add<JsonObject>(); o["c"] = k.code; o["n"] = k.name; o["e"] = k.enabled; if (k.until) o["t"] = k.until; if (k.once) o["o"] = true; }
  JsonArray pha = doc["ph"].to<JsonArray>();
  for (auto& f : phones) { JsonObject o = pha.add<JsonObject>(); o["n"] = f.name; o["k"] = f.key; o["e"] = f.enabled; }
  JsonArray ta = doc["tg"].to<JsonArray>();
  for (auto& t : tgUsers) { JsonObject o = ta.add<JsonObject>(); o["i"] = t.id; o["n"] = t.name; o["a"] = t.admin; }
  JsonArray ua = doc["users"].to<JsonArray>();
  for (auto& u : users) { JsonObject o = ua.add<JsonObject>(); o["n"] = u.name; o["h"] = u.hash; o["a"] = u.admin; if (u.skey.length()) o["k"] = u.skey; }
  JsonArray ca = doc["cards"].to<JsonArray>();
  for (auto& k : cards) { JsonObject o = ca.add<JsonObject>(); o["u"] = k.uid; o["n"] = k.name; o["e"] = k.enabled; }
  saveExtra(doc);
  File f = LittleFS.open("/tmp.json", "w");
  if (!f) { Serial.println("save failed"); return; }
  serializeJson(doc, f); f.close();
  LittleFS.remove(FILE_DATA);
  LittleFS.rename("/tmp.json", FILE_DATA);
}

void loadData() {
  cfg.apSsid = "DoorKit-" + String(ESP.getChipId() & 0xFFFF, HEX);
  cfg.apPass = DEF_APPASS;
  users.clear(); cards.clear(); codes.clear(); tgUsers.clear(); phones.clear();
  File f = LittleFS.open(FILE_DATA, "r");
  if (f) {
    JsonDocument doc;
    if (!deserializeJson(doc, f)) {
      JsonObject c = doc["cfg"];
      cfg.wifiSsid = c["ssid"] | ""; cfg.wifiPass = c["wpass"] | "";
      cfg.sip = c["sip"] | ""; cfg.sgw = c["sgw"] | ""; cfg.ssn = c["ssn"] | "255.255.255.0"; cfg.sdns = c["sdns"] | "";
      cfg.apSsid = c["apSsid"] | cfg.apSsid.c_str(); cfg.apPass = c["apPass"] | DEF_APPASS;
      cfg.pulseMs = c["pulse"] | 1000; cfg.relay2Enabled = c["r2"] | false;
      cfg.relay2Label = c["r2label"] | "الريلاي التاني"; cfg.beepOnCard = c["beep"] | false;
      for (JsonObject o : doc["users"].as<JsonArray>()) users.push_back({o["n"] | "", o["h"] | "", o["a"] | false, o["k"] | ""});
      for (JsonObject o : doc["cards"].as<JsonArray>())  cards.push_back({o["u"] | "", o["n"] | "", o["e"] | true});
      cfg.tgToken = c["tgToken"] | ""; cfg.tgEnabled = c["tgOn"] | false;
      cfg.tgNotify = c["tgNotify"] | true; cfg.tgGuestCodes = c["tgGuest"] | true;
      for (JsonObject o : doc["ph"].as<JsonArray>()) phones.push_back({o["n"] | "", o["k"] | "", o["e"] | true});
      for (JsonObject o : doc["codes"].as<JsonArray>()) codes.push_back({o["c"] | "", o["n"] | "", o["e"] | true, o["t"] | (uint32_t)0, o["o"] | false});
      for (JsonObject o : doc["tg"].as<JsonArray>())    tgUsers.push_back({o["i"] | "", o["n"] | "", o["a"] | false});
      loadExtra(doc);
    }
    f.close();
  }
  bool hasAdmin = false; for (auto& u : users) if (u.admin) hasAdmin = true;
  if (!hasAdmin) { setDefaultsAdmin(); saveData(); }
}

// ---------------- الريلاي ----------------
void pulseRelay(int idx, const String& who, const String& skipChat) {
  int pin = idx == 0 ? PIN_RELAY1 : PIN_RELAY2;
  relayWrite(pin, true);
  relayActive[idx] = true;
  relayOffAt[idx] = millis() + cfg.pulseMs;
  if (idx == 0) beepOpen(); else beepLock();
  String msg = (idx == 0 ? String("فتح الباب - ") : cfg.relay2Label + " - ") + who;
  addLog(msg);
  notifyAdmins(String(idx == 0 ? "🔓 " : "🔒 ") + msg, skipChat);
  if (idx == 0) mqttDoor("OPEN", who);
}

// ---------------- أكواد الأرقام ----------------
bool isDigits(const String& s);
// بيضيف كود. mins > 0 = كود ضيف بينتهي بعد المدة دي. بيرجع رسالة الخطأ أو nullptr
const char* addCode(const String& c, String n, uint32_t mins, bool once) {
  if (!isDigits(c) || c.length() < 4 || c.length() > 8) return "الكود أرقام من 4 لـ 8";
  time_t now = time(nullptr);
  if (mins && now < 1700000000) return "ساعة البوابة لسه متظبطتش. وصّلها بالنت وجرّب تاني";
  for (size_t i = 0; i < codes.size();) { if (codes[i].until && now > 1700000000 && codes[i].until < (uint32_t)now) codes.erase(codes.begin() + i); else i++; }
  for (auto& k : codes) if (k.code == c) return "الكود موجود";
  if (codes.size() >= 100) return "الحد الأقصى 100 كود";
  if (!n.length()) n = (mins || once ? String("ضيف ") : String("كود ")) + c;
  codes.push_back({c, n, true, mins ? (uint32_t)now + mins * 60 : 0, once});
  saveData(); addLog("اتضاف كود: " + n);
  return nullptr;
}
bool isDigits(const String& s) { if (!s.length()) return false; for (unsigned i = 0; i < s.length(); i++) if (!isdigit(s[i])) return false; return true; }
int failedCodes = 0; unsigned long codeLockUntil = 0;
// 1 = اتفتح، 0 = غلط، -1 = موقوف مؤقتاً بسبب محاولات كتير
int tryCode(const String& c, const String& via, const String& skipChat) {
  if (millis() < codeLockUntil) return -1;
  for (size_t i = 0; i < codes.size(); i++) if (codes[i].code == c) {
    PinCode p = codes[i];
    if (p.until) {      // كود ضيف: لازم الساعة تبقى مظبوطة عشان نتأكد إنه لسه شغال
      time_t now = time(nullptr);
      if (now < 1700000000) { addLog("كود ضيف والساعة مش مظبوطة: " + p.name); beepDeny(); return 0; }
      if ((uint32_t)now > p.until) { addLog("كود ضيف منتهي: " + p.name + " (" + via + ")"); codes.erase(codes.begin() + i); saveData(); beepDeny(); return 0; }
    }
    if (!p.enabled) { addLog("كود موقوف: " + p.name + " (" + via + ")"); beepDeny(); return 0; }
    if (p.once) { codes.erase(codes.begin() + i); saveData(); }   // مرة واحدة وخلاص
    failedCodes = 0; pulseRelay(0, "كود " + p.name + " (" + via + ")", skipChat); return 1;
  }
  addLog("كود غلط (" + via + ")"); beepDeny();
  if (++failedCodes >= 5) {
    failedCodes = 0; codeLockUntil = millis() + 120000;
    addLog("5 أكواد غلط - قفل الأكواد دقيقتين");
    notifyAdmins("⚠️ 5 محاولات كود غلط (" + via + "). الأكواد اتقفلت دقيقتين.");
  }
  return 0;
}
void relayLoop() {
  for (int i = 0; i < 2; i++)
    if (relayActive[i] && (long)(millis() - relayOffAt[i]) >= 0) {
      relayWrite(i == 0 ? PIN_RELAY1 : PIN_RELAY2, false);
      relayActive[i] = false;
    }
}

// ---------------- موبايل بتطبيق "مفتاح البوابة" (NFC) ----------------
// البروتوكول لازم يطابق DoorHceService.java في الأبلكيشن:
//   SELECT F0444F4F524B54 -> "DK" 01 ;  AUTH (تحدّي 8 بايت) -> ID(4)+HMAC(16) ;  PAIR -> الكود (في وضع التسجيل بس)
const byte DK_AID[7] = {0xF0, 0x44, 0x4F, 0x4F, 0x52, 0x4B, 0x54};
unsigned long lastPhoneAt = 0;
int phoneRetries = 0;

String phoneId(const String& key) { String h = sha256Hex("id:" + key).substring(0, 8); h.toUpperCase(); return h; }

void hmac16(const String& key, const byte* ch, byte* out) {
  br_hmac_key_context kc; br_hmac_context hc;
  br_hmac_key_init(&kc, &br_sha256_vtable, key.c_str(), key.length());
  br_hmac_init(&hc, &kc, 16);
  br_hmac_update(&hc, "DK1", 3);
  br_hmac_update(&hc, ch, 8);
  br_hmac_out(&hc, out);
}

// تبادل أمر مع الموبايل (ISO 14443-4 I-block). مكتوب هنا بدل TCL_Transceive بتاع المكتبة
// عشان يتعامل مع طلب "استنى" (WTX) اللي الموبايل ممكن يبعته لو اتأخر.
byte tclBlock = 0;
bool apdu(const byte* cmd, byte len, byte* resp, byte& rlen) {
  byte send[40], buf[64], bl, sl;
  if (len > 34) return false;
  send[0] = 0x02 | tclBlock; memcpy(send + 1, cmd, len); sl = len + 1;
  if (rfid.PCD_CalculateCRC(send, sl, send + sl) != MFRC522::STATUS_OK) return false;
  sl += 2;
  for (int guard = 0; guard < 8; guard++) {
    bl = sizeof(buf);
    if (rfid.PCD_TransceiveData(send, sl, buf, &bl, nullptr, 0, true) != MFRC522::STATUS_OK || bl < 3) return false;
    byte pcb = buf[0];
    if ((pcb & 0xF7) == 0xF2) {                 // S(WTX): الموبايل بيقول استنى
      send[0] = 0xF2; send[1] = buf[1] & 0x3F; sl = 2;
      if (rfid.PCD_CalculateCRC(send, sl, send + sl) != MFRC522::STATUS_OK) return false;
      sl += 2; continue;
    }
    if ((pcb & 0xE2) == 0x02 && !(pcb & 0x10)) { // I-block من غير تقسيم
      tclBlock ^= 1;
      byte inf = bl - 3;                        // من غير PCB و CRC
      if (inf > rlen) return false;
      memcpy(resp, buf + 1, inf); rlen = inf;
      return true;
    }
    return false;
  }
  return false;
}
bool swOk(const byte* r, byte n) { return n >= 2 && r[n - 2] == 0x90 && r[n - 1] == 0x00; }

// 1 = اتعامل معاه ، 0 = مش موبايلنا (يكمل ككارت عادي) ، -1 = مردّش
int handlePhone() {
  byte r[48], n = sizeof(r);
  // مكتبة MFRC522Extended بتعمل PPS بعد الـSelect وبتشغّل الـCRC في القارئ نفسه.
  // إحنا بنحسب الـCRC بنفسنا، فلازم نقفل الـCRC بتاع القارئ عشان ميتحسبش مرتين.
  rfid.PCD_WriteRegister(MFRC522::TxModeReg, rfid.PCD_ReadRegister(MFRC522::TxModeReg) & 0x7F);
  rfid.PCD_WriteRegister(MFRC522::RxModeReg, rfid.PCD_ReadRegister(MFRC522::RxModeReg) & 0x7F);
  byte sel[13] = {0x00, 0xA4, 0x04, 0x00, 0x07, 0xF0, 0x44, 0x4F, 0x4F, 0x52, 0x4B, 0x54, 0x00};
  tclBlock = 0;
  if (!apdu(sel, sizeof(sel), r, n)) { Serial.println("NFC phone: no answer to SELECT"); return -1; }   // الموبايل مردّش (غالباً لسه بيصحى)
  Serial.printf("NFC phone: SELECT answer %u bytes, SW=%02X%02X\n", n, n >= 2 ? r[n - 2] : 0, n >= 2 ? r[n - 1] : 0);
  if (!swOk(r, n) || n < 4 || r[0] != 'D' || r[1] != 'K') return 0;   // كارت ذكي أو موبايل من غير الأبلكيشن

  if (phoneLearn && millis() < phoneLearnUntil) {
    byte pair[5] = {0x80, 0x20, 0x00, 0x00, 0x00}; n = sizeof(r);
    if (!apdu(pair, sizeof(pair), r, n) || !swOk(r, n) || n < 10) {
      addLog("الموبايل مش في وضع التسجيل. شغّله من الأبلكيشن وقرّبه تاني"); beepDeny(); return 1;
    }
    String key; for (byte i = 0; i < n - 2; i++) key += (char)r[i];
    phoneLearned(key);
    return 1;
  }

  byte ch[8];
  for (int i = 0; i < 8; i += 4) { uint32_t x = RANDOM_REG32; memcpy(ch + i, &x, 4); }
  byte auth[14] = {0x80, 0x10, 0x00, 0x00, 0x08, 0, 0, 0, 0, 0, 0, 0, 0, 0x00};
  memcpy(auth + 5, ch, 8);
  n = sizeof(r);
  if (!apdu(auth, sizeof(auth), r, n) || !swOk(r, n) || n < 22) { addLog("موبايل: القراءة فشلت، قرّبه تاني"); beepDeny(); return 1; }
  phoneVerify(ch, r, "");
  return 1;
}

// تسجيل موبايل جديد (من القارئ اللي على البوردة أو البعيد). 2 = اتسجل، 0 = لأ
int phoneLearned(const String& key) {
  phoneLearn = false;
  if (key.length() < 8 || key.length() > 32) { addLog("مفتاح موبايل غلط"); beepDeny(); return 0; }
  for (auto& f : phones) if (f.key == key) { addLog("الموبايل متسجل بالفعل: " + f.name); beepDeny(); return 0; }
  String nm = phoneLearnName.length() ? phoneLearnName : String("موبايل ") + phoneId(key);
  phones.push_back({nm, key, true}); saveData(); beepLearn();
  addLog("اتسجل موبايل NFC: " + nm + " (" + phoneId(key) + ")");
  return 2;
}

// رد الموبايل على التحدي: ID(4) + HMAC(16). 1 = اتفتح، 0 = مرفوض
int phoneVerify(const byte* ch, const byte* r, const String& via) {
  for (auto& f : phones) {
    byte m[16]; hmac16(f.key, ch, m);
    byte diff = 0; for (int i = 0; i < 16; i++) diff |= m[i] ^ r[4 + i];
    if (!diff) {
      if (f.enabled) { pulseRelay(0, "موبايل " + f.name + via); return 1; }
      addLog("موبايل موقوف: " + f.name + via); beepDeny(); return 0;
    }
  }
  char id[9]; sprintf(id, "%02X%02X%02X%02X", r[0], r[1], r[2], r[3]);
  addLog("موبايل مش متسجل (ID " + String(id) + ")" + via);
  notifyAdmins("⚠️ موبايل مش متسجل اتقرّب (ID " + String(id) + ")" + via);
  beepDeny();
  return 0;
}

// ---------------- RFID ----------------
unsigned long lastRfidCheck = 0, lastRfidReinit = 0;
void rfidLoop() {
  if (millis() - lastRfidCheck < 60) return;
  lastRfidCheck = millis();
  // إعادة تهيئة كل دقيقة لو الموديول هنج
  if (millis() - lastRfidReinit > 60000) { lastRfidReinit = millis(); rfid.PCD_Init(); }
  if (!rfid.PICC_IsNewCardPresent() || !rfid.PICC_ReadCardSerial()) return;
  bool iso4 = rfid.uid.sak & 0x20;   // موبايل أو كارت ذكي
  if (iso4) {
    bool cooling = millis() - lastPhoneAt < 3000;
    int r = cooling ? 1 : handlePhone();
    if (r == -1 && phoneRetries < 2) {
      // أول مرة الأبلكيشن بياخد وقت يصحى: نطفي مجال القارئ لحظة والموبايل يتقرا تاني
      phoneRetries++; rfid.PCD_AntennaOff(); delay(60); rfid.PCD_AntennaOn(); return;
    }
    phoneRetries = 0;
    if (r == 1) { lastPhoneAt = millis(); rfid.TCL_Deselect(&rfid.tag); rfid.PICC_HaltA(); return; }
  }
  String uid;
  for (byte i = 0; i < rfid.uid.size; i++) { char b[3]; sprintf(b, "%02X", rfid.uid.uidByte[i]); uid += b; }
  rfid.PICC_HaltA(); rfid.PCD_StopCrypto1();
  if (uid == lastUid && millis() - lastUidAt < 2500) { lastUidAt = millis(); return; }   // نفس الكارت لسه قريب
  lastUid = uid; lastUidAt = millis();
  handleUid(uid, iso4, "");
}

// قرار الكارت (القارئ اللي على البوردة والقارئ البعيد). 1 = اتفتح، 0 = مرفوض، 2 = اتسجل
int handleUid(const String& uid, bool iso4, const String& via) {
  lastUid = uid; lastUidAt = millis();
  if (learnMode && millis() < learnUntil) {
    learnMode = false;
    for (auto& k : cards) if (k.uid == uid) { addLog("الكارت موجود بالفعل: " + uid); beepDeny(); return 0; }
    cards.push_back({uid, learnName.length() ? learnName : uid, true});
    saveData(); beepLearn(); addLog("اتضاف كارت: " + uid + " (" + learnName + ")" + via);
    return 2;
  }
  for (auto& k : cards) if (k.uid == uid) {
    if (k.enabled) { pulseRelay(0, "كارت " + k.name + via); return 1; }
    addLog("كارت موقوف: " + k.name + via); beepDeny(); return 0;
  }
  if (iso4) { addLog("جهاز NFC مش متعرف (موبايل من غير الأبلكيشن؟)" + via); beepDeny(); return 0; }
  addLog("كارت مش مسجل: " + uid + via);
  notifyAdmins("⚠️ كارت مش مسجل اتقرّب: " + uid + via + "\nلو عايز تضيفه: /addcard " + uid + " الاسم");
  beepDeny();
  return 0;
}

// ---------------- زرار Reset ----------------
unsigned long btnDownAt = 0; int btnStage = 0;
void factoryReset(bool full) {
  if (full) { LittleFS.remove(FILE_DATA); users.clear(); cards.clear(); codes.clear(); tgUsers.clear(); phones.clear();
              cfg.wifiSsid = ""; cfg.wifiPass = ""; cfg.pulseMs = 1000;
              cfg.tgToken = ""; cfg.tgEnabled = false; }
  setDefaultsAdmin(); saveData(); sessions.clear();
  addLog(full ? "مسح كامل بزرار الريسيت" : "رجوع الأدمن ونقطة الواي فاي للافتراضي");
  beep({1000, 200, 1000});
  unsigned long t = millis(); while (millis() - t < 2300) { beepLoop(); delay(5); }
  ESP.restart();
}
void buttonLoop() {
  bool down = digitalRead(PIN_RESETBTN) == LOW;
  if (down) {
    if (!btnDownAt) { btnDownAt = millis(); btnStage = 0; }
    unsigned long held = millis() - btnDownAt;
    if (held > 5000 && btnStage == 0)  { btnStage = 1; beep({150}); }
    if (held > 10000 && btnStage == 1) { btnStage = 2; beep({150, 100, 150}); }
  } else if (btnDownAt) {
    btnDownAt = 0;
    if (btnStage == 1) factoryReset(false);
    else if (btnStage == 2) factoryReset(true);
  }
}

// ---------------- بوت تليجرام ----------------
// مفيش توكن ثابت في الكود: كل جهاز بياخد توكن البوت بتاعه من صفحة الإعدادات.
BearSSL::WiFiClientSecure tgClient;
bool tgClientReady = false, tgSynced = false;
long tgOffset = 0; unsigned long tgLastPoll = 0; int tgFails = 0;
String tgBotName;

void tgQueue(const String& chat, const String& text, bool kb) { if (tgOut.size() < 12) tgOut.push_back({chat, text, kb}); }
void notifyAdmins(const String& t, const String& skipChat) {
  ntfyQueue(t);   // إشعار ntfy للموبايل (لو متظبط)
  if (!cfg.tgEnabled || !cfg.tgNotify) return;
  for (auto& u : tgUsers) if (u.admin && u.id != skipChat) tgQueue(u.id, t);
}
TgUser* tgFind(const String& id) { for (auto& u : tgUsers) if (u.id == id) return &u; return nullptr; }

String tgPost(const String& method, const String& body) {
  if (!tgClientReady) {
    tgClient.setInsecure();
    // رسائل TLS صغيرة = ميموري أقل (لو السيرفر بيدعم)
    if (tgClient.probeMaxFragmentLength("api.telegram.org", 443, 1024)) tgClient.setBufferSizes(1024, 1024);
    tgClient.setTimeout(7000);
    tgClientReady = true;
  }
  HTTPClient http;
  http.setReuse(true); http.setTimeout(7000);
  if (!http.begin(tgClient, "https://api.telegram.org/bot" + cfg.tgToken + "/" + method)) { tgFails++; return ""; }
  http.addHeader("Content-Type", "application/json");
  int code = http.POST(body);
  String r = (code == 200) ? http.getString() : "";
  http.end();
  if (code == 200) tgFails = 0; else { tgFails++; Serial.printf("Telegram %s -> %d\n", method.c_str(), code); }
  return r;
}

void tgSend(const TgMsg& m) {
  JsonDocument d;
  d["chat_id"] = serialized(m.chat);
  d["text"] = m.text;
  if (m.kb) {
    JsonObject rm = d["reply_markup"].to<JsonObject>();
    JsonArray k = rm["keyboard"].to<JsonArray>();
    JsonArray r1 = k.add<JsonArray>(); r1.add("🔓 افتح الباب");
    if (cfg.relay2Enabled) r1.add("🔒 " + cfg.relay2Label);
    JsonArray r2 = k.add<JsonArray>(); r2.add("📊 الحالة");
    rm["resize_keyboard"] = true; rm["is_persistent"] = true;
  }
  String b; serializeJson(d, b);
  tgPost("sendMessage", b);
}

// يتأكد من التوكن ويرجع اسم البوت
String tgCheckToken() {
  tgClientReady = false; tgClient.stop();
  String r = tgPost("getMe", "{}");
  if (!r.length()) return "";
  JsonDocument d; if (deserializeJson(d, r)) return "";
  tgBotName = d["result"]["username"] | "";
  return tgBotName;
}

String helpText(bool admin) {
  String h = "الأوامر:\n/open فتح الباب\n";
  if (cfg.relay2Enabled) h += "/open2 " + cfg.relay2Label + "\n";
  h += "/status الحالة\n";
  if (admin) h += "\nللأدمن:\n/log آخر 10 أحداث\n/cards الكروت\n/learn الاسم ← قرّب الكارت خلال 30 ثانية\n/addcard UID الاسم\n/delcard UID\n/codes الأكواد\n/addcode 1234 الاسم\n/delcode 1234\n/notify on أو off";
  return h;
}

void tgHandle(const String& chat, const String& name, String text) {
  text.trim();
  String cmd = text, arg;
  int sp = text.indexOf(' ');
  if (sp > 0) { cmd = text.substring(0, sp); arg = text.substring(sp + 1); arg.trim(); }
  int at = cmd.indexOf('@'); if (at > 0) cmd = cmd.substring(0, at);
  cmd.toLowerCase();
  TgUser* u = tgFind(chat);

  if (cmd == "/link") {
    if (u) { tgQueue(chat, "إنت مربوط بالفعل ✅", true); return; }
    if (linkCode.length() && millis() < linkUntil && arg == linkCode) {
      tgUsers.push_back({chat, name, linkAdmin}); linkCode = ""; saveData();
      addLog("اتربط تليجرام: " + name + (linkAdmin ? " (أدمن)" : ""));
      tgQueue(chat, "✅ اتربطت" + String(linkAdmin ? " كأدمن" : "") + ".\n" + helpText(linkAdmin), true);
    } else {
      addLog("كود ربط غلط من تليجرام: " + name);
      tgQueue(chat, "❌ كود الربط غلط أو انتهى. اعمل كود جديد من التطبيق.");
    }
    return;
  }

  if (!u) {   // مش مربوط: يا كود ضيف يا رسالة ترحيب
    if (cfg.tgGuestCodes && isDigits(text) && text.length() >= 4 && text.length() <= 8) {
      int r = tryCode(text, "تليجرام " + name);
      tgQueue(chat, r == 1 ? "✅ الباب اتفتح" : r == -1 ? "⏳ محاولات كتير، استنى دقيقتين" : "❌ الكود غلط");
      return;
    }
    tgQueue(chat, "أهلاً " + name + " 👋\n" + String(cfg.tgGuestCodes ? "لو معاك كود الباب ابعته هنا كرقم.\n" : "") +
                  "للربط: صاحب الجهاز يعمل كود ربط من التطبيق، وإنت تبعت:\n/link الكود");
    return;
  }

  if (cmd == "/open" || text == "🔓 افتح الباب") { pulseRelay(0, "تليجرام " + u->name, chat); tgQueue(chat, "✅ الباب اتفتح", true); return; }
  if (cmd == "/open2" || text == "🔒 " + cfg.relay2Label) {
    if (!cfg.relay2Enabled) { tgQueue(chat, "الريلاي التاني مقفول", true); return; }
    pulseRelay(1, "تليجرام " + u->name, chat); tgQueue(chat, "✅ تم", true); return;
  }
  if (cmd == "/status" || text == "📊 الحالة") {
    tgQueue(chat, "📊 الجهاز شغال\nالوقت: " + nowStr() + "\nواي فاي: " + cfg.wifiSsid + " (" + String(WiFi.RSSI()) + " dBm)\nIP: " +
            WiFi.localIP().toString() + "\nكروت: " + String(cards.size()) + " • أكواد: " + String(codes.size()), true);
    return;
  }
  if (!u->admin) { tgQueue(chat, helpText(false), true); return; }

  if (cmd == "/log") {
    String t = "📝 آخر الأحداث:\n"; int n = 0;
    for (int i = logs.size() - 1; i >= 0 && n < 10; i--, n++) t += logs[i].when + " — " + logs[i].text + "\n";
    tgQueue(chat, t, true); return;
  }
  if (cmd == "/cards") {
    String t = "💳 الكروت (" + String(cards.size()) + "):\n";
    for (auto& k : cards) t += String(k.enabled ? "• " : "⛔ ") + k.name + " — " + k.uid + "\n";
    tgQueue(chat, t, true); return;
  }
  if (cmd == "/learn") {
    learnName = arg; learnMode = true; learnUntil = millis() + 30000; beep({60});
    tgQueue(chat, "📡 قرّب الكارت من القارئ خلال 30 ثانية", true); return;
  }
  if (cmd == "/addcard") {
    int s2 = arg.indexOf(' ');
    String uid = normUid(s2 > 0 ? arg.substring(0, s2) : arg), nm = s2 > 0 ? arg.substring(s2 + 1) : uid;
    if (uid.length() < 8 || uid.length() > 20) { tgQueue(chat, "اكتب: /addcard A1B2C3D4 الاسم", true); return; }
    for (auto& k : cards) if (k.uid == uid) { tgQueue(chat, "الكارت موجود", true); return; }
    cards.push_back({uid, nm, true}); saveData(); addLog("اتضاف كارت (تليجرام): " + nm);
    tgQueue(chat, "✅ اتضاف الكارت " + nm, true); return;
  }
  if (cmd == "/delcard") {
    String uid = normUid(arg);
    for (size_t i = 0; i < cards.size(); i++) if (cards[i].uid == uid) {
      addLog("اتمسح كارت (تليجرام): " + cards[i].name); cards.erase(cards.begin() + i); saveData();
      tgQueue(chat, "🗑️ اتمسح", true); return;
    }
    tgQueue(chat, "مش لاقي الكارت ده", true); return;
  }
  if (cmd == "/codes") {
    String t = "🔢 الأكواد (" + String(codes.size()) + "):\n";
    for (auto& k : codes) t += String(k.enabled ? "• " : "⛔ ") + k.name + " — " + k.code + "\n";
    tgQueue(chat, t, true); return;
  }
  if (cmd == "/addcode") {
    int s2 = arg.indexOf(' ');
    String c = s2 > 0 ? arg.substring(0, s2) : arg, nm = s2 > 0 ? arg.substring(s2 + 1) : String("كود ") + c;
    if (!isDigits(c) || c.length() < 4 || c.length() > 8) { tgQueue(chat, "الكود أرقام من 4 لـ 8. مثال: /addcode 4821 الضيوف", true); return; }
    for (auto& k : codes) if (k.code == c) { tgQueue(chat, "الكود موجود", true); return; }
    codes.push_back({c, nm, true}); saveData(); addLog("اتضاف كود (تليجرام): " + nm);
    tgQueue(chat, "✅ اتضاف الكود " + nm, true); return;
  }
  if (cmd == "/delcode") {
    for (size_t i = 0; i < codes.size(); i++) if (codes[i].code == arg) {
      addLog("اتمسح كود (تليجرام): " + codes[i].name); codes.erase(codes.begin() + i); saveData();
      tgQueue(chat, "🗑️ اتمسح", true); return;
    }
    tgQueue(chat, "مش لاقي الكود ده", true); return;
  }
  if (cmd == "/notify") {
    cfg.tgNotify = (arg != "off"); saveData();
    tgQueue(chat, cfg.tgNotify ? "🔔 الإشعارات شغالة" : "🔕 الإشعارات اتقفلت", true); return;
  }
  tgQueue(chat, helpText(true), true);
}

void tgLoop() {
  if (!cfg.tgEnabled || cfg.tgToken.length() < 20 || WiFi.status() != WL_CONNECTED) return;
  if (!tgOut.empty()) { TgMsg m = tgOut.front(); tgOut.erase(tgOut.begin()); tgSend(m); return; }
  unsigned long gap = tgFails > 3 ? 30000 : 3000;
  if (millis() - tgLastPoll < gap) return;
  tgLastPoll = millis();

  JsonDocument q;
  q["offset"] = tgSynced ? tgOffset : -1;   // أول مرة: نتجاهل الرسايل القديمة (عشان /open قديم ميفتحش الباب بعد ريستارت)
  q["timeout"] = 0; q["limit"] = 3;
  q["allowed_updates"][0] = "message";
  String b; serializeJson(q, b);
  String r = tgPost("getUpdates", b);
  if (!r.length()) return;

  JsonDocument filter;
  filter["result"][0]["update_id"] = true;
  filter["result"][0]["message"]["text"] = true;
  filter["result"][0]["message"]["chat"]["id"] = true;
  filter["result"][0]["message"]["from"]["first_name"] = true;
  JsonDocument d;
  if (deserializeJson(d, r, DeserializationOption::Filter(filter))) return;
  for (JsonObject u : d["result"].as<JsonArray>()) {
    tgOffset = u["update_id"].as<long>() + 1;
    if (!tgSynced) continue;
    String chat; serializeJson(u["message"]["chat"]["id"], chat);
    String text = u["message"]["text"] | "";
    String name = u["message"]["from"]["first_name"] | "";
    if (chat.length() && chat != "null" && text.length()) tgHandle(chat, name, text);
  }
  tgSynced = true;
}

// ---------------- الويب ----------------
User* findUser(const String& n) { for (auto& u : users) if (u.name == n) return &u; return nullptr; }

// صاحب مفتاح الاختصارات. بعد 5 محاولات غلط الفتح بالمفاتيح بيقفل دقيقة
User* keyUser(const String& k) {
  if (millis() < keyLockUntil) { server.send(429, "application/json", "{\"err\":\"محاولات كتير، استنى دقيقة\"}"); return nullptr; }
  if (k.length() >= 16) for (auto& u : users) if (u.skey.length() && u.skey == k) { keyFails = 0; return &u; }
  if (++keyFails >= 5) { keyLockUntil = millis() + 60000; keyFails = 0; addLog("5 محاولات بمفتاح غلط"); }
  delay(300);
  server.send(401, "application/json", "{\"err\":\"المفتاح غلط\"}");
  return nullptr;
}

User* auth(bool needAdmin) {
  String k = server.header("X-Key");
  if (!k.length() && server.uri() != "/open") k = server.arg("key");
  if (k.length()) {
    User* u = keyUser(k);
    if (!u) return nullptr;
    if (needAdmin && !u->admin) { server.send(403, "application/json", "{\"err\":\"للأدمن بس\"}"); return nullptr; }
    return u;
  }
  String t = server.header("X-Token");
  for (size_t i = 0; i < sessions.size(); i++) {
    if ((long)(millis() - sessions[i].expires) > 0) { sessions.erase(sessions.begin() + i); i--; continue; }
    if (sessions[i].token == t) {
      User* u = findUser(sessions[i].user);
      if (!u) break;
      if (needAdmin && !u->admin) { server.send(403, "application/json", "{\"err\":\"للأدمن بس\"}"); return nullptr; }
      return u;
    }
  }
  server.send(401, "application/json", "{\"err\":\"سجّل دخول تاني\"}");
  return nullptr;
}
bool body(JsonDocument& d) {
  if (deserializeJson(d, server.arg("plain"))) { server.send(400, "application/json", "{\"err\":\"بيانات غلط\"}"); return false; }
  return true;
}
void ok(const String& extra) { server.send(200, "application/json", "{\"ok\":true" + extra + "}"); }
void err(const String& m) { server.send(400, "application/json", "{\"err\":\"" + m + "\"}"); }
void sendDoc(JsonDocument& d) { String s; serializeJson(d, s); server.send(200, "application/json", s); }

void setupRoutes() {
  server.collectHeaders("X-Token", "X-Key");

  server.on("/", HTTP_GET, [] { server.send_P(200, "text/html; charset=utf-8", WEBAPP_HTML); });
  server.on("/manifest.json", HTTP_GET, [] { server.send_P(200, "application/manifest+json", WEBAPP_MANIFEST); });
  server.on("/icon.svg", HTTP_GET, [] { server.send_P(200, "image/svg+xml", WEBAPP_ICON); });

  server.on("/api/login", HTTP_POST, [] {
    if (millis() < lockoutUntil) { err("محاولات كتير، استنى دقيقة"); return; }
    JsonDocument d; if (!body(d)) return;
    String n = d["u"] | "", p = d["p"] | "";
    User* u = findUser(n);
    if (!u || u->hash != hashPass(n, p)) {
      if (++failedLogins >= 5) { lockoutUntil = millis() + 60000; failedLogins = 0; addLog("5 محاولات دخول غلط"); }
      delay(400); err("اليوزر أو الباسورد غلط"); return;
    }
    failedLogins = 0;
    if (sessions.size() >= 8) sessions.erase(sessions.begin());
    WebSession s{randomToken(), n, millis() + 7UL * 24 * 3600 * 1000};
    sessions.push_back(s);
    JsonDocument r; r["ok"] = true; r["token"] = s.token; r["admin"] = u->admin; r["user"] = n;
    sendDoc(r);
  });

  server.on("/api/logout", HTTP_POST, [] {
    String t = server.header("X-Token");
    for (size_t i = 0; i < sessions.size(); i++) if (sessions[i].token == t) { sessions.erase(sessions.begin() + i); break; }
    ok();
  });

  server.on("/api/status", HTTP_GET, [] {
    User* u = auth(); if (!u) return;
    JsonDocument d;
    d["user"] = u->name; d["admin"] = u->admin;
    d["wifi"] = WiFi.status() == WL_CONNECTED; d["ssid"] = cfg.wifiSsid;
    d["ip"] = WiFi.localIP().toString(); d["rssi"] = WiFi.RSSI();
    d["apSsid"] = cfg.apSsid; d["apIp"] = WiFi.softAPIP().toString();
    d["uptime"] = millis() / 1000; d["cards"] = cards.size(); d["codes"] = codes.size(); d["phones"] = phones.size(); d["time"] = nowStr();
    d["r2"] = cfg.relay2Enabled; d["r2label"] = cfg.relay2Label;
    d["learn"] = learnMode && millis() < learnUntil; d["lastUid"] = lastUid;
    d["heap"] = ESP.getFreeHeap();
    sendDoc(d);
  });

  server.on("/api/open", HTTP_POST, [] {
    // بالـ token بعد تسجيل الدخول، أو بمفتاح الاختصارات في Header اسمه X-Key (خطوة واحدة)
    String k = server.header("X-Key");
    User* u = k.length() ? keyUser(k) : auth();
    if (!u) return;
    JsonDocument d; if (server.arg("plain").length() && !body(d)) return;
    int r = d["relay"] | 1;
    if (r == 2 && !cfg.relay2Enabled) { err("الريلاي التاني مقفول من الإعدادات"); return; }
    pulseRelay(r == 2 ? 1 : 0, "موبايل " + u->name);
    ok();
  });

  // فتح بلينك: http://IP/open?key=... (ستيكر NFC، ويدجت، اختصار)
  server.on("/open", HTTP_GET, [] {
    User* u = keyUser(server.arg("key"));
    if (!u) return;
    int r = server.arg("relay").toInt() == 2 && cfg.relay2Enabled ? 1 : 0;
    pulseRelay(r, "اختصار " + u->name);
    server.send(200, "text/html; charset=utf-8", F("<meta name=viewport content='width=device-width'><body style='font:24px sans-serif;text-align:center;padding-top:30vh;background:#0e1520;color:#4ee39a'>&#10004; اتفتح</body>"));
  });
  // مفتاح الاختصارات بتاعي: بيتعمل أول مرة تطلبه، و new=1 يعمل واحد جديد ويلغي القديم
  // نفس مفتاح الاختصارات بأسماء DoorKit (أبلكيشن DoorKey وأبلكيشن بيتي)
  server.on("/api/apikey", HTTP_GET, [] {
    User* u = auth(); if (!u) return;
    if (!u->skey.length()) { u->skey = randomToken() + randomToken().substring(0, 8); saveData(); }
    JsonDocument r; r["key"] = u->skey; sendDoc(r);
  });
  server.on("/api/apikey/new", HTTP_POST, [] {
    User* u = auth(); if (!u) return;
    u->skey = randomToken() + randomToken().substring(0, 8); saveData(); addLog("مفتاح اختصارات جديد: " + u->name);
    JsonDocument r; r["key"] = u->skey; sendDoc(r);
  });
  server.on("/api/skey", HTTP_POST, [] {
    User* u = auth(); if (!u) return;
    JsonDocument d; if (server.arg("plain").length() && !body(d)) return;
    if (!u->skey.length() || (d["new"] | false)) {
      u->skey = randomToken() + randomToken().substring(0, 8);
      saveData(); addLog("مفتاح اختصارات جديد: " + u->name);
    }
    JsonDocument r; r["ok"] = true; r["key"] = u->skey;
    r["url"] = "http://" + (WiFi.status() == WL_CONNECTED ? WiFi.localIP() : WiFi.softAPIP()).toString() + "/open?key=" + u->skey;
    sendDoc(r);
  });

  // ---- الكروت ----
  server.on("/api/cards", HTTP_GET, [] {
    if (!auth()) return;
    JsonDocument d; JsonArray a = d.to<JsonArray>();
    for (auto& k : cards) { JsonObject o = a.add<JsonObject>(); o["uid"] = k.uid; o["name"] = k.name; o["en"] = k.enabled; }
    sendDoc(d);
  });
  server.on("/api/cards/add", HTTP_POST, [] {
    if (!auth(true)) return;
    JsonDocument d; if (!body(d)) return;
    String uid = normUid(d["uid"] | ""), name = d["name"] | "";
    if (uid.length() < 8 || uid.length() > 20) { err("رقم الكارت لازم 8 لـ 20 حرف hex"); return; }
    for (auto& k : cards) if (k.uid == uid) { err("الكارت موجود"); return; }
    if (cards.size() >= 200) { err("وصلت للحد الأقصى 200 كارت"); return; }
    cards.push_back({uid, name.length() ? name : uid, true}); saveData();
    addLog("اتضاف كارت يدوي: " + uid); ok();
  });
  server.on("/api/cards/learn", HTTP_POST, [] {
    if (!auth(true)) return;
    JsonDocument d; if (!body(d)) return;
    learnName = d["name"] | ""; learnMode = true; learnUntil = millis() + 30000; phoneLearn = false;
    beep({60}); ok();
  });
  server.on("/api/cards/update", HTTP_POST, [] {
    if (!auth(true)) return;
    JsonDocument d; if (!body(d)) return;
    String uid = normUid(d["uid"] | "");
    for (size_t i = 0; i < cards.size(); i++) if (cards[i].uid == uid) {
      if (d["del"] | false) { addLog("اتمسح كارت: " + cards[i].name); cards.erase(cards.begin() + i); }
      else { if (d["name"].is<const char*>()) cards[i].name = d["name"].as<String>();
             if (d["en"].is<bool>()) cards[i].enabled = d["en"]; }
      saveData(); ok(); return;
    }
    err("الكارت مش موجود");
  });

  // ---- اليوزرات ----
  server.on("/api/users", HTTP_GET, [] {
    if (!auth(true)) return;
    JsonDocument d; JsonArray a = d.to<JsonArray>();
    for (auto& u : users) { JsonObject o = a.add<JsonObject>(); o["name"] = u.name; o["admin"] = u.admin; }
    sendDoc(d);
  });
  server.on("/api/users/add", HTTP_POST, [] {
    if (!auth(true)) return;
    JsonDocument d; if (!body(d)) return;
    String n = d["u"] | "", p = d["p"] | "";
    n.trim();
    if (n.length() < 3 || p.length() < 6) { err("اليوزر 3 حروف والباسورد 6 على الأقل"); return; }
    if (findUser(n)) { err("اليوزر موجود"); return; }
    if (users.size() >= 20) { err("الحد الأقصى 20 يوزر"); return; }
    users.push_back({n, hashPass(n, p), (bool)(d["admin"] | false)}); saveData();
    addLog("اتضاف يوزر: " + n); ok();
  });
  server.on("/api/users/del", HTTP_POST, [] {
    User* me = auth(true); if (!me) return;
    JsonDocument d; if (!body(d)) return;
    String n = d["u"] | "";
    if (n == me->name) { err("مينفعش تمسح نفسك"); return; }
    int admins = 0; for (auto& u : users) if (u.admin) admins++;
    for (size_t i = 0; i < users.size(); i++) if (users[i].name == n) {
      if (users[i].admin && admins <= 1) { err("لازم يفضل أدمن واحد على الأقل"); return; }
      users.erase(users.begin() + i); saveData(); addLog("اتمسح يوزر: " + n); ok(); return;
    }
    err("مش موجود");
  });
  // تغيير اليوزر/الباسورد بتاعي
  server.on("/api/me", HTTP_POST, [] {
    User* me = auth(); if (!me) return;
    JsonDocument d; if (!body(d)) return;
    String oldP = d["old"] | "", newU = d["newUser"] | "", newP = d["newPass"] | "";
    newU.trim();
    if (me->hash != hashPass(me->name, oldP)) { err("الباسورد الحالي غلط"); return; }
    if (!newU.length()) newU = me->name;
    if (!newP.length()) newP = oldP;
    if (newU.length() < 3 || newP.length() < 6) { err("اليوزر 3 حروف والباسورد 6 على الأقل"); return; }
    if (newU != me->name && findUser(newU)) { err("الاسم ده مستخدم"); return; }
    String oldName = me->name;
    me->name = newU; me->hash = hashPass(newU, newP);
    for (auto& s : sessions) if (s.user == oldName) s.user = newU;
    saveData(); addLog("غيّر بياناته: " + newU); ok();
  });

  // ---- الإعدادات ----
  server.on("/api/settings", HTTP_GET, [] {
    if (!auth(true)) return;
    JsonDocument d;
    d["ssid"] = cfg.wifiSsid; d["apSsid"] = cfg.apSsid; d["pulse"] = cfg.pulseMs;
    d["sip"] = cfg.sip; d["sgw"] = cfg.sgw; d["ssn"] = cfg.ssn; d["sdns"] = cfg.sdns;
    d["r2"] = cfg.relay2Enabled; d["r2label"] = cfg.relay2Label; d["beep"] = cfg.beepOnCard;
    sendDoc(d);
  });
  server.on("/api/settings", HTTP_POST, [] {
    if (!auth(true)) return;
    JsonDocument d; if (!body(d)) return;
    bool wifiChanged = false;
    if (d["ssid"].is<const char*>()) { String s = d["ssid"].as<String>(); if (s != cfg.wifiSsid) wifiChanged = true; cfg.wifiSsid = s; }
    if (d["wpass"].is<const char*>() && String((const char*)d["wpass"]).length()) { cfg.wifiPass = d["wpass"].as<String>(); wifiChanged = true; }
    if (d["sip"].is<const char*>()) {   // IP ثابت
      String ip = d["sip"].as<String>(), gw = d["sgw"] | "", sn = d["ssn"] | "255.255.255.0", dn = d["sdns"] | "";
      ip.trim(); gw.trim(); sn.trim(); dn.trim();
      IPAddress t;
      if (ip.length() && (!t.fromString(ip) || !t.fromString(gw) || !t.fromString(sn) || (dn.length() && !t.fromString(dn)))) { err("الـ IP أو الـ Gateway مكتوب غلط"); return; }
      if (ip != cfg.sip || gw != cfg.sgw || sn != cfg.ssn || dn != cfg.sdns) wifiChanged = true;
      cfg.sip = ip; cfg.sgw = gw; cfg.ssn = sn.length() ? sn : String("255.255.255.0"); cfg.sdns = dn;
    }
    if (d["apPass"].is<const char*>() && String((const char*)d["apPass"]).length()) {
      String p = d["apPass"].as<String>();
      if (p.length() < 8) { err("باسورد نقطة الواي فاي 8 حروف على الأقل"); return; }
      cfg.apPass = p;
    }
    if (d["beep"].is<bool>()) {
      cfg.beepOnCard = d["beep"];
      if (!cfg.beepOnCard) { beepSeq.clear(); beepIdx = 0; digitalWrite(PIN_BUZZER, LOW); }
      else beep({80, 70, 80});   // صفارة تجربة لما تفعّله
    }
    if (d["pulse"].is<int>()) cfg.pulseMs = constrain((int)d["pulse"], 200, 10000);
    if (d["r2"].is<bool>()) cfg.relay2Enabled = d["r2"];
    if (d["r2label"].is<const char*>()) cfg.relay2Label = d["r2label"].as<String>();
    saveData(); addLog("اتغيرت الإعدادات");
    ok(wifiChanged ? ",\"reboot\":true" : "");
    if (wifiChanged) { delay(300); ESP.restart(); }
  });
  server.on("/api/scan", HTTP_GET, [] {
    if (!auth(true)) return;
    int n = WiFi.scanNetworks();
    JsonDocument d; JsonArray a = d.to<JsonArray>();
    for (int i = 0; i < n; i++) { JsonObject o = a.add<JsonObject>(); o["ssid"] = WiFi.SSID(i); o["rssi"] = WiFi.RSSI(i); }
    WiFi.scanDelete(); sendDoc(d);
  });
  server.on("/api/log", HTTP_GET, [] {
    if (!auth()) return;
    JsonDocument d; JsonArray a = d.to<JsonArray>();
    for (int i = logs.size() - 1; i >= 0; i--) { JsonObject o = a.add<JsonObject>(); o["t"] = logs[i].when; o["m"] = logs[i].text; }
    sendDoc(d);
  });
  server.on("/api/reboot", HTTP_POST, [] { if (!auth(true)) return; ok(); delay(300); ESP.restart(); });


  // ---- أكواد الأرقام ----
  // مفتوحة من غير تسجيل دخول: للضيف اللي معاه كود بس
  server.on("/api/code", HTTP_POST, [] {
    JsonDocument d; if (!body(d)) return;
    String c = d["code"] | "";
    if (!isDigits(c)) { err("الكود أرقام بس"); return; }
    int r = tryCode(c, "صفحة الموبايل");
    if (r == 1) ok(); else if (r == -1) err("محاولات كتير، استنى دقيقتين"); else { delay(400); err("الكود غلط"); }
  });
  server.on("/api/codes", HTTP_GET, [] {
    if (!auth(true)) return;
    JsonDocument d; JsonArray a = d.to<JsonArray>();
    for (auto& k : codes) { JsonObject o = a.add<JsonObject>(); o["code"] = k.code; o["name"] = k.name; o["en"] = k.enabled; if (k.until) o["until"] = k.until; if (k.once) o["once"] = true; }
    sendDoc(d);
  });
  server.on("/api/codes/add", HTTP_POST, [] {
    if (!auth(true)) return;
    JsonDocument d; if (!body(d)) return;
    String c = d["code"] | "", n = d["name"] | "";
    if (!isDigits(c) || c.length() < 4 || c.length() > 8) { err("الكود أرقام من 4 لـ 8"); return; }
    const char* e = addCode(c, n, d["mins"] | 0, d["once"] | false);
    if (e) err(e); else ok();
  });
  server.on("/api/codes/update", HTTP_POST, [] {
    if (!auth(true)) return;
    JsonDocument d; if (!body(d)) return;
    String c = d["code"] | "";
    for (size_t i = 0; i < codes.size(); i++) if (codes[i].code == c) {
      if (d["del"] | false) { addLog("اتمسح كود: " + codes[i].name); codes.erase(codes.begin() + i); }
      else if (d["en"].is<bool>()) codes[i].enabled = d["en"];
      saveData(); ok(); return;
    }
    err("الكود مش موجود");
  });

  // ---- موبايلات NFC ----
  server.on("/api/phones", HTTP_GET, [] {
    if (!auth(true)) return;
    JsonDocument d; JsonArray a = d["list"].to<JsonArray>();
    for (auto& f : phones) { JsonObject o = a.add<JsonObject>(); o["id"] = phoneId(f.key); o["name"] = f.name; o["en"] = f.enabled; }
    d["learn"] = phoneLearn && millis() < phoneLearnUntil;
    sendDoc(d);
  });
  server.on("/api/phones/learn", HTTP_POST, [] {
    if (!auth(true)) return;
    JsonDocument d; if (!body(d)) return;
    phoneLearnName = d["name"] | ""; phoneLearn = true; phoneLearnUntil = millis() + 60000;
    learnMode = false; beep({60}); ok();
  });
  server.on("/api/phones/add", HTTP_POST, [] {
    if (!auth(true)) return;
    JsonDocument d; if (!body(d)) return;
    String k = d["key"] | "", n = d["name"] | "";
    k.trim();
    bool good = k.length() >= 8 && k.length() <= 32;
    for (unsigned i = 0; i < k.length(); i++) if (!isalnum(k[i]) && k[i] != '-' && k[i] != '_') good = false;
    if (!good) { err("الكود 8 لـ 32 حرف إنجليزي أو رقم"); return; }
    for (auto& f : phones) if (f.key == k) { err("الموبايل ده متسجل"); return; }
    if (phones.size() >= 30) { err("الحد الأقصى 30 موبايل"); return; }
    phones.push_back({n.length() ? n : String("موبايل ") + phoneId(k), k, true}); saveData();
    addLog("اتضاف موبايل NFC يدوي: " + phoneId(k)); ok();
  });
  // أي يوزر مسجّل دخول يقدر يسجّل مفتاح موبايله هو (من أبلكيشن Flutter)
  server.on("/api/phones/self", HTTP_POST, [] {
    User* me = auth(); if (!me) return;
    JsonDocument d; if (!body(d)) return;
    String k = d["key"] | "";
    k.trim();
    bool good = k.length() >= 8 && k.length() <= 32;
    for (unsigned i = 0; i < k.length(); i++) if (!isalnum(k[i]) && k[i] != '-' && k[i] != '_') good = false;
    if (!good) { err("كود الموبايل مش صالح"); return; }
    for (auto& f : phones) if (f.key == k) { err("الموبايل ده متسجل بالفعل"); return; }
    if (phones.size() >= 30) { err("الحد الأقصى 30 موبايل"); return; }
    phones.push_back({String("موبايل ") + me->name + " (" + phoneId(k) + ")", k, true}); saveData();
    addLog("سجّل موبايله NFC: " + me->name); ok();
  });
  server.on("/api/phones/update", HTTP_POST, [] {
    if (!auth(true)) return;
    JsonDocument d; if (!body(d)) return;
    String id = d["id"] | "";
    for (size_t i = 0; i < phones.size(); i++) if (phoneId(phones[i].key) == id) {
      if (d["del"] | false) { addLog("اتمسح موبايل NFC: " + phones[i].name); phones.erase(phones.begin() + i); }
      else if (d["en"].is<bool>()) phones[i].enabled = d["en"];
      saveData(); ok(); return;
    }
    err("مش موجود");
  });

  // ---- تليجرام ----
  server.on("/api/tg", HTTP_GET, [] {
    if (!auth(true)) return;
    JsonDocument d;
    d["enabled"] = cfg.tgEnabled; d["hasToken"] = cfg.tgToken.length() > 20;
    d["notify"] = cfg.tgNotify; d["guest"] = cfg.tgGuestCodes; d["bot"] = tgBotName;
    d["online"] = cfg.tgEnabled && tgFails == 0 && tgSynced;
    bool lc = linkCode.length() && millis() < linkUntil;
    d["link"] = lc ? linkCode : ""; d["linkAdmin"] = linkAdmin;
    d["linkLeft"] = lc ? (linkUntil - millis()) / 1000 : 0;
    JsonArray a = d["users"].to<JsonArray>();
    for (auto& u : tgUsers) { JsonObject o = a.add<JsonObject>(); o["id"] = u.id; o["name"] = u.name; o["admin"] = u.admin; }
    sendDoc(d);
  });
  server.on("/api/tg", HTTP_POST, [] {
    if (!auth(true)) return;
    JsonDocument d; if (!body(d)) return;
    String tok = d["token"] | "";
    tok.trim();
    if (tok.length()) {
      if (tok.indexOf(':') < 5) { err("التوكن شكله غلط. انسخه كامل من BotFather"); return; }
      cfg.tgToken = tok; tgSynced = false; tgOffset = 0;
    }
    if (d["enabled"].is<bool>()) cfg.tgEnabled = d["enabled"];
    if (d["notify"].is<bool>()) cfg.tgNotify = d["notify"];
    if (d["guest"].is<bool>()) cfg.tgGuestCodes = d["guest"];
    if (d["removeToken"] | false) { cfg.tgToken = ""; cfg.tgEnabled = false; tgUsers.clear(); tgBotName = ""; }
    saveData(); addLog("اتغيرت إعدادات تليجرام");
    String bot;
    if (cfg.tgEnabled && cfg.tgToken.length()) {
      if (WiFi.status() != WL_CONNECTED) { ok(",\"warn\":\"اتحفظ، بس البوت محتاج واي فاي البيت يكون متصل\""); return; }
      bot = tgCheckToken();
      if (!bot.length()) { err("التوكن مش شغال. اتأكد إنك نسخته صح"); return; }
    }
    ok(",\"bot\":\"" + bot + "\"");
  });
  server.on("/api/tg/link", HTTP_POST, [] {
    if (!auth(true)) return;
    JsonDocument d; if (!body(d)) return;
    linkAdmin = d["admin"] | false;
    linkCode = String(100000 + (RANDOM_REG32 % 900000));
    linkUntil = millis() + 600000;   // 10 دقايق
    ok(",\"code\":\"" + linkCode + "\"");
  });
  server.on("/api/tg/del", HTTP_POST, [] {
    if (!auth(true)) return;
    JsonDocument d; if (!body(d)) return;
    String id = d["id"] | "";
    for (size_t i = 0; i < tgUsers.size(); i++) if (tgUsers[i].id == id) {
      addLog("اتشال ربط تليجرام: " + tgUsers[i].name); tgUsers.erase(tgUsers.begin() + i); saveData(); ok(); return;
    }
    err("مش موجود");
  });

  server.onNotFound([] { server.sendHeader("Location", "/"); server.send(302, "text/plain", ""); });
}

// ---------------- Setup / Loop ----------------
// IP ثابت لو متكتب، وإلا الراوتر يدّي IP لوحده
void applyStaticIp() {
  IPAddress ip, gw, sn, dn;
  if (!cfg.sip.length() || !ip.fromString(cfg.sip) || !gw.fromString(cfg.sgw) || !sn.fromString(cfg.ssn)) return;
  if (!dn.fromString(cfg.sdns)) dn = gw;
  if (WiFi.config(ip, gw, sn, dn)) Serial.printf("static IP %s\n", cfg.sip.c_str());
}

void setup() {
  // الريلاي يتقفل قبل أي حاجة
  relayWrite(PIN_RELAY1, false);
  relayWrite(PIN_RELAY2, false);
  pinMode(PIN_BUZZER, OUTPUT); digitalWrite(PIN_BUZZER, LOW);
  pinMode(PIN_RESETBTN, INPUT_PULLUP);

  Serial.begin(115200); Serial.println("\nDoorKit start");
  if (!LittleFS.begin()) { LittleFS.format(); LittleFS.begin(); }
  loadData();

  SPI.begin(); rfid.PCD_Init();
  Serial.print("RC522 version: 0x"); Serial.println(rfid.PCD_ReadRegister(MFRC522::VersionReg), HEX);

  WiFi.persistent(false);
  WiFi.mode(WIFI_AP_STA);
  WiFi.hostname("doorkit");
  WiFi.softAP(cfg.apSsid.c_str(), cfg.apPass.c_str());
  applyStaticIp();
  if (cfg.wifiSsid.length()) WiFi.begin(cfg.wifiSsid.c_str(), cfg.wifiPass.c_str());
  configTime(TZ_EGYPT, "pool.ntp.org", "time.google.com");

  MDNS.begin("doorkit");
  ArduinoOTA.setHostname("doorkit");
  ArduinoOTA.setPassword(cfg.apPass.c_str());   // باسورد التحديث = باسورد نقطة الواي فاي
  ArduinoOTA.begin();

  setupRoutes();
  extraRoutes();
  server.begin();
  remoteBegin();
  mqttBegin();
  MDNS.addService("http", "tcp", 80);
  addLog("الجهاز اشتغل");
  beep({60, 60, 60});
}

// لما الواي فاي بتاع البيت مش موجود والموبايل داخل على نقطة البوردة،
// نوقف محاولات الاتصال عشان النقطة متفصلش، ونرجع نحاول كل 3 دقايق.
bool wasConnected = false, staPaused = false;
unsigned long lastStaTry = 0;
void wifiLoop() {
  if (!cfg.wifiSsid.length()) return;
  bool c = WiFi.status() == WL_CONNECTED;
  if (c) { staPaused = false; return; }
  if (!staPaused && WiFi.softAPgetStationNum() > 0 && millis() - lastStaTry > 20000) {
    WiFi.disconnect(); staPaused = true;
  }
  if (staPaused && millis() - lastStaTry > 180000) {
    lastStaTry = millis(); staPaused = false;
    WiFi.begin(cfg.wifiSsid.c_str(), cfg.wifiPass.c_str());
  }
}

void loop() {
  wifiLoop();
  server.handleClient();
  MDNS.update();
  ArduinoOTA.handle();
  rfidLoop();
  relayLoop();
  beepLoop();
  buttonLoop();
  tgLoop();
  remoteLoop();
  mqttLoop();
  if (learnMode && millis() > learnUntil) learnMode = false;
  if (phoneLearn && millis() > phoneLearnUntil) phoneLearn = false;
  bool c = WiFi.status() == WL_CONNECTED;
  if (c != wasConnected) { wasConnected = c; addLog(c ? "اتصل بالواي فاي: " + WiFi.localIP().toString() : "الواي فاي فصل"); }
}
