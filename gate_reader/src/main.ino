/*
  SmartNode Gate Reader - القارئ البعيد
  البوردة : Wemos D1 mini (ESP8266) جنب الباب
  عليها   : قارئ RC522 + بازر (ترانزستور 2N2222A + مقاومة 1k) + زرار ربط (اختياري)
  بتبعت الكروت والموبايلات (مفتاح البوابة NFC) للبوردة الأساسية بـ ESP-NOW،
  من غير سلك بينهم ومن غير ما يحتاجوا راوتر. البوردة الأساسية هي اللي بتقرر وبتفتح.

  التوصيل:
    RC522  SDA->D8  SCK->D5  MOSI->D7  MISO->D6  RST->D3  3.3V->3V3  GND->G
    بازر  : القاعدة بتاعة الترانزستور <- D0 عبر 1k
    زرار الربط (اختياري): بين D2 و G
      - ضغطة قصيرة : يدوّر على البوردة الأساسية تاني
      - ضغطة 5 ثواني: ينسى الربط (عشان تربطه ببوردة تانية)

  الربط أول مرة:
    1) من صفحة البوابة أو أبلكيشن بيتي: الإعدادات ← القارئ البعيد ← "اربط قارئ جديد".
    2) في خلال دقيقة: شغّل بوردة القارئ. هتصفّر 5 صفارات قصيرة لما تترِبط.

  الصفارات:  صفارتين قصار = اتفتح · صفارة طويلة = مرفوض · 5 قصار = اتسجل/اترَبط
             3 طوال = البوردة الأساسية مش بترد
*/
#include <ESP8266WiFi.h>
extern "C" {
#include <user_interface.h>
}
#include <espnow.h>
#include <LittleFS.h>
#include <SPI.h>
#include <MFRC522.h>
#include <MFRC522Extended.h>
#include "drproto.h"

#define PIN_BUZZER  D0
#define PIN_PAIRBTN D2
#define PIN_RFID_SS D8
#define PIN_RFID_RST D3

MFRC522Extended rfid(PIN_RFID_SS, PIN_RFID_RST);
static const uint8_t BCAST[6] = {0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF};
uint8_t key[16];
bool paired = false;
int channel = 1;
uint32_t myId;
unsigned long lastPong = 0, lastPing = 0;
int missed = 0;

// ---------------- البازر (من غير ما يوقف البرنامج) ----------------
uint16_t beepSeq[12]; uint8_t beepN = 0, beepIdx = 0; unsigned long beepNext = 0;
void beep(std::initializer_list<uint16_t> p) { beepN = 0; for (auto v : p) if (beepN < 12) beepSeq[beepN++] = v; beepIdx = 0; beepNext = 0; }
void beepLoop() {
  if (beepIdx >= beepN) { digitalWrite(PIN_BUZZER, LOW); return; }
  if (millis() < beepNext) return;
  digitalWrite(PIN_BUZZER, (beepIdx % 2 == 0) ? HIGH : LOW);
  beepNext = millis() + beepSeq[beepIdx++];
}
void beepResult(int r) {
  if (r == 1) beep({80, 70, 80});
  else if (r == 2) beep({60, 60, 60, 60, 60, 60, 60, 60, 60});
  else if (r == 0) beep({700});
  else beep({300, 150, 300, 150, 300});   // مفيش رد
}

// ---------------- التخزين ----------------
void saveKey() {
  File f = LittleFS.open("/reader.txt", "w");
  if (!f) return;
  f.println(drHex(key, 16)); f.println(channel); f.close();
}
void loadKey() {
  File f = LittleFS.open("/reader.txt", "r");
  if (!f) return;
  String k = f.readStringUntil('\n'); k.trim();
  String c = f.readStringUntil('\n'); c.trim();
  f.close();
  if (drUnhex(k, key, 16)) { paired = true; channel = constrain(c.toInt(), 1, 13); }
}

// ---------------- ESP-NOW ----------------
volatile bool gotPkt = false;
DrPkt inPkt;
void onRecv(uint8_t* mac, uint8_t* data, uint8_t len) {
  if (len != sizeof(DrPkt) || data[0] != 'D' || data[1] != 'R' || gotPkt) return;
  memcpy(&inPkt, data, sizeof(DrPkt));
  gotPkt = true;
}
void setChannel(int ch) {
  channel = ch;
  wifi_set_channel(ch);
  esp_now_del_peer((uint8_t*)BCAST);
  esp_now_add_peer((uint8_t*)BCAST, ESP_NOW_ROLE_COMBO, ch, NULL, 0);
}
void sendPkt(DrPkt& p, bool sign) {
  p.rid = myId;
  if (sign) drSign(key, p, p.mac);
  esp_now_send((uint8_t*)BCAST, (uint8_t*)&p, sizeof(p));
}
void randomNonce(uint8_t* n) { for (int i = 0; i < 8; i += 4) { uint32_t x = RANDOM_REG32; memcpy(n + i, &x, 4); } }

