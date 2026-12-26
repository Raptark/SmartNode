import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../app_state.dart';
import 'catalog.dart';

/// مشروع اتعمل في المصمم (بيتبعت من صفحة المصمم لما توصل للنتيجة)
class MyProject {
  final String id, name, icon, board, boardName;
  final bool ext;
  final DateTime t;
  MyProject({required this.id, required this.name, required this.icon, required this.board, required this.boardName, this.ext = false, DateTime? t})
      : t = t ?? DateTime.now();

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'icon': icon, 'b': board, 'bn': boardName, 'x': ext, 't': t.millisecondsSinceEpoch};
  static MyProject fromJson(Map<String, dynamic> j) => MyProject(
        id: '${j['id']}', name: '${j['name']}', icon: '${j['icon'] ?? '🧩'}', board: '${j['b'] ?? ''}', boardName: '${j['bn'] ?? ''}',
        ext: j['x'] == true, t: DateTime.fromMillisecondsSinceEpoch((j['t'] as num?)?.toInt() ?? 0));
}

/// حالة الشاشة الرئيسية: مشاريعي، والقدرات اللي متشغلة، والسيرفر وأبلكيشناته
class HubState extends ChangeNotifier {
  SharedPreferences? _p;
  final List<MyProject> projects = [];

  /// القدرات اللي المستخدم شغّلها (أو اتشغلت لوحدها حسب المشاريع والأجهزة)
  final Set<String> modules = {};

