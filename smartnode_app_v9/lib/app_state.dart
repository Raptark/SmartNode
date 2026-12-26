import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'labels.dart';
import 'notifier.dart';
import 'panel.dart';

part 'extra_devices.dart';

// ===================================================================== الموديلات

/// أنواع الأجهزة اللي الأبلكيشن يعرفها
/// smartnode: السوفت بتاعنا  ·  tasmota: Tasmota الرسمي  ·  sabry: S.Garage Controller
enum DeviceKind { smartnode, tasmota, sabry, wled, obk, z2m }

enum ConnState { off, connecting, on }

class Settings {
  String host = '';
  int port = 8883;
  bool tls = true;
  String user = '';
  String pass = '';
  String prefix = 'smarthome';
  String flashUrl = '';
  bool notify = true;
  String z2mBase = 'zigbee2mqtt'; // توبيك Zigbee2MQTT (فاضي = مقفول)
  String ntfyTopic = ''; // ntfy: إشعارات الأجهزة للموبايل حتى والأبلكيشن مقفول

  Map<String, dynamic> toJson() => {
        'host': host, 'port': port, 'tls': tls, 'user': user, 'pass': pass,
        'prefix': prefix, 'flashUrl': flashUrl, 'notify': notify, 'z2m': z2mBase, 'ntfy': ntfyTopic,
      };

  static Settings fromJson(Map<String, dynamic> j) => Settings()
    ..host = (j['host'] ?? '').toString()
    ..port = (j['port'] as num?)?.toInt() ?? 8883
    ..tls = j['tls'] != false
    ..user = (j['user'] ?? '').toString()
    ..pass = (j['pass'] ?? '').toString()
    ..prefix = (j['prefix'] ?? 'smarthome').toString()
    ..flashUrl = (j['flashUrl'] ?? '').toString()
    ..notify = j['notify'] != false
    ..z2mBase = (j['z2m'] ?? 'zigbee2mqtt').toString()
    ..ntfyTopic = (j['ntfy'] ?? '').toString();
}

class Comp {
  final String id;
  String type;
  String name;
  bool ctrl;
  Map<String, dynamic> state = {};
  Comp({required this.id, required this.type, required this.name, this.ctrl = false});
}

class Device {
  final DeviceKind kind;
  final String id;
  String name;
  bool? online; // null = مش معروف
  String chip = '';
  String fw = '';
  String ip = '';
  String tag = ''; // نوع خاص من info.kind (مثلاً "gate" للبوابة)
  // Tasmota: اسم التوبيك والـ full topic ، S.Garage: الـ prefix
  String topic = '';
  String fullTopic = '%prefix%/%topic%/';
  List<String> tp = ['cmnd', 'stat', 'tele'];
  final List<Comp> comps = [];
  final Map<String, String> lastEv = {};
  Map<String, dynamic>? config;
  // من الفيرموير 0.5: ساعات التشغيل، وآخر 40 تشغيل وإطفاء، ووضع السفر
  Map<String, int> stats = {};
  List<dynamic>? hist;
  Map<String, dynamic>? away;
  bool guest = false; // البوابة بتفهم أكواد الضيوف (gate-1.2)
  bool hasInfo = false;

  Device(this.kind, this.id, this.name);

  Comp? comp(String cid) {
    for (final c in comps) {
      if (c.id == cid) return c;
    }
    return null;
  }

  List<Comp> get relays => comps.where((c) => baseType(c.type) == 'relay').toList();

  String get kindLabel => switch (kind) {
        DeviceKind.smartnode => 'SmartNode',
        DeviceKind.tasmota => 'Tasmota',
        DeviceKind.sabry => 'S.Garage',
        DeviceKind.wled => 'WLED',
        DeviceKind.obk => 'OpenBeken',
        DeviceKind.z2m => 'Zigbee',
      };
}

class Reading {
  final DateTime t;
  final double v;
  Reading(this.t, this.v);
}

class AppEvent {
  final DateTime t;
  final String device, comp, type, ev;
  final bool alarm;
  AppEvent(this.t, this.device, this.comp, this.type, this.ev, this.alarm);

  Map<String, dynamic> toJson() => {'t': t.millisecondsSinceEpoch, 'd': device, 'c': comp, 'ty': type, 'e': ev, 'a': alarm};
  static AppEvent fromJson(Map<String, dynamic> j) => AppEvent(
      DateTime.fromMillisecondsSinceEpoch((j['t'] as num).toInt()),
      '${j['d']}', '${j['c']}', '${j['ty']}', '${j['e']}', j['a'] == true);
}

