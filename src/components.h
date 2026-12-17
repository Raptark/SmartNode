#pragma once
#include "platform.h"
#include <vector>

class Component;

// بيتنفذ في main.cpp: يبعت الحدث على MQTT ويشغّل الأوامر التلقائية (rules)
void emitEvent(Component* c, const String& ev);

class Component {
public:
  String id, type, name;
  bool dirty = true;              // الحالة اتغيرت ومحتاجة تتبعت
  bool notify = false;            // "notify": true = أحداثه بتوصل إشعار (جرس الباب مثلاً) زي الإنذارات
  virtual ~Component() {}
  virtual void begin() {}
  virtual void loop() {}
  virtual void state(JsonObject s) = 0;
  virtual bool command(const String& cmd) { (void)cmd; return false; }
  virtual bool controllable() const { return false; }
protected:
  void emit(const String& ev) { dirty = true; emitEvent(this, ev); }
};

extern std::vector<Component*> components;
Component* createComponent(JsonObjectConst o, size_t index);
Component* findComponent(const String& id);
void describe(Component* c, JsonObject o, bool withState);