  String serverHost = '';
  /// حالة كل أبلكيشن على السيرفر: id -> شغال؟
  final Map<String, bool> svcUp = {};
  bool scanning = false;
  String scanMsg = '';
  DateTime? lastCheck;

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    final pj = _p!.getString('hub_projects');
    if (pj != null) {
      try {
        projects.addAll((jsonDecode(pj) as List).map((e) => MyProject.fromJson(e as Map<String, dynamic>)));
      } catch (_) {}
    }
    modules.addAll(_p!.getStringList('hub_modules') ?? const ['devices', 'panel', 'designer', 'flash', 'notify', 'help']);
    if (!(_p!.getBool('hub_help_added') ?? false)) {
      modules.add('help');
      _p!.setBool('hub_help_added', true);
    }
    serverHost = _p!.getString('hub_server') ?? '';
    final up = _p!.getString('hub_svc');
    if (up != null) {
      try {
        (jsonDecode(up) as Map<String, dynamic>).forEach((k, v) => svcUp[k] = v == true);
      } catch (_) {}
    }
    if (serverHost.isNotEmpty) unawaited(checkServer());
  }

  void _save() {
    _p?.setString('hub_projects', jsonEncode(projects.map((e) => e.toJson()).toList()));
    _p?.setStringList('hub_modules', modules.toList());
    _p?.setString('hub_server', serverHost);
    _p?.setString('hub_svc', jsonEncode(svcUp));
  }

  // ------------------------------------------------------------------ مشاريعي
  void addProject(Map<String, dynamic> m) {
    final id = '${m['project'] ?? ''}';
    if (id.isEmpty) return;
    projects.removeWhere((p) => p.id == id && p.board == '${m['board'] ?? ''}');
    projects.insert(
        0,
        MyProject(
            id: id, name: '${m['name'] ?? id}', icon: '${m['icon'] ?? '🧩'}', board: '${m['board'] ?? ''}', boardName: '${m['boardName'] ?? ''}',
            ext: m['ext'] == true));
    if (projects.length > 30) projects.removeRange(30, projects.length);
    // المشروع بيشغّل القدرات اللي محتاجها
    modules.addAll(modulesForProject(id));
    _save();
    notifyListeners();
  }

  void removeProject(MyProject p) {
    projects.remove(p);
    _save();
    notifyListeners();
  }

  // ------------------------------------------------------------------ القدرات
  bool has(String id) => modules.contains(id);

  void toggleModule(String id, bool on) {
    on ? modules.add(id) : modules.remove(id);
    _save();
    notifyListeners();
  }

  /// قدرات بتظهر لوحدها لو الأجهزة نفسها موجودة
  Set<String> get autoModules {
    final s = <String>{};
    for (final d in app.devices.values) {
      if (d.tag == 'gate') s.add('gates');
      switch (d.kind) {
        case DeviceKind.wled:
          s.add('wled');
        case DeviceKind.z2m:
          s.add('zigbee');
        case DeviceKind.tasmota:
        case DeviceKind.obk:
          s.add('tuya');
        default:
          break;
      }
    }
    if (serverHost.isNotEmpty) s.add('server');
    if (svcUp['ha'] == true) s.add('ha');
    if (svcUp['frigate'] == true) s.add('cameras');
    return s;
  }

  Set<String> get activeModules => {...modules, ...autoModules};

  // ------------------------------------------------------------------ السيرفر
  void setServer(String host) {
    serverHost = host.trim().replaceAll(RegExp(r'^https?://'), '').replaceAll(RegExp(r'/.*$'), '');
    svcUp.clear();
    _save();
    notifyListeners();
    if (serverHost.isNotEmpty) unawaited(checkServer());
  }

  String urlOf(ServerApp a) => '${a.https ? 'https' : 'http'}://$serverHost${a.port == 80 ? '' : ':${a.port}'}${a.path}';

  /// الأسرع: نفتح اتصال TCP بالبورت بس
  static Future<bool> _probe(String host, int port, {Duration timeout = const Duration(milliseconds: 1500)}) async {
    try {
      final s = await Socket.connect(host, port, timeout: timeout);
      s.destroy();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// يشوف كل أبلكيشن على السيرفر شغال ولا لأ
  Future<void> checkServer() async {
    if (serverHost.isEmpty) return;
    scanMsg = 'بنشوف الأبلكيشنات...';
    notifyListeners();
    await Future.wait(kServerApps.map((a) async => svcUp[a.id] = await _probe(serverHost, a.port)));
    lastCheck = DateTime.now();
    final n = svcUp.values.where((v) => v).length;
    scanMsg = n == 0 ? 'السيرفر مش بيرد. اتأكد إنك على واي فاي البيت وإن الجهاز شغال.' : '$n أبلكيشن شغالين';
    _save();
    notifyListeners();
  }

  /// يدوّر على السيرفر في شبكة البيت: أي جهاز فاتح بورت Home Assistant (8123) أو MQTT (1883)
  Future<String?> findServer() async {
    scanning = true;
    scanMsg = 'بندوّر في شبكة البيت...';
    notifyListeners();
    try {
      // 1) الأسماء المعروفة
      for (final h in ['smarthome.local', 'homeassistant.local', 'smarthome']) {
        try {
          final r = await InternetAddress.lookup(h).timeout(const Duration(seconds: 2));
          if (r.isNotEmpty && await _probe(r.first.address, 8123)) return _found(r.first.address);
        } catch (_) {}
      }
      // 2) لو سيرفر MQTT في الإعدادات عنوان محلي، غالبًا هو السيرفر
      final h = app.settings.host.trim();
      if (_isLan(h) && (await _probe(h, 8123) || await _probe(h, 80))) return _found(h);
      // 3) نلف على الشبكة كلها (254 عنوان) بالتوازي
      final subnets = <String>{};
      for (final ni in await NetworkInterface.list(type: InternetAddressType.IPv4)) {
        for (final a in ni.addresses) {
          if (_isLan(a.address)) subnets.add(a.address.substring(0, a.address.lastIndexOf('.')));
        }
      }
      for (final sn in subnets) {
        scanMsg = 'بندوّر في $sn.x ...';
        notifyListeners();
        String? hit;
        final ips = List.generate(254, (i) => '$sn.${i + 1}');
        for (var i = 0; i < ips.length && hit == null; i += 48) {
          final batch = ips.sublist(i, (i + 48).clamp(0, ips.length));
          final res = await Future.wait(batch.map((ip) async => await _probe(ip, 8123, timeout: const Duration(milliseconds: 700)) ? ip : null));
          hit = res.firstWhere((e) => e != null, orElse: () => null);
        }
        if (hit != null) return _found(hit);
      }
      scanMsg = 'مالقيتش سيرفر. اكتب الـ IP بنفسك (بيظهر في آخر التركيب).';
      return null;
    } finally {
      scanning = false;
      notifyListeners();
    }
  }

  String _found(String ip) {
    setServer(ip);
    scanMsg = 'لقيت السيرفر: $ip';
    return ip;
  }

  static bool _isLan(String h) =>
      RegExp(r'^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)\d+\.\d+(\.\d+)?$').hasMatch(h);

  /// يربط الأبلكيشن بسيرفر MQTT اللي على السيرفر ده
  Future<void> useServerMqtt(String user, String pass) async {
    final s = Settings.fromJson(app.settings.toJson())
      ..host = serverHost
      ..port = 1883
      ..tls = false
      ..user = user
      ..pass = pass;
    await app.saveSettings(s);
  }

  /// للتأكد إن صفحة أبلكيشن بترد قبل ما نفتحها
  static Future<bool> httpOk(String url) async {
    try {
      final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 3));
      return r.statusCode < 500;
    } catch (_) {
      return false;
    }
  }
}

final hub = HubState();
