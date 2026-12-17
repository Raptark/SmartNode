// ---------------- القارئ البعيد (ESP-NOW) ----------------
// بوردة D1 mini جنب الباب عليها القارئ والبازر، وبتبعت للبوردة دي من غير أسلاك ومن غير راوتر.
#include <espnow.h>
#include "drproto.h"

std::vector<Reader> readers;
bool readerPair = false; String readerPairName; unsigned long readerPairUntil = 0;
static const uint8_t BCAST[6] = {0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF};
static volatile uint8_t rxHead = 0, rxTail = 0;
static DrPkt rxq[6];
static int nowChannel = -1;
struct Pending { uint32_t rid; uint8_t nonce[8]; unsigned long at; bool used; };
static std::vector<Pending> pend;

Reader* findReader(uint32_t id) { for (auto& r : readers) if (r.id == id) return &r; return nullptr; }

static void onDrRecv(uint8_t* mac, uint8_t* data, uint8_t len) {
  if (len != sizeof(DrPkt) || data[0] != 'D' || data[1] != 'R') return;
  uint8_t n = (rxHead + 1) % 6;
  if (n == rxTail) return;   // الطابور مليان
  memcpy((void*)&rxq[rxHead], data, sizeof(DrPkt));
  rxHead = n;
}

static void drSend(DrPkt& p, const Reader* r) {
  if (r) { uint8_t k[16]; drUnhex(r->key, k, 16); drSign(k, p, p.mac); }
  esp_now_send((uint8_t*)BCAST, (uint8_t*)&p, sizeof(p));
}

void remoteBegin() {
  if (esp_now_init() != 0) { Serial.println("ESP-NOW init failed"); return; }
  esp_now_set_self_role(ESP_NOW_ROLE_COMBO);
  esp_now_register_recv_cb(onDrRecv);
  nowChannel = WiFi.channel();
  esp_now_add_peer((uint8_t*)BCAST, ESP_NOW_ROLE_COMBO, nowChannel, NULL, 0);
}

static void result(const Reader* r, const uint8_t* nonce, int code) {
  DrPkt o; o.type = DR_RESULT; o.rid = r->id; memcpy(o.nonce, nonce, 8); o.len = 1; o.data[0] = (uint8_t)code;
  drSend(o, r);
}

// بيشيك إن الـ nonce ده البوردة اديته للقارئ ده من أقل من 3 ثواني، وبيلغيه (مرة واحدة بس)
static bool takeNonce(uint32_t rid, const uint8_t* nonce) {
  for (auto& p : pend) if (!p.used && p.rid == rid && millis() - p.at < 3000 && !memcmp(p.nonce, nonce, 8)) { p.used = true; return true; }
  return false;
}