/// جهاز S.Garage بيتضاف بإيده (مفيهوش اكتشاف أوتوماتيك)
class SabryEntry {
  String prefix;
  String name;
  List<String> names;
  SabryEntry(this.prefix, this.name, this.names);
  Map<String, dynamic> toJson() => {'prefix': prefix, 'name': name, 'names': names};
  static SabryEntry fromJson(Map<String, dynamic> j) => SabryEntry(
      '${j['prefix']}', '${j['name']}', (j['names'] as List? ?? []).map((e) => '$e').toList());
}

// ===================================================================== الحالة العامة للأبلكيشن

final AppState app = AppState();

class AppState extends ChangeNotifier {
  Settings settings = Settings();
  final Map<String, Device> devices = {};
  final List<AppEvent> events = [];
  final List<SabryEntry> sabry = [];
  final List<ExtraEntry> extras = []; // WLED و OpenBeken اللي اتضافوا بإيدهم
  // اللوحة المخصصة
  final List<PanelItem> panel = [];
  // الغرف: كل جهاز وكل عنصر في اللوحة ممكن يتحط في غرفة
  final List<String> rooms = [];
  final Map<String, String> deviceRoom = {}; // id الجهاز ← اسم الغرفة
  String devicesRoom = ''; // الغرفة المختارة في "أجهزتي" (فاضي = الكل)
  String panelRoom = ''; // الغرفة المختارة في "لوحتي"
  final Map<String, String> topicValues = {};
  // سجل القراءات (للرسم وملف Excel): المفتاح "جهاز|مكون|القراءة"
  final Map<String, List<Reading>> history = {};
  // المشاهد اللي شغالة دلوقتي
  final Set<String> runningScenes = {};
  final Notifier notifier = Notifier();

  ConnState conn = ConnState.off;
  String connMsg = '';
  MqttServerClient? _client;
  StreamSubscription? _sub;
  SharedPreferences? _prefs;

  /// المصمم بيستمع للرسايل دي (نتيجة حفظ الإعدادات على الجهاز)
  void Function(String message)? onToast;

  /// إنذار جه من جهاز (غاز، مية، نار): الأبلكيشن بيفتح الطوارئ لوحده
  void Function(Device d, Comp? c, String type, String ev)? onAlarm;

  /// سجل التشغيل اللي الجهاز نفسه حافظه
  void Function(Device d)? onHist;
  void Function(String from, String? to)? onRoomChanged;

  /// في حالة ريحة غاز: مفيش أي أمر بيخرج من الأبلكيشن عشان الريلاي ميعملش شرارة
  bool frozen = false;

  /// بيجمّع الرسايل بدل ما يبعتها (لمفاتيح شاشة الموبايل)
  List<(String, String)>? _capture;
  List<(String, String)> messagesFor(void Function() run) {
    final out = _capture = [];
    try {
      run();
    } finally {
      _capture = null;
    }
    return out;
  }

  bool _blocked() {
    if (_capture != null || !frozen) return false;
    onToast?.call('المفاتيح مقفولة عشان ريحة الغاز. افتحها من شاشة الطوارئ.');
    return true;
  }

