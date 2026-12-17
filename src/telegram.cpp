// بوت تليجرام: /status و /on و /off و /toggle و /open و /all_on و /all_off ، وتنبيهات الإنذارات
#include "telegram.h"
#include "config.h"
#include "components.h"
#include <UniversalTelegramBot.h>
#if defined(ESP32)
  #include <WiFiClientSecure.h>
  static WiFiClientSecure tgClient;
#else
  static BearSSL::WiFiClientSecure tgClient;
#endif

static UniversalTelegramBot* bot = nullptr;
static std::vector<String> chats;
static bool alertsAll = false;
static uint32_t lastPoll = 0;

static bool isAlarm(const String& t, const String& ev) {
  if (t == "gas" || t == "smoke") return ev == "HIGH" || ev == "ON";
  if (t == "flame" || t == "water" || t == "vibration") return ev == "ON";
  if (t == "rfid" || t == "rc522" || t == "keypad") return ev == "DENIED";
  return false;
}

bool isAlert(Component* c, const String& ev) {
  if (isAlarm(c->type, ev)) return true;
  return c->notify && (ev == "PRESS" || ev == "DOUBLE" || ev == "LONG" || ev == "ON" || ev == "HIGH" || ev == "LOW");
}

static String evText(const String& t, const String& ev) {
  if (t == "gas") return ev == "HIGH" ? "تسريب غاز!" : ev == "NORMAL" ? "الغاز رجع طبيعي" : ev;
  if (t == "water") return ev == "ON" ? "تسريب مياه!" : "المياه نشفت";
  if (t == "smoke") return ev == "OFF" ? "الدخان راح" : "في دخان!";
  if (t == "flame") return ev == "ON" ? "في نار!" : "النار انطفت";
  if (t == "door" || t == "reed") return ev == "ON" ? "الباب اتفتح" : "الباب اتقفل";
  if (t == "pir" || t == "motion") return ev == "ON" ? "في حركة" : "الحركة وقفت";
  if (t == "vibration") return ev == "ON" ? "في خبط أو اهتزاز!" : "الاهتزاز وقف";
  if (t == "rain") return ev == "HIGH" ? "بتمطر!" : ev == "NORMAL" ? "المطر وقف" : ev;
  if (t == "button" || t == "switch") return ev == "PRESS" ? "اتضغط" : ev == "LONG" ? "ضغطة طويلة" : ev == "DOUBLE" ? "ضغطتين" : ev;
  if (ev == "GRANTED") return "دخول مسموح";
  if (ev == "DENIED") return "محاولة دخول مرفوضة!";
  if (ev == "ON") return "اشتغل";
  if (ev == "OFF") return "اتقفل";
  return ev;
}

static String stateText(Component* c) {
  JsonDocument d; JsonObject s = d.to<JsonObject>(); c->state(s);
  if (s["error"] == true) return "خطأ في القراءة";
  String out;
  if (!s["temperature"].isNull()) { out = String(s["temperature"].as<float>(), 1) + "°C"; if (!s["humidity"].isNull()) out += " · " + String(s["humidity"].as<float>(), 0) + "%"; return out; }
  if (!s["power"].isNull()) return String(s["power"].as<float>(), 0) + "W · " + String(s["voltage"].as<float>(), 0) + "V · " + String(s["energy"].as<float>(), 2) + "kWh";
  if (!s["distance"].isNull()) return String(s["distance"].as<float>(), 0) + " سم";
  if (!s["flow"].isNull()) return String(s["flow"].as<float>(), 1) + " لتر/دقيقة";
  if (!s["lux"].isNull()) return String(s["lux"].as<float>(), 0) + " lux";
  if (!s["value"].isNull()) return String(s["value"].as<float>(), 0) + "%" + (s["zone"] == "HIGH" ? " (عالي)" : "");
  if (!s["brightness"].isNull()) return s["state"] == "ON" ? String(s["brightness"].as<int>()) + "%" : String("مقفول");
  if (!s["angle"].isNull()) return String(s["angle"].as<int>()) + "°";
  const char* st = s["state"] | "--";
  if (!strcmp(st, "ON")) return "شغال ✅";
  if (!strcmp(st, "OFF")) return "مقفول ⭕";
  return st;
}

static Component* findTarget(String q) {
  q.trim(); q.toLowerCase();
  for (auto c : components) { String id = c->id; id.toLowerCase(); if (id == q) return c; }
  for (auto c : components) { String n = c->name; n.toLowerCase(); if (n == q) return c; }
  return nullptr;
}

static String keyboard() {
  JsonDocument d; JsonArray rows = d.to<JsonArray>();
  JsonArray top = rows.add<JsonArray>(); top.add("/status");
  bool hasLock = false;
  for (auto c : components) if (c->id.startsWith("lock") || c->id.startsWith("door") || c->id.startsWith("gate")) hasLock = true;
  if (hasLock) top.add("/open");
  JsonArray row;
  int n = 0;
  for (auto c : components) {
    if (!c->controllable()) continue;
    if (n % 2 == 0) row = rows.add<JsonArray>();
    row.add("/toggle " + c->id); n++;
  }
  String out; serializeJson(d, out); return out;
}

static void reply(const String& chat, const String& text, bool withKeyboard = false) {
  if (withKeyboard) bot->sendMessageWithReplyKeyboard(chat, text, "", keyboard(), true);
  else bot->sendMessage(chat, text, "");
}