static void handlePkt(DrPkt& p) {
  if (p.type == DR_PAIR_REQ) {
    if (!readerPair || millis() > readerPairUntil) return;
    readerPair = false;
    Reader* old = findReader(p.rid);
    uint8_t k[16]; for (int i = 0; i < 16; i += 4) { uint32_t x = RANDOM_REG32; memcpy(k + i, &x, 4); }
    String nm = readerPairName.length() ? readerPairName : "قارئ " + String(p.rid, HEX);
    if (old) { old->key = drHex(k, 16); old->name = nm; } else readers.push_back({p.rid, nm, drHex(k, 16), millis()});
    saveData();
    DrPkt o; o.type = DR_PAIR_OK; o.rid = p.rid; o.len = 16; memcpy(o.data, k, 16);
    for (int i = 0; i < 3; i++) { drSend(o, nullptr); delay(20); }   // من غير توقيع: القارئ لسه معندوش المفتاح
    addLog("اتربط قارئ بعيد: " + nm); beepLearn();
    return;
  }
  Reader* r = findReader(p.rid);
  if (!r) return;
  uint8_t k[16]; if (!drUnhex(r->key, k, 16) || !drCheck(k, p)) return;   // توقيع غلط: نتجاهلها
  r->seen = millis();
  String via = " (" + r->name + ")";
  switch (p.type) {
    case DR_PING: { DrPkt o; o.type = DR_PONG; o.rid = r->id; memcpy(o.nonce, p.nonce, 8); drSend(o, r); break; }
    case DR_CHAL_REQ: {
      Pending pn; pn.rid = r->id; pn.at = millis(); pn.used = false;
      for (int i = 0; i < 8; i += 4) { uint32_t x = RANDOM_REG32; memcpy(pn.nonce + i, &x, 4); }
      if (pend.size() >= 6) pend.erase(pend.begin());
      pend.push_back(pn);
      DrPkt o; o.type = DR_CHAL; o.rid = r->id; memcpy(o.nonce, p.nonce, 8);   // بيرجّع رقم القارئ عشان يعرف إن ده الرد
      o.len = 9; memcpy(o.data, pn.nonce, 8); o.data[8] = (phoneLearn && millis() < phoneLearnUntil) ? 1 : 0;
      drSend(o, r);
      break;
    }
    case DR_CARD: {
      if (!takeNonce(r->id, p.nonce) || p.len < 2 || p.len > 21) return;
      String uid; for (uint8_t i = 1; i < p.len; i++) uid += (char)p.data[i];
      uid = normUid(uid);
      result(r, p.nonce, handleUid(uid, p.data[0] != 0, via));
      break;
    }
    case DR_PHONE: {
      if (!takeNonce(r->id, p.nonce) || p.len != 20) return;
      result(r, p.nonce, phoneVerify(p.nonce, p.data, via));
      break;
    }
    case DR_PHONE_KEY: {
      if (!takeNonce(r->id, p.nonce) || p.len < 8 || p.len > 32) return;
      if (!(phoneLearn && millis() < phoneLearnUntil)) { result(r, p.nonce, 0); return; }
      uint8_t buf[32]; memcpy(buf, p.data, p.len); drCrypt(k, p.nonce, buf, p.len);
      String key; for (uint8_t i = 0; i < p.len; i++) key += (char)buf[i];
      result(r, p.nonce, phoneLearned(key));
      break;
    }
  }
}

void remoteLoop() {
  // البوردة بتغيّر القناة لما تتصل براوتر البيت، فنحدّث قناة ESP-NOW
  if (nowChannel != WiFi.channel()) {
    nowChannel = WiFi.channel();
    esp_now_del_peer((uint8_t*)BCAST);
    esp_now_add_peer((uint8_t*)BCAST, ESP_NOW_ROLE_COMBO, nowChannel, NULL, 0);
  }
  while (rxTail != rxHead) {
    DrPkt p; memcpy(&p, (const void*)&rxq[rxTail], sizeof(p));
    rxTail = (rxTail + 1) % 6;
    handlePkt(p);
  }
  if (readerPair && millis() > readerPairUntil) readerPair = false;
}

void saveExtra(JsonDocument& doc) {
  JsonObject c = doc["cfg"];
  c["mqOn"] = cfg.mqttOn; c["mqHost"] = cfg.mqttHost; c["mqPort"] = cfg.mqttPort; c["mqTls"] = cfg.mqttTls;
  c["mqUser"] = cfg.mqttUser; c["mqPass"] = cfg.mqttPass; c["mqPre"] = cfg.mqttPrefix;
  c["haOn"] = cfg.haOn; c["nfT"] = cfg.ntfyTopic; c["nfS"] = cfg.ntfyServer;
  JsonArray ra = doc["rd"].to<JsonArray>();
  for (auto& r : readers) { JsonObject o = ra.add<JsonObject>(); o["i"] = r.id; o["n"] = r.name; o["k"] = r.key; }
}
void loadExtra(JsonDocument& doc) {
  JsonObject c = doc["cfg"];
  cfg.mqttOn = c["mqOn"] | false; cfg.mqttHost = c["mqHost"] | ""; cfg.mqttPort = c["mqPort"] | 8883; cfg.mqttTls = c["mqTls"] | true;
  cfg.mqttUser = c["mqUser"] | ""; cfg.mqttPass = c["mqPass"] | ""; cfg.mqttPrefix = c["mqPre"] | "smarthome";
  cfg.haOn = c["haOn"] | true; cfg.ntfyTopic = c["nfT"] | ""; cfg.ntfyServer = c["nfS"] | "https://ntfy.sh";
  readers.clear();
  for (JsonObject o : doc["rd"].as<JsonArray>()) readers.push_back({o["i"] | 0u, o["n"] | "", o["k"] | "", 0});
}