// يستنى رد من نوع معيّن على نفس الـ nonce. بيرجع true لو وصل رد موقّع صح
bool waitFor(uint8_t type, const uint8_t* nonce, DrPkt& out, uint16_t ms) {
  unsigned long t = millis();
  while (millis() - t < ms) {
    if (gotPkt) {
      DrPkt p; memcpy(&p, &inPkt, sizeof(p)); gotPkt = false;
      if (p.rid == myId && p.type == type && (!nonce || !memcmp(p.nonce, nonce, 8)) && drCheck(key, p)) { out = p; return true; }
    }
    delay(2); beepLoop();
  }
  return false;
}

// رقم مرة واحدة من البوردة الأساسية. learn = هل تسجيل الموبايلات شغال
bool challenge(uint8_t* mainNonce, bool& learn) {
  for (int tries = 0; tries < 2; tries++) {
    DrPkt q; q.type = DR_CHAL_REQ; randomNonce(q.nonce); sendPkt(q, true);
    DrPkt a;
    if (waitFor(DR_CHAL, q.nonce, a, 350) && a.len == 9) { memcpy(mainNonce, a.data, 8); learn = a.data[8]; lastPong = millis(); missed = 0; return true; }
  }
  return false;
}
int askResult(DrPkt& p) {
  sendPkt(p, true);
  DrPkt a;
  if (waitFor(DR_RESULT, p.nonce, a, 900) && a.len == 1) return a.data[0];
  return -1;
}

// ---------------- الربط ----------------
void pairLoop() {
  static unsigned long last = 0; static int ch = 1;
  if (millis() - last < 400) return;
  last = millis();
  setChannel(ch);
  DrPkt q; q.type = DR_PAIR_REQ; sendPkt(q, false);
  DrPkt a; unsigned long t = millis();
  while (millis() - t < 250) {
    if (gotPkt) {
      DrPkt p; memcpy(&p, &inPkt, sizeof(p)); gotPkt = false;
      if (p.type == DR_PAIR_OK && p.rid == myId && p.len == 16) {
        memcpy(key, p.data, 16); paired = true; saveKey();
        Serial.printf("Paired on channel %d\n", channel);
        beepResult(2); lastPong = millis(); return;
      }
    }
    delay(2);
  }
  ch = ch % 13 + 1;
}

// لو البوردة الأساسية بطّلت ترد (الراوتر غيّر القناة مثلاً) ندوّر عليها في كل القنوات
void findMain() {
  for (int ch = 1; ch <= 13; ch++) {
    setChannel(ch);
    DrPkt q; q.type = DR_PING; randomNonce(q.nonce); sendPkt(q, true);
    DrPkt a;
    if (waitFor(DR_PONG, q.nonce, a, 120)) { lastPong = millis(); missed = 0; saveKey(); Serial.printf("Main found on channel %d\n", ch); return; }
  }
}
void pingLoop() {
  if (millis() - lastPing < 10000) return;
  lastPing = millis();
  DrPkt q; q.type = DR_PING; randomNonce(q.nonce); sendPkt(q, true);
  DrPkt a;
  if (waitFor(DR_PONG, q.nonce, a, 200)) { lastPong = millis(); missed = 0; }
  else if (++missed >= 3) findMain();
}

// ---------------- الموبايل (نفس بروتوكول DoorKit) ----------------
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
    if ((pcb & 0xF7) == 0xF2) {   // WTX: الموبايل بيقول استنى
      send[0] = 0xF2; send[1] = buf[1] & 0x3F; sl = 2;
      if (rfid.PCD_CalculateCRC(send, sl, send + sl) != MFRC522::STATUS_OK) return false;
      sl += 2; continue;
    }
    if ((pcb & 0xE2) == 0x02 && !(pcb & 0x10)) {
      tclBlock ^= 1;
      byte inf = bl - 3;
      if (inf > rlen) return false;
      memcpy(resp, buf + 1, inf); rlen = inf;
      return true;
    }
    return false;
  }
  return false;
}
bool swOk(const byte* r, byte n) { return n >= 2 && r[n - 2] == 0x90 && r[n - 1] == 0x00; }