static void handle(const String& chat, String text) {
  text.trim();
  bool ok = false; for (auto& c : chats) if (c == chat) ok = true;
  if (!ok) {
    reply(chat, "أهلاً 👋\nالـ Chat ID بتاعك: " + chat + "\nحطه في صفحة الجهاز ← الإعدادات ← تليجرام ← المسموحين، عشان تقدر تتحكم.");
    return;
  }
  int sp = text.indexOf(' ');
  String cmd = sp > 0 ? text.substring(0, sp) : text, arg = sp > 0 ? text.substring(sp + 1) : "";
  cmd.toLowerCase();
  int at = cmd.indexOf('@'); if (at > 0) cmd = cmd.substring(0, at);   // /status@MyBot
  String dev = cfg["name"] | "SmartNode";

  if (cmd == "/start" || cmd == "/help") {
    reply(chat, "🏠 " + dev + "\n/status ← حالة كل حاجة\n/on اسم ← تشغيل\n/off اسم ← إطفاء\n/toggle اسم ← عكس\n/open ← فتح الباب\n/all_on و /all_off ← كل الريلايهات", true);
  } else if (cmd == "/status") {
    String out = "🏠 " + dev + "\n";
    for (auto c : components) out += "• " + c->name + ": " + stateText(c) + "\n";
    reply(chat, out, true);
  } else if (cmd == "/on" || cmd == "/off" || cmd == "/toggle") {
    Component* c = findTarget(arg);
    if (!c) { reply(chat, "مش لاقي \"" + arg + "\". اكتب /status عشان تشوف الأسماء."); return; }
    String v = cmd == "/on" ? "ON" : cmd == "/off" ? "OFF" : "TOGGLE";
    if (c->command(v)) { c->dirty = true; reply(chat, c->name + ": " + stateText(c)); }
    else reply(chat, c->name + " مش بيتحكم فيه.");
  } else if (cmd == "/open") {
    Component* t = nullptr;
    for (auto c : components) if (c->controllable() && (c->id.startsWith("lock") || c->id.startsWith("door") || c->id.startsWith("gate"))) { t = c; break; }
    if (!t) for (auto c : components) if (c->type == "relay") { t = c; break; }
    if (t) { t->command("ON"); reply(chat, "🔓 " + t->name + ": اتفتح"); } else reply(chat, "مفيش ريلاي للفتح.");
  } else if (cmd == "/all_on" || cmd == "/all_off") {
    for (auto c : components) if (c->type == "relay" || c->type == "light") c->command(cmd == "/all_on" ? "ON" : "OFF");
    reply(chat, cmd == "/all_on" ? "كل الريلايهات اشتغلت" : "كل الريلايهات اتقفلت");
  } else {
    reply(chat, "مش فاهم 🤔 اكتب /help", true);
  }
}

void tgBegin() {
  String token = cfg["telegram"]["token"] | "";
  if (token.length() < 20) return;
  String list = cfg["telegram"]["chats"] | "";
  int from = 0;
  while (from <= (int)list.length()) {
    int k = list.indexOf(',', from); if (k < 0) k = list.length();
    String c = list.substring(from, k); c.trim(); if (c.length()) chats.push_back(c);
    from = k + 1;
  }
  alertsAll = String(cfg["telegram"]["alerts"] | "alarms") == "all";
  tgClient.setInsecure();
  bot = new UniversalTelegramBot(token, tgClient);
  Serial.printf("[TG] bot ready, %u allowed chats\n", (unsigned)chats.size());
}

void tgLoop() {
  if (!bot || WiFi.status() != WL_CONNECTED || millis() - lastPoll < 3000) return;
  lastPoll = millis();
  int n = bot->getUpdates(bot->last_message_received + 1);
  for (int i = 0; i < n; i++) handle(bot->messages[i].chat_id, bot->messages[i].text);
}

void tgEvent(Component* c, const String& ev) {
  if (!bot || chats.empty() || WiFi.status() != WL_CONNECTED) return;
  bool alarm = isAlert(c, ev);
  if (!alarm && !alertsAll) return;
  if (ev == "KEY") return;
  String dev = cfg["name"] | "SmartNode";
  String text = String(alarm ? "⚠️ " : "") + dev + "\n" + c->name + ": " + evText(c->type, ev);
  for (auto& chat : chats) bot->sendMessage(chat, text, "");
}

// ---------------------------------------------------------------- ntfy
#if defined(ESP32)
  #include <HTTPClient.h>
#else
  #include <ESP8266HTTPClient.h>
#endif
static uint32_t lastNtfy = 0;
void ntfyEvent(Component* c, const String& ev) {
  String topic = cfg["ntfy"]["topic"] | "";
  if (!topic.length() || WiFi.status() != WL_CONNECTED || ev == "KEY") return;
  bool alarm = isAlert(c, ev);
  if (!alarm && !(cfg["ntfy"]["all"] | false)) return;
  if (!alarm && millis() - lastNtfy < 2000) return;   // من غير زحمة
  lastNtfy = millis();
  String server = cfg["ntfy"]["server"] | "https://ntfy.sh";
  if (server.endsWith("/")) server.remove(server.length() - 1);
  String dev = cfg["name"] | "SmartNode";
  String text = String(alarm ? "⚠️ " : "") + dev + "\n" + c->name + ": " + evText(c->type, ev);
#if defined(ESP32)
  WiFiClientSecure cli;
#else
  BearSSL::WiFiClientSecure cli;
  cli.setBufferSizes(4096, 1024);
#endif
  cli.setInsecure();
  WiFiClient plain;
  HTTPClient http;
  bool ok = server.startsWith("https") ? http.begin(cli, server + "/" + topic) : http.begin(plain, server + "/" + topic);
  if (!ok) return;
  http.setTimeout(6000);
  http.addHeader("Content-Type", "text/plain; charset=utf-8");
  http.addHeader("X-Priority", alarm ? "5" : "3");
  http.addHeader("X-Tags", alarm ? "warning,house" : "house");
  int code = http.POST(text);
  Serial.printf("[NTFY] %d\n", code);
  http.end();
}
