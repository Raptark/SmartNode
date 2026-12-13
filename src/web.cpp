// صفحة الجهاز المحلية + REST API
#include "web.h"
#include "config.h"
#include "components.h"
#include "net.h"
#include "webui.h"

static WebServerT server(80);
static bool uploadAllowed = false;

static bool authOk() {
  String p = cfg["admin"]["pass"] | "";
  return p.length() == 0 || server.authenticate("admin", p.c_str());
}
static bool auth() {
  if (authOk()) return true;
  server.requestAuthentication();
  return false;
}
static void sendJson(JsonDocument& d, int code = 200) {
  String s; serializeJson(d, s);
  server.send(code, "application/json", s);
}

static void handleRoot() { if (!auth()) return; server.send_P(200, "text/html", INDEX_HTML); }

static void handleState() {
  if (!auth()) return;
  JsonDocument d;
  bool sta = WiFi.status() == WL_CONNECTED;
  d["id"] = deviceId(); d["name"] = cfg["name"]; d["chip"] = CHIP_NAME; d["fw"] = FW_VERSION;
  d["ip"] = sta ? WiFi.localIP().toString() : WiFi.softAPIP().toString();
  d["ssid"] = sta ? WiFi.SSID() : String("");
  d["rssi"] = sta ? WiFi.RSSI() : 0;
  d["ap"] = apMode; d["mqtt"] = mqtt.connected(); d["topic"] = baseTopic();
  d["uptime"] = millis() / 1000; d["heap"] = ESP.getFreeHeap();
  JsonArray a = d["components"].to<JsonArray>();
  for (auto c : components) describe(c, a.add<JsonObject>(), true);
  sendJson(d);
}

static void handleCmd() {
  if (!auth()) return;
  String v = server.arg("v"); v.trim(); v.toUpperCase();
  Component* c = findComponent(server.arg("c"));
  if (!c) { server.send(404, "application/json", "{\"ok\":false,\"error\":\"unknown component\"}"); return; }
  bool ok = c->command(v);
  c->dirty = true;
  server.send(ok ? 200 : 400, "application/json", ok ? "{\"ok\":true}" : "{\"ok\":false,\"error\":\"bad command\"}");
}

static void handleAll() {
  if (!auth()) return;
  String v = server.arg("v"); v.toUpperCase();
  String cmd = (v == "1" || v == "ON") ? "ON" : "OFF";
  for (auto c : components) if (c->type == "relay" || c->type == "light") c->command(cmd);
  server.send(200, "application/json", "{\"ok\":true}");
}

static void handleConfigGet() { if (!auth()) return; sendJson(cfg); }

static void handleConfigPost() {
  if (!auth()) return;
  String err;
  if (saveConfigFromJson(server.arg("plain"), err)) {
    server.send(200, "application/json", "{\"ok\":true}");
    restartAt = millis() + 1500;
  } else {
    JsonDocument d; d["ok"] = false; d["error"] = err; sendJson(d, 400);
  }
}

static void handleScan() {
  if (!auth()) return;
  int n = WiFi.scanNetworks();
  JsonDocument d; JsonArray a = d.to<JsonArray>();
  for (int i = 0; i < n; i++) { JsonObject o = a.add<JsonObject>(); o["ssid"] = WiFi.SSID(i); o["rssi"] = WiFi.RSSI(i); }
  WiFi.scanDelete();
  sendJson(d);
}

static void handleRestart() { if (!auth()) return; server.send(200, "application/json", "{\"ok\":true}"); restartAt = millis() + 800; }
static void handleReset()   { if (!auth()) return; factoryReset(); server.send(200, "application/json", "{\"ok\":true}"); restartAt = millis() + 800; }

static void handleNotFound() {
  if (apMode) {  // captive portal: أي صفحة تفتح صفحة الإعداد
    server.sendHeader("Location", "http://" + WiFi.softAPIP().toString() + "/", true);
    server.send(302, "text/plain", "");
    return;
  }
  server.send(404, "text/plain", "Not found");
}

static void handleUpdateDone() {
  if (!uploadAllowed) { server.requestAuthentication(); return; }
  bool ok = !Update.hasError();
  server.sendHeader("Connection", "close");
  server.send(ok ? 200 : 500, "text/plain", ok ? "OK" : "FAIL");
  if (ok) restartAt = millis() + 1000;
}

static void handleUpdateUpload() {
  HTTPUpload& up = server.upload();
  if (up.status == UPLOAD_FILE_START) {
    uploadAllowed = authOk();
    if (!uploadAllowed) return;
    Serial.printf("[OTA] receiving %s\n", up.filename.c_str());
#if defined(ESP32)
    if (!Update.begin(UPDATE_SIZE_UNKNOWN)) Update.printError(Serial);
#else
    uint32_t maxSpace = (ESP.getFreeSketchSpace() - 0x1000) & 0xFFFFF000;
    if (!Update.begin(maxSpace)) Update.printError(Serial);
#endif
  } else if (up.status == UPLOAD_FILE_WRITE) {
    if (uploadAllowed && Update.write(up.buf, up.currentSize) != up.currentSize) Update.printError(Serial);
  } else if (up.status == UPLOAD_FILE_END) {
    if (uploadAllowed) {
      if (Update.end(true)) Serial.printf("[OTA] done, %u bytes\n", (unsigned)up.totalSize);
      else Update.printError(Serial);
    }
  }
}

void webBegin() {
  server.on("/", HTTP_GET, handleRoot);
  server.on("/api/state", HTTP_GET, handleState);
  server.on("/api/cmd", handleCmd);
  server.on("/api/all", handleAll);
  server.on("/api/config", HTTP_GET, handleConfigGet);
  server.on("/api/config", HTTP_POST, handleConfigPost);
  server.on("/api/scan", HTTP_GET, handleScan);
  server.on("/api/restart", HTTP_POST, handleRestart);
  server.on("/api/reset", HTTP_POST, handleReset);
  server.on("/update", HTTP_POST, handleUpdateDone, handleUpdateUpload);
  server.onNotFound(handleNotFound);
  server.begin();
  Serial.println("[WEB] server started on port 80");
}

void webLoop() { server.handleClient(); }
