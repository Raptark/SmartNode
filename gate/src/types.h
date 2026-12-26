#pragma once
// الأنواع وتعريفات الدوال هنا في ملف لوحده،
// عشان برنامج Arduino يعرفهم قبل ما يرتب الدوال بتاعة DoorKit.ino.
#include <Arduino.h>
#include <ArduinoJson.h>
#include "drproto.h"

struct User { String name; String hash; bool admin; String skey; };   // skey: مفتاح الاختصارات (آيفون، ستيكر NFC، ويدجت)
struct Card { String uid;  String name; bool enabled; };
struct WebSession { String token; String user; unsigned long expires; };
struct LogItem { String when; String text; };
struct PinCode { String code; String name; bool enabled; uint32_t until; bool once; };   // until: كود ضيف بينتهي (0 = دايم)، once: مرة واحدة
struct TgUser  { String id; String name; bool admin; };
struct TgMsg   { String chat; String text; bool kb; };
struct Phone   { String name; String key; bool enabled; };   // موبايل بتطبيق "مفتاح البوابة"
struct Reader  { uint32_t id; String name; String key; unsigned long seen; };   // قارئ بعيد (D1 mini) بيكلم البوردة بـ ESP-NOW

struct Config {
  String wifiSsid, wifiPass;
  String sip, sgw, ssn = "255.255.255.0", sdns;   // IP ثابت (فاضي = الراوتر يدّي IP)
  String apSsid, apPass;
  uint16_t pulseMs = 1000;     // مدة ضغطة الريلاي
  bool relay2Enabled = false;   // ريلاي قناة واحدة: التاني مقفول افتراضياً
  String relay2Label = "الريلاي التاني";
  bool beepOnCard = false;   // فيه بازر متوصل على D0؟ (اختياري، بيتفعّل من الإعدادات)
  // تليجرام: التوكن بيتحط من صفحة الإعدادات (كل جهاز ليه بوت خاص بيه)
  String tgToken;
  bool tgEnabled = false;
  bool tgNotify = true;       // يبعت للأدمنز لما الباب يتفتح أو كارت غريب
  bool tgGuestCodes = true;   // أي حد يبعت كود صح للبوت يفتح الباب
  // MQTT: عشان أبلكيشن بيتي (SmartNode) يشوف البوابة ويفتحها من بره البيت. مقفول افتراضياً
  bool mqttOn = false;
  String mqttHost, mqttUser, mqttPass, mqttPrefix = "smarthome";
  uint16_t mqttPort = 8883;
  bool mqttTls = true;
  bool haOn = true;                       // Home Assistant يشوف البوابة لوحده (MQTT Discovery)
  String ntfyTopic, ntfyServer = "https://ntfy.sh";   // إشعارات ntfy للموبايل
};

// قرارات القارئ (بيستخدمها القارئ اللي على البوردة والقارئ البعيد): 1 = اتفتح، 0 = مرفوض، 2 = اتسجل
int handleUid(const String& uid, bool iso4, const String& via);
int phoneVerify(const byte* ch, const byte* r20, const String& via);
int phoneLearned(const String& key);
// القارئ البعيد و MQTT (في ملفات z_remote.ino و z_mqtt.ino)
void remoteBegin(); void remoteLoop();
void mqttBegin(); void mqttLoop(); void mqttDoor(const char* ev, const String& who);
void extraRoutes();
void ntfyQueue(const String& msg);
void saveExtra(JsonDocument& doc); void loadExtra(JsonDocument& doc);

// دوال ليها قيم افتراضية: بتتعرف هنا بس (من غير ما تتكرر في DoorKit.ino)
void notifyAdmins(const String& t, const String& skipChat = "");
void pulseRelay(int idx, const String& who, const String& skipChat = "");
int  tryCode(const String& c, const String& via, const String& skipChat = "");
void tgQueue(const String& chat, const String& text, bool kb = false);
User* auth(bool needAdmin = false);
void ok(const String& extra = "");
