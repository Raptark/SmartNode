#pragma once
// بروتوكول القارئ البعيد (ESP-NOW) بين البوردة الأساسية وبوردة القارئ (D1 mini).
// الملف ده لازم يبقى هو هو في gate/src و gate_reader/src.
//
// الأمان:
//  - كل رسالة عليها توقيع HMAC-SHA256 (أول 8 بايت) بمفتاح 16 بايت خاص بكل قارئ.
//  - البوردة الأساسية هي اللي بتدّي "رقم مرة واحدة" (nonce) قبل أي كارت أو موبايل،
//    والرسالة لازم تكون موقّعة على الرقم ده، فتسجيل رسالة وإعادتها بعدين مش بيفتح الباب.
//  - مفتاح الموبايل وقت التسجيل بيتبعت متشفّر.
//  - الربط أول مرة: البوردة الأساسية لازم تكون في "وضع ربط القارئ" (دقيقة واحدة من الإعدادات).
#include <Arduino.h>
#include <bearssl/bearssl_hmac.h>

enum : uint8_t {
  DR_PAIR_REQ = 1,  // القارئ ← (من غير توقيع) عايز أترِبط
  DR_PAIR_OK,       // البوردة ← المفتاح (من غير توقيع، في وضع الربط بس)
  DR_PING,          // القارئ ← أنا شغال
  DR_PONG,          // البوردة ← وصلت
  DR_CHAL_REQ,      // القارئ ← محتاج رقم مرة واحدة
  DR_CHAL,          // البوردة ← الرقم + هل تسجيل الموبايلات شغال
  DR_CARD,          // القارئ ← كارت: [iso4][UID كنص]
  DR_PHONE,         // القارئ ← رد الموبايل: ID(4) + HMAC(16)
  DR_PHONE_KEY,     // القارئ ← مفتاح موبايل جديد (متشفّر)
  DR_RESULT         // البوردة ← النتيجة: 1 اتفتح، 0 مرفوض، 2 اتسجل
};

struct __attribute__((packed)) DrPkt {
  char m0 = 'D', m1 = 'R';
  uint8_t type = 0;
  uint32_t rid = 0;        // رقم القارئ (ChipId بتاعه)
  uint8_t nonce[8] = {0};
  uint8_t len = 0;
  uint8_t data[64] = {0};
  uint8_t mac[8] = {0};
};

static inline void drSign(const uint8_t* key16, const DrPkt& p, uint8_t* out8) {
  br_hmac_key_context kc; br_hmac_context hc;
  br_hmac_key_init(&kc, &br_sha256_vtable, key16, 16);
  br_hmac_init(&hc, &kc, 8);
  br_hmac_update(&hc, &p, offsetof(DrPkt, mac));
  br_hmac_out(&hc, out8);
}
static inline bool drCheck(const uint8_t* key16, const DrPkt& p) {
  uint8_t m[8]; drSign(key16, p, m);
  uint8_t d = 0; for (int i = 0; i < 8; i++) d |= m[i] ^ p.mac[i];
  return d == 0;
}
// تشفير مفتاح الموبايل: XOR مع HMAC(المفتاح، "ENC" + nonce)
static inline void drCrypt(const uint8_t* key16, const uint8_t* nonce8, uint8_t* buf, uint8_t n) {
  br_hmac_key_context kc; br_hmac_context hc; uint8_t ks[32];
  br_hmac_key_init(&kc, &br_sha256_vtable, key16, 16);
  br_hmac_init(&hc, &kc, 32);
  br_hmac_update(&hc, "ENC", 3); br_hmac_update(&hc, nonce8, 8);
  br_hmac_out(&hc, ks);
  for (uint8_t i = 0; i < n && i < 32; i++) buf[i] ^= ks[i];
}
static inline String drHex(const uint8_t* b, int n) { String s; char h[3]; for (int i = 0; i < n; i++) { sprintf(h, "%02X", b[i]); s += h; } return s; }
static inline bool drUnhex(const String& s, uint8_t* out, int n) {
  if ((int)s.length() != n * 2) return false;
  for (int i = 0; i < n; i++) out[i] = (uint8_t)strtoul(s.substring(i * 2, i * 2 + 2).c_str(), nullptr, 16);
  return true;
}