// 1 = اتعامل معاه، 0 = مش موبايلنا (يكمل ككارت)، -1 = مردّش
int handlePhone() {
  byte r[48], n = sizeof(r);
  rfid.PCD_WriteRegister(MFRC522::TxModeReg, rfid.PCD_ReadRegister(MFRC522::TxModeReg) & 0x7F);
  rfid.PCD_WriteRegister(MFRC522::RxModeReg, rfid.PCD_ReadRegister(MFRC522::RxModeReg) & 0x7F);
  byte sel[13] = {0x00, 0xA4, 0x04, 0x00, 0x07, 0xF0, 0x44, 0x4F, 0x4F, 0x52, 0x4B, 0x54, 0x00};
  tclBlock = 0;
  if (!apdu(sel, sizeof(sel), r, n)) return -1;
  if (!swOk(r, n) || n < 4 || r[0] != 'D' || r[1] != 'K') return 0;

  uint8_t nonce[8]; bool learn = false;
  if (!challenge(nonce, learn)) { beepResult(-1); return 1; }
  DrPkt p; memcpy(p.nonce, nonce, 8);
  if (learn) {
    byte pair[5] = {0x80, 0x20, 0x00, 0x00, 0x00}; n = sizeof(r);
    if (!apdu(pair, sizeof(pair), r, n) || !swOk(r, n) || n < 10 || n - 2 > 32) { beepResult(0); return 1; }
    p.type = DR_PHONE_KEY; p.len = n - 2; memcpy(p.data, r, p.len);
    drCrypt(key, nonce, p.data, p.len);
  } else {
    byte auth[14] = {0x80, 0x10, 0x00, 0x00, 0x08, 0, 0, 0, 0, 0, 0, 0, 0, 0x00};
    memcpy(auth + 5, nonce, 8);   // التحدي = الرقم اللي البوردة الأساسية اديته
    n = sizeof(r);
    if (!apdu(auth, sizeof(auth), r, n) || !swOk(r, n) || n < 22) { beepResult(0); return 1; }
    p.type = DR_PHONE; p.len = 20; memcpy(p.data, r, 20);
  }
  beepResult(askResult(p));
  return 1;
}

// ---------------- القارئ ----------------
unsigned long lastCheck = 0, lastReinit = 0, lastPhoneAt = 0, lastUidAt = 0;
int phoneRetries = 0;
String lastUid;
void rfidLoop() {
  if (millis() - lastCheck < 60) return;
  lastCheck = millis();
  if (millis() - lastReinit > 60000) { lastReinit = millis(); rfid.PCD_Init(); }
  if (!rfid.PICC_IsNewCardPresent() || !rfid.PICC_ReadCardSerial()) return;
  bool iso4 = rfid.uid.sak & 0x20;
  if (iso4) {
    bool cooling = millis() - lastPhoneAt < 3000;
    int r = cooling ? 1 : handlePhone();
    if (r == -1 && phoneRetries < 2) { phoneRetries++; rfid.PCD_AntennaOff(); delay(60); rfid.PCD_AntennaOn(); return; }
    phoneRetries = 0;
    if (r == 1) { lastPhoneAt = millis(); rfid.TCL_Deselect(&rfid.tag); rfid.PICC_HaltA(); return; }
  }
  String uid;
  for (byte i = 0; i < rfid.uid.size; i++) { char b[3]; sprintf(b, "%02X", rfid.uid.uidByte[i]); uid += b; }
  rfid.PICC_HaltA(); rfid.PCD_StopCrypto1();
  if (uid == lastUid && millis() - lastUidAt < 2500) { lastUidAt = millis(); return; }
  lastUid = uid; lastUidAt = millis();

  uint8_t nonce[8]; bool learn = false;
  if (!challenge(nonce, learn)) { beepResult(-1); return; }
  DrPkt p; p.type = DR_CARD; memcpy(p.nonce, nonce, 8);
  p.data[0] = iso4 ? 1 : 0;
  p.len = 1 + min((int)uid.length(), 20);
  memcpy(p.data + 1, uid.c_str(), p.len - 1);
  beepResult(askResult(p));
}

// ---------------- زرار الربط ----------------
unsigned long btnDown = 0;
void buttonLoop() {
  bool down = digitalRead(PIN_PAIRBTN) == LOW;
  if (down && !btnDown) btnDown = millis();
  if (!down && btnDown) {
    unsigned long held = millis() - btnDown; btnDown = 0;
    if (held > 5000) { LittleFS.remove("/reader.txt"); paired = false; beep({60, 60, 60, 60, 900}); Serial.println("Pairing cleared"); }
    else if (held > 50 && paired) findMain();
  }
}

void setup() {
  pinMode(PIN_BUZZER, OUTPUT); digitalWrite(PIN_BUZZER, LOW);
  pinMode(PIN_PAIRBTN, INPUT_PULLUP);
  Serial.begin(115200); Serial.println("\nSmartNode Gate Reader");
  myId = ESP.getChipId();
  if (!LittleFS.begin()) { LittleFS.format(); LittleFS.begin(); }
  loadKey();
  SPI.begin(); rfid.PCD_Init();
  Serial.print("RC522 version: 0x"); Serial.println(rfid.PCD_ReadRegister(MFRC522::VersionReg), HEX);

  WiFi.persistent(false);
  WiFi.mode(WIFI_STA);
  WiFi.disconnect();
  if (esp_now_init() != 0) { Serial.println("ESP-NOW init failed"); delay(2000); ESP.restart(); }
  esp_now_set_self_role(ESP_NOW_ROLE_COMBO);
  esp_now_register_recv_cb(onRecv);
  setChannel(channel);
  Serial.printf("Reader ID %08X, %s\n", myId, paired ? "paired" : "waiting for pairing");
  if (paired) findMain();
  beep({60, 60, 60});
}

void loop() {
  beepLoop();
  buttonLoop();
  if (!paired) { pairLoop(); return; }
  pingLoop();
  rfidLoop();
}
