#include "io.h"
#include <Wire.h>

struct Pcf {
  TwoWire* w = nullptr;
  uint8_t addr = 0x20;
  uint8_t out = 0xFF;   // آخر حاجة اتكتبت (1 = طالع HIGH أو مدخل)
  uint8_t in = 0xFF;    // آخر قراءة
  uint32_t readAt = 0;
  bool ok = false;
};
static Pcf pcfs[8];
static int npcf = 0;

static void pcfWrite(Pcf& p) {
  if (!p.w) return;
  p.w->beginTransmission(p.addr);
  p.w->write(p.out);
  p.ok = p.w->endTransmission() == 0;
}

void ioSetup(JsonObjectConst sys) {
  JsonArrayConst list = sys["pcf"];
  if (list.isNull()) return;
  JsonArrayConst buses = sys["i2c"];
  bool started[2] = {false, false};
  for (JsonVariantConst v : list) {
    if (npcf >= 8) break;
    int b = v["b"] | 0;
    if (b < 0 || b > 1) b = 0;
#if defined(ESP32)
    TwoWire* w = b == 1 ? &Wire1 : &Wire;
#else
    TwoWire* w = &Wire;
    b = 0;
#endif
    if (!started[b]) {
      int sda = buses[b][0] | -1, scl = buses[b][1] | -1;
      if (sda >= 0 && scl >= 0) w->begin(sda, scl); else w->begin();
      started[b] = true;
    }
    Pcf& p = pcfs[npcf++];
    p.w = w;
    p.addr = v["a"] | 0x20;
    pcfWrite(p);
    Serial.printf("[IO] PCF8574 0x%02X on bus %d: %s\n", p.addr, b, p.ok ? "ok" : "NOT FOUND");
  }
}

static Pcf* pcfOf(int pin, uint8_t& bit) {
  int i = (pin - 100) / 8;
  bit = (pin - 100) % 8;
  if (i < 0 || i >= npcf) return nullptr;
  return &pcfs[i];
}

void ioMode(int pin, uint8_t mode) {
  if (pin < 0) return;
  if (pin < 100) { pinMode(pin, mode); return; }
  uint8_t bit;
  Pcf* p = pcfOf(pin, bit);
  if (!p) return;
  // في PCF8574 المدخل لازم يكون HIGH عشان يتقري
  if (mode != OUTPUT) { p->out |= (1 << bit); pcfWrite(*p); }
}

void ioWrite(int pin, uint8_t v) {
  if (pin < 0) return;
  if (pin < 100) { digitalWrite(pin, v); return; }
  uint8_t bit;
  Pcf* p = pcfOf(pin, bit);
  if (!p) return;
  uint8_t o = v ? (p->out | (1 << bit)) : (p->out & ~(1 << bit));
  if (o == p->out && p->ok) return;
  p->out = o;
  pcfWrite(*p);
}

int ioRead(int pin) {
  if (pin < 0) return LOW;
  if (pin < 100) return digitalRead(pin);
  uint8_t bit;
  Pcf* p = pcfOf(pin, bit);
  if (!p) return HIGH;
  if (millis() - p->readAt >= 10) {
    p->readAt = millis();
    if (p->w->requestFrom((int)p->addr, 1) == 1) p->in = p->w->read();
  }
  return (p->in >> bit) & 1 ? HIGH : LOW;
}