  // ------------------------------------------------------------------ تشغيل
  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final s = _prefs!.getString('settings');
    if (s != null) settings = Settings.fromJson(jsonDecode(s) as Map<String, dynamic>);
    final ev = _prefs!.getString('events');
    if (ev != null) {
      events.addAll((jsonDecode(ev) as List).map((e) => AppEvent.fromJson(e as Map<String, dynamic>)));
    }
    final sb = _prefs!.getString('sabry');
    if (sb != null) {
      sabry.addAll((jsonDecode(sb) as List).map((e) => SabryEntry.fromJson(e as Map<String, dynamic>)));
    }
    for (final e in sabry) {
      _addSabryDevice(e);
    }
    loadExtras();
    final rm = _prefs!.getString('rooms');
    if (rm != null) rooms.addAll((jsonDecode(rm) as List).map((e) => '$e'));
    final dr = _prefs!.getString('deviceRoom');
    if (dr != null) deviceRoom.addAll((jsonDecode(dr) as Map).map((k, v) => MapEntry('$k', '$v')));
    final pn = _prefs!.getString('panel');
    if (pn != null) {
      panel.addAll((jsonDecode(pn) as List).map((e) => PanelItem.fromJson(e as Map<String, dynamic>)));
    }
    await notifier.init();
    unawaited(connect());
  }

  Future<void> saveSettings(Settings s) async {
    settings = s;
    await _prefs?.setString('settings', jsonEncode(s.toJson()));
    devices.removeWhere((k, d) => d.kind != DeviceKind.sabry && !(d.kind == DeviceKind.wled || d.kind == DeviceKind.obk) );
    notifyListeners();
    await connect();
  }

  void _saveEvents() => _prefs?.setString('events', jsonEncode(events.map((e) => e.toJson()).toList()));
  // ------------------------------------------------------------------ الغرف
  void _saveRooms() {
    _prefs?.setString('rooms', jsonEncode(rooms));
    _prefs?.setString('deviceRoom', jsonEncode(deviceRoom));
  }

  String roomOf(Device d) => deviceRoom[d.id] ?? '';

  bool addRoom(String name) {
    final n = name.trim();
    if (n.isEmpty || rooms.contains(n)) return false;
    rooms.add(n);
    _saveRooms();
    notifyListeners();
    return true;
  }

  void renameRoom(String from, String to) {
    final n = to.trim();
    final i = rooms.indexOf(from);
    if (i < 0 || n.isEmpty || (n != from && rooms.contains(n))) return;
    rooms[i] = n;
    onRoomChanged?.call(from, n);
    deviceRoom.updateAll((k, v) => v == from ? n : v);
    for (final it in panel) {
      if (it.room == from) it.room = n;
    }
    if (devicesRoom == from) devicesRoom = n;
    if (panelRoom == from) panelRoom = n;
    _saveRooms();
    _savePanel();
    notifyListeners();
  }

  void deleteRoom(String name) {
    rooms.remove(name);
    onRoomChanged?.call(name, null);
    deviceRoom.removeWhere((k, v) => v == name);
    for (final it in panel) {
      if (it.room == name) it.room = '';
    }
    if (devicesRoom == name) devicesRoom = '';
    if (panelRoom == name) panelRoom = '';
    _saveRooms();
    _savePanel();
    notifyListeners();
  }

  void moveRoom(String name, int delta) {
    final i = rooms.indexOf(name), j = i + delta;
    if (i < 0 || j < 0 || j >= rooms.length) return;
    rooms[i] = rooms[j];
    rooms[j] = name;
    _saveRooms();
    notifyListeners();
  }

  void setDeviceRoom(Device d, String room) {
    if (room.isEmpty) {
      deviceRoom.remove(d.id);
    } else {
      if (!rooms.contains(room)) rooms.add(room);
      deviceRoom[d.id] = room;
    }
    _saveRooms();
    notifyListeners();
  }

  void selectRoom({String? devices, String? panel}) {
    if (devices != null) devicesRoom = devices;
    if (panel != null) panelRoom = panel;
    notifyListeners();
  }

  void _savePanel() {
    // أي غرفة جت مع لوحة متشاركة تتضاف للغرف
    var added = false;
    for (final it in panel) {
      if (it.room.isNotEmpty && !rooms.contains(it.room)) {
        rooms.add(it.room);
        added = true;
      }
    }
    if (added) _saveRooms();
    _prefs?.setString('panel', jsonEncode(panel.map((e) => e.toJson()).toList()));
  }

  void savePanelItem(PanelItem item) {
    final i = panel.indexWhere((x) => x.id == item.id);
    if (i >= 0) {
      panel[i] = item;
    } else {
      panel.add(item);
    }
    _savePanel();
    if (item.subTopic.isNotEmpty) _subscribe(item.subTopic);
    notifyListeners();
  }

  void deletePanelItem(PanelItem item) {
    panel.removeWhere((x) => x.id == item.id);
    _savePanel();
    notifyListeners();
  }

  void movePanelItem(int from, int to) {
    if (from < 0 || from >= panel.length) return;
    final it = panel.removeAt(from);
    panel.insert(to.clamp(0, panel.length).toInt(), it);
    _savePanel();
    notifyListeners();
  }

  void _saveSabry() => _prefs?.setString('sabry', jsonEncode(sabry.map((e) => e.toJson()).toList()));

  void clearEvents() {
    events.clear();
    _saveEvents();
    notifyListeners();
  }

  // ------------------------------------------------------------------ MQTT
  bool get connected => _client?.connectionStatus?.state == MqttConnectionState.connected;

  Future<void> disconnect() async {
    await _sub?.cancel();
    _sub = null;
    try {
      _client?.disconnect();
    } catch (_) {}
    _client = null;
  }

  Future<void> connect() async {
    await disconnect();
    if (settings.host.trim().isEmpty) {
      conn = ConnState.off;
      connMsg = 'مفيش سيرفر';
      notifyListeners();
      return;
    }
    final clientId = 'snapp-${DateTime.now().millisecondsSinceEpoch.toRadixString(16)}';
    final c = MqttServerClient.withPort(settings.host.trim(), clientId, settings.port);
    c.logging(on: false);
    c.keepAlivePeriod = 30;
    c.connectTimeoutPeriod = 10000;
    c.autoReconnect = true;
    c.resubscribeOnAutoReconnect = true;
    c.setProtocolV311();
    if (settings.tls) {
      c.secure = true;
      c.securityContext = SecurityContext.defaultContext;
    }
    c.onConnected = () {
      conn = ConnState.on;
      connMsg = '';
      notifyListeners();
    };
    c.onDisconnected = () {
      conn = ConnState.off;
      notifyListeners();
    };
    c.onAutoReconnect = () {
      conn = ConnState.connecting;
      notifyListeners();
    };
    c.onAutoReconnected = () {
      conn = ConnState.on;
      notifyListeners();
    };
    _client = c;
    conn = ConnState.connecting;
    connMsg = '';
    notifyListeners();
    try {
      await c.connect(settings.user.isEmpty ? null : settings.user, settings.pass.isEmpty ? null : settings.pass);
    } catch (e) {
      conn = ConnState.off;
      connMsg = 'فشل الاتصال: $e';
      try {
        c.disconnect();
      } catch (_) {}
      notifyListeners();
      return;
    }
    if (c.connectionStatus?.state != MqttConnectionState.connected) {
      conn = ConnState.off;
      connMsg = 'السيرفر رفض الاتصال (${c.connectionStatus?.returnCode})';
      notifyListeners();
      return;
    }
    conn = ConnState.on;
    _sub = c.updates?.listen((list) {
      for (final m in list) {
        final msg = m.payload;
        if (msg is! MqttPublishMessage) continue;
        final text = utf8.decode(msg.payload.message, allowMalformed: true);
        _onMessage('${m.topic}', text);
      }
    });
    _subscribeAll();
    notifyListeners();
  }

  void _subscribe(String topic) {
    if (connected) _client!.subscribe(topic, MqttQos.atMostOnce);
  }

  void publish(String topic, String msg, {bool retain = false}) {
    if (_capture != null) {
      _capture!.add((topic, msg));
      return;
    }
    if (!connected) {
      onToast?.call('مش متصل بالسيرفر');
      return;
    }
    final b = MqttClientPayloadBuilder()..addUTF8String(msg);
    _client!.publishMessage(topic, MqttQos.atLeastOnce, b.payload!, retain: retain);
  }

  void _subscribeAll() {
    final p = settings.prefix;
    for (final t in ['$p/+/info', '$p/+/status', '$p/+/+/state', '$p/+/event', '$p/+/config', '$p/+/config/result', '$p/+/hist', '$p/+/stats', '$p/+/away']) {
      _subscribe(t);
    }
    _subscribe('tasmota/discovery/+/config');
    extraSubscribe();
    for (final it in panel) {
      if (it.subTopic.isNotEmpty) _subscribe(it.subTopic);
    }
    for (final d in devices.values) {
      if (d.kind == DeviceKind.sabry) _subscribe('${d.topic}/status/#');
      if (d.kind == DeviceKind.tasmota) _tasmotaSubscribe(d);
    }
  }

  // ------------------------------------------------------------------ توجيه الرسايل
  void _onMessage(String topic, String msg) {
    if (panel.any((p) => p.subTopic == topic)) topicValues[topic] = msg;
    try {
      if (topic.startsWith('tasmota/discovery/')) {
        _tasmotaDiscovery(topic, msg);
      } else if (_sabryMessage(topic, msg)) {
        // اتعالجت
      } else if (_tasmotaMessage(topic, msg)) {
        // اتعالجت
      } else if (extraMessage(topic, msg)) {
        // WLED / OpenBeken / Zigbee2MQTT
      } else if (topic.startsWith('${settings.prefix}/')) {
        _smartnodeMessage(topic.substring(settings.prefix.length + 1).split('/'), msg);
      }
    } catch (e) {
      debugPrint('message error $topic: $e');
    }
    notifyListeners();
  }

  Map<String, dynamic>? _json(String s) {
    try {
      final v = jsonDecode(s);
      return v is Map<String, dynamic> ? v : null;
    } catch (_) {
      return null;
    }
  }

  void _logEvent(Device d, String compName, String type, String ev) {
    final alarm = isAlarmEvent(type, ev);
    events.insert(0, AppEvent(DateTime.now(), d.name, compName, type, ev, alarm));
    if (events.length > 200) events.removeRange(200, events.length);
    _saveEvents();
    if (alarm && settings.notify) {
      notifier.show('تنبيه من ${d.name}', '$compName: ${eventText(type, ev)}');
    }
    if (alarm) onAlarm?.call(d, d.comps.where((c) => c.name == compName).firstOrNull, type, ev);
  }

  // ------------------------------------------------------------------ SmartNode
  void _smartnodeMessage(List<String> r, String msg) {
    if (r.isEmpty) return;
    final id = r[0];
    if (msg.isEmpty) {
      if (r.length == 2 && r[1] == 'info') devices.remove('sn_$id');
      return;
    }
    final d = devices.putIfAbsent('sn_$id', () => Device(DeviceKind.smartnode, 'sn_$id', id)..topic = id);
    final j = _json(msg);
    if (r.length == 2 && r[1] == 'info' && j != null) {
      d.hasInfo = true;
      d.name = '${j['name'] ?? id}';
      d.chip = '${j['chip'] ?? ''}';
      d.fw = '${j['fw'] ?? ''}';
      d.ip = '${j['ip'] ?? ''}';
      d.tag = '${j['kind'] ?? ''}';
      d.guest = j['guest'] == true;
      final old = {for (final c in d.comps) c.id: c.state};
      d.comps.clear();
      for (final c in (j['components'] as List? ?? [])) {
        final m = c as Map<String, dynamic>;
        final comp = Comp(id: '${m['id']}', type: '${m['type']}', name: '${m['name'] ?? m['id']}', ctrl: m['ctrl'] == true);
        comp.state = old[comp.id] ?? {};
        d.comps.add(comp);
      }
    } else if (r.length == 2 && r[1] == 'status') {
      d.online = msg == 'online';
    } else if (r.length == 2 && r[1] == 'event' && j != null) {
      final cid = '${j['c']}';
      final comp = d.comp(cid);
      final ev = '${j['e']}';
      d.lastEv[cid] = ev;
      if (comp != null && j['s'] is Map<String, dynamic>) {
        comp.state = j['s'] as Map<String, dynamic>;
        _record(d, comp);
      }
      _logEvent(d, '${j['name'] ?? cid}', comp?.type ?? '', ev);
    } else if (r.length == 2 && r[1] == 'stats' && j != null) {
      d.stats = {for (final e in j.entries) if (e.value is num) e.key: (e.value as num).toInt()};
    } else if (r.length == 2 && r[1] == 'hist' && j != null) {
      d.hist = j['e'] as List?;
      onHist?.call(d);
    } else if (r.length == 2 && r[1] == 'away' && j != null) {
      d.away = j;
    } else if (r.length == 2 && r[1] == 'config' && j != null) {
      d.config = j;
    } else if (r.length == 3 && r[1] == 'config' && r[2] == 'result') {
      onToast?.call(d.tag == 'gate' ? (msg == 'ok' ? '${d.name}: تم' : '${d.name}: $msg') : msg == 'ok' ? '${d.name}: الإعدادات اتحفظت والجهاز بيعيد التشغيل' : '${d.name}: خطأ: $msg');
    } else if (r.length == 3 && r[2] == 'state' && j != null) {
      final comp = d.comp(r[1]);
      if (comp != null) {
        comp.state = j;
        _record(d, comp);
      }
    }
  }

  // ------------------------------------------------------------------ Tasmota
  String tasTopic(Device d, int pfx, String cmd) =>
      d.fullTopic.replaceAll('%prefix%', d.tp[pfx]).replaceAll('%topic%', d.topic).replaceAll('%hostname%', d.topic) + cmd;

  void _tasmotaSubscribe(Device d) {
    _subscribe(tasTopic(d, 1, '+'));
    _subscribe(tasTopic(d, 2, '+'));
  }

  void _tasmotaDiscovery(String topic, String msg) {
    if (!topic.endsWith('/config')) return;
    final mac = topic.split('/')[2];
    final id = 'tas_$mac';
    if (msg.isEmpty) {
      devices.remove(id);
      return;
    }
    final j = _json(msg);
    if (j == null || j['t'] == null) return;
    final isNew = !devices.containsKey(id);
    final d = devices.putIfAbsent(id, () => Device(DeviceKind.tasmota, id, '${j['dn'] ?? j['t']}'));
    d.hasInfo = true;
    d.name = '${j['dn'] ?? j['t']}';
    d.topic = '${j['t']}';
    d.ip = '${j['ip'] ?? ''}';
    d.fw = '${j['sw'] ?? ''}';
    d.chip = '${j['md'] ?? 'Tasmota'}';
    d.fullTopic = '${j['ft'] ?? '%prefix%/%topic%/'}';
    final tp = j['tp'];
    if (tp is List && tp.length >= 3) d.tp = tp.map((e) => '$e').toList();
    final rl = j['rl'] as List? ?? [];
    final fn = j['fn'] as List? ?? [];
    d.comps.removeWhere((c) => c.type == 'relay');
    for (var i = 0; i < rl.length; i++) {
      if (rl[i] == 1 || rl[i] == 2) {
        final name = i < fn.length && fn[i] != null && '${fn[i]}'.isNotEmpty ? '${fn[i]}' : 'ريلاي ${i + 1}';
        final pos = i < d.comps.length ? i : d.comps.length;
        d.comps.insert(pos, Comp(id: 'POWER${i + 1}', type: 'relay', name: name, ctrl: true));
      }
    }
    if (isNew || connected) {
      _tasmotaSubscribe(d);
      publish(tasTopic(d, 0, 'STATE'), '');
      publish(tasTopic(d, 0, 'STATUS'), '10');
    }
  }

  bool _tasmotaMessage(String topic, String msg) {
    for (final d in devices.values) {
      if (d.kind != DeviceKind.tasmota) continue;
      final stat = tasTopic(d, 1, ''), tele = tasTopic(d, 2, '');
      String? key;
      if (topic.startsWith(stat)) {
        key = topic.substring(stat.length);
      } else if (topic.startsWith(tele)) {
        key = topic.substring(tele.length);
      }
      if (key == null) continue;
      if (key == 'LWT') {
        d.online = msg == 'Online';
      } else if (key.startsWith('POWER')) {
        _tasPower(d, key, msg, log: true);
      } else {
        final j = _json(msg);
        if (j != null) {
          j.forEach((k, v) {
            if (k.startsWith('POWER') && v is String) _tasPower(d, k, v, log: key == 'RESULT');
          });
          if (key == 'SENSOR') _tasSensors(d, j);
          final sns = j['StatusSNS'];
          if (sns is Map<String, dynamic>) _tasSensors(d, sns);
        }
      }
      return true;
    }
    return false;
  }

  void _tasPower(Device d, String key, String v, {bool log = false}) {
    final cid = key == 'POWER' ? 'POWER1' : key;
    final c = d.comp(cid);
    if (c == null) return;
    final changed = c.state['state'] != v;
    c.state = {'state': v};
    if (log && changed) _logEvent(d, c.name, 'relay', v);
  }

  void _tasSensors(Device d, Map<String, dynamic> j) {
    j.forEach((sensor, val) {
      if (val is! Map<String, dynamic>) return;
      val.forEach((field, v) {
        if (v is! num) return;
        final cid = 'S_${sensor}_$field';
        var c = d.comp(cid);
        if (c == null) {
          c = Comp(id: cid, type: 'sensor', name: '$sensor $field');
          d.comps.add(c);
        }
        final unit = field == 'Temperature' ? '°C' : field == 'Humidity' ? '%' : field == 'Pressure' ? 'hPa' : '';
        c.state = {'value': v, 'unit': unit};
        _record(d, c);
      });
    });
  }

  // ------------------------------------------------------------------ S.Garage
  void _addSabryDevice(SabryEntry e) {
    final d = Device(DeviceKind.sabry, 'sab_${e.prefix}', e.name)
      ..topic = e.prefix
      ..hasInfo = true
      ..chip = 'ESP8266 NodeMCU';
    for (var i = 0; i < 4; i++) {
      d.comps.add(Comp(id: 'relay${i + 1}', type: 'relay', name: i < e.names.length && e.names[i].isNotEmpty ? e.names[i] : 'ريلاي ${i + 1}', ctrl: true));
    }
    d.comps.add(Comp(id: 'buzzer', type: 'buzzer', name: 'البازر', ctrl: true));
    devices[d.id] = d;
  }

  void addSabry(String prefix, String name) {
    prefix = prefix.trim().replaceAll(RegExp(r'/+$'), '');
    if (prefix.isEmpty) return;
    final e = SabryEntry(prefix, name.trim().isEmpty ? 'S.Garage' : name.trim(), []);
    sabry.removeWhere((x) => x.prefix == prefix);
    sabry.add(e);
    _saveSabry();
    _addSabryDevice(e);
    _subscribe('$prefix/status/#');
    notifyListeners();
  }

  void renameSabryRelay(Device d, int index, String name) {
    final e = sabry.firstWhere((x) => x.prefix == d.topic, orElse: () => SabryEntry(d.topic, d.name, []));
    while (e.names.length < 4) {
      e.names.add('');
    }
    e.names[index] = name;
    d.comps[index].name = name.isEmpty ? 'ريلاي ${index + 1}' : name;
    _saveSabry();
    notifyListeners();
  }

  bool _sabryMessage(String topic, String msg) {
    for (final d in devices.values) {
      if (d.kind != DeviceKind.sabry) continue;
      final pre = '${d.topic}/status/';
      if (!topic.startsWith(pre)) continue;
      final key = topic.substring(pre.length);
      d.online = true;
      final v = msg.trim().toUpperCase();
      final on = v == 'ON' || v == '1' || v == 'TRUE';
      if (key == 'all') {
        for (final c in d.relays) {
          c.state = {'state': on ? 'ON' : 'OFF'};
        }
      } else {
        final c = d.comp(key);
        if (c != null) {
          final changed = c.state['state'] != (on ? 'ON' : 'OFF');
          c.state = c.type == 'buzzer' ? {'state': on ? 'ON' : 'OFF', 'mode': on ? 'ON' : 'OFF'} : {'state': on ? 'ON' : 'OFF'};
          if (changed && c.type == 'relay') _logEvent(d, c.name, 'relay', on ? 'ON' : 'OFF');
        }
      }
      return true;
    }
    return false;
  }

  // ------------------------------------------------------------------ أوامر
  void command(Device d, Comp c, String value) {
    if (_blocked()) return;
    switch (d.kind) {
      case DeviceKind.smartnode:
        publish('${settings.prefix}/${d.topic}/${c.id}/set', value);
      case DeviceKind.tasmota:
        publish(tasTopic(d, 0, c.id), value);
      case DeviceKind.sabry:
        var v = value;
        if (v == 'TOGGLE') v = c.state['state'] == 'ON' ? 'OFF' : 'ON';
        if (v.startsWith('BEEP') || v == 'ALARM') v = 'ON';
        publish('${d.topic}/control/${c.id}', v);
      default:
        extraCommand(d, c, value);
    }
  }

  void allRelays(Device d, bool on) {
    if (_blocked()) return;
    switch (d.kind) {
      case DeviceKind.smartnode:
        publish('${settings.prefix}/${d.topic}/cmd', on ? 'ALL_ON' : 'ALL_OFF');
      case DeviceKind.tasmota:
        publish(tasTopic(d, 0, 'POWER0'), on ? 'ON' : 'OFF');
      case DeviceKind.sabry:
        publish('${d.topic}/control/all', on ? 'ON' : 'OFF');
      default:
        for (final c in d.relays) {
          extraCommand(d, c, on ? 'ON' : 'OFF');
        }
    }
  }

  void restart(Device d) {
    switch (d.kind) {
      case DeviceKind.smartnode:
        publish('${settings.prefix}/${d.topic}/cmd', 'restart');
      case DeviceKind.tasmota:
        publish(tasTopic(d, 0, 'Restart'), '1');
      default:
        onToast?.call('الجهاز ده مش بيستقبل أمر إعادة تشغيل من بعيد');
    }
  }

  /// يبعت إعدادات المصمم (components + rules + system) لجهاز SmartNode
  void sendConfig(Device d, Map<String, dynamic> config) {
    publish('${settings.prefix}/${d.topic}/config/set', jsonEncode(config));
  }

  void requestConfig(Device d) => publish('${settings.prefix}/${d.topic}/cmd', 'config');

  void removeDevice(Device d) {
    if (d.kind == DeviceKind.smartnode) {
      publish('${settings.prefix}/${d.topic}/info', '', retain: true);
      publish('${settings.prefix}/${d.topic}/status', '', retain: true);
    } else if (d.kind == DeviceKind.sabry) {
      sabry.removeWhere((x) => x.prefix == d.topic);
      _saveSabry();
    } else if (d.kind == DeviceKind.wled || d.kind == DeviceKind.obk) {
      removeExtra(d);
    }
    devices.remove(d.id);
    notifyListeners();
  }


  // ------------------------------------------------------------------ سجل القراءات
  static const List<String> kReadingFields = ['temperature', 'humidity', 'pressure', 'value', 'distance', 'power', 'energy', 'voltage', 'current', 'lux', 'flow', 'total'];

  static String readingLabel(String f) => const {
        'temperature': 'الحرارة °C', 'humidity': 'الرطوبة %', 'pressure': 'الضغط hPa', 'value': 'القراءة', 'distance': 'المسافة سم',
        'power': 'القدرة W', 'energy': 'الاستهلاك kWh', 'voltage': 'الجهد V', 'current': 'التيار A', 'lux': 'الإضاءة lux',
        'flow': 'التدفق L/min', 'total': 'الإجمالي L',
      }[f] ?? f;

  void _record(Device d, Comp c) {
    final now = DateTime.now();
    for (final f in kReadingFields) {
      final v = c.state[f];
      if (v is! num) continue;
      final l = history.putIfAbsent('${d.id}|${c.id}|$f', () => []);
      // قراءة كل 3 ثواني بالكتير عشان الذاكرة
      if (l.isNotEmpty && now.difference(l.last.t).inMilliseconds < 3000) {
        l[l.length - 1] = Reading(now, v.toDouble());
      } else {
        l.add(Reading(now, v.toDouble()));
      }
      if (l.length > 3000) l.removeRange(0, l.length - 3000);
    }
  }

  /// كل سلاسل القراءات بتاعة جهاز: (المكون، اسم القراءة، النقط)
  List<(Comp, String, List<Reading>)> readingsOf(Device d) {
    final out = <(Comp, String, List<Reading>)>[];
    for (final c in d.comps) {
      for (final f in kReadingFields) {
        final l = history['${d.id}|${c.id}|$f'];
        if (l != null && l.isNotEmpty) out.add((c, f, l));
      }
    }
    return out;
  }

  /// ملف CSV بيتفتح في Excel
  String readingsCsv(Device d) {
    final b = StringBuffer('﻿الوقت,المكون,القراءة,القيمة\n');
    final rows = <(DateTime, String)>[];
    for (final (c, f, l) in readingsOf(d)) {
      for (final r in l) {
        rows.add((r.t, '${c.name.replaceAll(',', ' ')},${readingLabel(f)},${r.v}'));
      }
    }
    rows.sort((a, b) => a.$1.compareTo(b.$1));
    for (final r in rows) {
      final t = r.$1;
      String two(int x) => x.toString().padLeft(2, '0');
      b.write('${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}:${two(t.second)},${r.$2}\n');
    }
    return b.toString();
  }

  // ------------------------------------------------------------------ المشاهد (أوامر ورا بعض)
  Future<void> runScene(PanelItem s) async {
    if (runningScenes.contains(s.id)) {
      runningScenes.remove(s.id);
      notifyListeners();
      return;
    }
    runningScenes.add(s.id);
    notifyListeners();
    try {
      do {
        for (final st in s.steps) {
          if (!runningScenes.contains(s.id)) return;
          final d = devices[st.device];
          final c = d?.comp(st.comp);
          if (d != null && c != null) {
            command(d, c, st.cmd);
          } else if (st.device.isEmpty && st.comp.isNotEmpty) {
            publish(st.comp, st.cmd); // خطوة بتوبيك مباشر
          }
          if (st.wait > 0) {
            final end = DateTime.now().add(Duration(milliseconds: (st.wait * 1000).round()));
            while (DateTime.now().isBefore(end)) {
              if (!runningScenes.contains(s.id)) return;
              await Future.delayed(const Duration(milliseconds: 100));
            }
          }
        }
      } while (s.repeat && runningScenes.contains(s.id) && s.steps.isNotEmpty);
    } finally {
      runningScenes.remove(s.id);
      notifyListeners();
    }
  }

  /// كل المكونات اللي بتاخد أوامر (عشان محرر المشاهد والأوامر الصوتية)
  List<(Device, Comp)> get controllable {
    final out = <(Device, Comp)>[];
    for (final d in sortedDevices) {
      for (final c in d.comps) {
        final b = baseType(c.type);
        if (c.ctrl || const ['relay', 'dimmer', 'buzzer', 'servo', 'ws2812', 'ir_tx'].contains(b) || const ['servo', 'ws2812', 'ir_tx'].contains(c.type)) {
          out.add((d, c));
        }
      }
    }
    return out;
  }

  /// إعدادات جاية من كود QR (من غير ما نمسح لينك الحرق والإشعارات)
  Future<void> applyShared(Settings s, List<SabryEntry> sb) async {
    s.flashUrl = settings.flashUrl;
    s.z2mBase = settings.z2mBase;
    s.ntfyTopic = settings.ntfyTopic;
    s.notify = settings.notify;
    for (final e in sb) {
      if (!sabry.any((x) => x.prefix == e.prefix)) {
        sabry.add(e);
        _addSabryDevice(e);
      }
    }
    _saveSabry();
    await saveSettings(s);
  }

  void replacePanel(List<PanelItem> items) {
    panel
      ..clear()
      ..addAll(items);
    _savePanel();
    for (final it in panel) {
      if (it.subTopic.isNotEmpty) _subscribe(it.subTopic);
    }
    notifyListeners();
  }

  void addPanelItems(List<PanelItem> items) {
    var n = DateTime.now().millisecondsSinceEpoch;
    for (final it in items) {
      it.id = '${n++}';
      panel.add(it);
      if (it.subTopic.isNotEmpty) _subscribe(it.subTopic);
    }
    _savePanel();
    notifyListeners();
  }

  List<Device> get sortedDevices {
    final l = devices.values.where((d) => d.hasInfo).toList();
    l.sort((a, b) => a.name.compareTo(b.name));
    return l;
  }
}
