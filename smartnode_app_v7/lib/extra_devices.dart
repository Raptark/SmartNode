part of 'app_state.dart';

// ===================================================================== أجهزة من مشاريع مفتوحة تانية
// كلها بتتكلم MQTT على نفس السيرفر، فبتظهر في "الأجهزة" جنب SmartNode و Tasmota:
//   WLED        شرايط الليد      wled/<اسم>/g (الإضاءة 0-255) · /c (اللون) · /status
//   OpenBeken   أجهزة Tuya بعد تغيير السوفت   <اسم>/<قناة>/get · <اسم>/<قناة>/set · <اسم>/connected
//   Zigbee2MQTT أجهزة Zigbee (حساسات وأباليك ومفاتيح)   zigbee2mqtt/bridge/devices · zigbee2mqtt/<اسم>

/// جهاز اتضاف بإيده (WLED أو OpenBeken بتوبيك مختلف عن الافتراضي)
class ExtraEntry {
  final String kind; // wled | obk
  final String topic;
  final String name;
  ExtraEntry(this.kind, this.topic, this.name);
  Map<String, dynamic> toJson() => {'k': kind, 't': topic, 'n': name};
  static ExtraEntry fromJson(Map<String, dynamic> j) => ExtraEntry('${j['k']}', '${j['t']}', '${j['n']}');
}

extension ExtraDevices on AppState {
  // ------------------------------------------------------------------ تشغيل وحفظ
  void loadExtras() {
    final s = _prefs?.getString('extra');
    if (s == null) return;
    try {
      for (final e in (jsonDecode(s) as List)) {
        final x = ExtraEntry.fromJson(e as Map<String, dynamic>);
        extras.add(x);
        _extraDevice(x.kind, x.topic, x.name);
      }
    } catch (_) {}
  }

  void _saveExtras() => _prefs?.setString('extra', jsonEncode(extras.map((e) => e.toJson()).toList()));

  /// يضيف جهاز WLED أو OpenBeken بإيده
  void addExtra(String kind, String topic, String name) {
    topic = topic.trim().replaceAll(RegExp(r'^/+|/+$'), '');
    if (topic.isEmpty) return;
    extras.removeWhere((e) => e.kind == kind && e.topic == topic);
    extras.add(ExtraEntry(kind, topic, name.trim()));
    _saveExtras();
    final d = _extraDevice(kind, topic, name.trim());
    _extraSubscribeOne(d);
    notifyListeners();
  }

  void removeExtra(Device d) {
    extras.removeWhere((e) => e.topic == d.topic && (d.kind == DeviceKind.wled ? e.kind == 'wled' : e.kind == 'obk'));
    _saveExtras();
  }

  Device _extraDevice(String kind, String topic, String name) {
    final k = kind == 'wled' ? DeviceKind.wled : DeviceKind.obk;
    final id = '${kind}_$topic';
    final d = devices.putIfAbsent(id, () => Device(k, id, name.isEmpty ? (kind == 'wled' ? 'WLED ${topic.split('/').last}' : topic) : name));
    if (name.isNotEmpty) d.name = name;
    d.topic = topic;
    d.hasInfo = true;
    if (k == DeviceKind.wled) {
      d.chip = 'WLED';
      if (d.comp('light') == null) d.comps.add(Comp(id: 'light', type: 'ws2812', name: 'الإضاءة', ctrl: true));
    } else {
      d.chip = 'OpenBeken';
    }
    return d;
  }

  // ------------------------------------------------------------------ الاشتراكات
  void extraSubscribe() {
    // الاكتشاف الأوتوماتيك للتوبيكات الافتراضية
    _subscribe('wled/+/status');
    _subscribe('wled/+/g');
    _subscribe('wled/+/c');
    _subscribe('+/connected');
    _subscribe('+/+/get');
    final z = settings.z2mBase;
    if (z.isNotEmpty) {
      _subscribe('$z/bridge/devices');
      _subscribe('$z/+');
      _subscribe('$z/+/availability');
    }
    for (final d in devices.values) {
      _extraSubscribeOne(d);
    }
  }

  void _extraSubscribeOne(Device d) {
    if (d.kind == DeviceKind.wled && !d.topic.startsWith('wled/')) {
      for (final s in ['status', 'g', 'c']) {
        _subscribe('${d.topic}/$s');
      }
    } else if (d.kind == DeviceKind.obk) {
      _subscribe('${d.topic}/+/get');
      _subscribe('${d.topic}/connected');
    }
  }

  // ------------------------------------------------------------------ الرسايل
  bool extraMessage(String topic, String msg) {
    final z = settings.z2mBase;
    if (z.isNotEmpty && topic.startsWith('$z/')) return _z2mMessage(topic.substring(z.length + 1), msg);
    final p = topic.split('/');
    // WLED: <topic>/status|g|c
    if (p.length >= 2 && (p.last == 'g' || p.last == 'c' || (p.last == 'status' && (p.first == 'wled' || _wledByTopic(p.sublist(0, p.length - 1).join('/')) != null)))) {
      final base = p.sublist(0, p.length - 1).join('/');
      var d = _wledByTopic(base);
      if (d == null) {
        if (p.first != 'wled') return false;
        d = _extraDevice('wled', base, '');
        _logDiscovered(d);
      }
      _wledState(d, p.last, msg);
      return true;
    }
    // OpenBeken: <client>/connected و <client>/<قناة>/get
    if ((p.length == 2 && p[1] == 'connected') || (p.length == 3 && p[2] == 'get')) {
      var d = _obkByTopic(p[0]);
      if (d == null) {
        if (!p[0].toLowerCase().startsWith('obk')) return false;   // الاسم الافتراضي في OpenBeken بيبدأ بـ obk
        d = _extraDevice('obk', p[0], '');
        _logDiscovered(d);
      }
      if (p.length == 2) {
        d.online = msg.toLowerCase() == 'online';
      } else {
        d.online = true;
        _obkChannel(d, p[1], msg);
      }
      return true;
    }
    return false;
  }

  Device? _wledByTopic(String t) {
    for (final d in devices.values) {
      if (d.kind == DeviceKind.wled && d.topic == t) return d;
    }
    return null;
  }

  Device? _obkByTopic(String t) {
    for (final d in devices.values) {
      if (d.kind == DeviceKind.obk && d.topic == t) return d;
    }
    return null;
  }

  void _logDiscovered(Device d) => debugPrint('discovered ${d.kindLabel}: ${d.topic}');

  void _wledState(Device d, String key, String msg) {
    final c = d.comp('light')!;
    final s = Map<String, dynamic>.from(c.state);
    if (key == 'status') {
      d.online = msg.toLowerCase() == 'online';
      return;
    }
    d.online = true;
    if (key == 'g') {
      final g = int.tryParse(msg.trim()) ?? 0;
      s['state'] = g > 0 ? 'ON' : 'OFF';
      if (g > 0) s['brightness'] = (g * 100 / 255).round();
    } else if (key == 'c') {
      s['color'] = msg.trim();
    }
    c.state = s;
  }

  void _obkChannel(Device d, String ch, String msg) {
    final v = msg.trim();
    final cid = 'ch$ch';
    var c = d.comp(cid);
    final isBin = v == '0' || v == '1';
    if (c == null) {
      c = isBin ? Comp(id: cid, type: 'relay', name: 'قناة $ch', ctrl: true) : Comp(id: cid, type: 'sensor', name: 'قناة $ch');
      d.comps.add(c);
      d.comps.sort((a, b) => a.id.compareTo(b.id));
    }
    if (c.type == 'relay') {
      final st = v == '1' ? 'ON' : 'OFF';
      if (c.state['state'] != null && c.state['state'] != st) _logEvent(d, c.name, 'relay', st);
      c.state = {'state': st};
    } else {
      final n = num.tryParse(v);
      c.state = n != null ? {'value': n, 'unit': ''} : {'value': v};
      _record(d, c);
    }
  }

  // ------------------------------------------------------------------ Zigbee2MQTT
  bool _z2mMessage(String rest, String msg) {
    if (rest == 'bridge/devices') {
      _z2mDevices(msg);
      return true;
    }
    if (rest.startsWith('bridge/')) return true;
    final parts = rest.split('/');
    final d = devices['z2m_${parts[0]}'];
    if (d == null) return true;
    if (parts.length == 2 && parts[1] == 'availability') {
      final j = _json(msg);
      d.online = (j?['state'] ?? msg).toString().toLowerCase() == 'online';
      return true;
    }
    if (parts.length != 1) return true;
    final j = _json(msg);
    if (j == null) return true;
    d.online ??= true;
    for (final c in d.comps) {
      final prop = c.id;
      if (!j.containsKey(prop)) continue;
      final v = j[prop];
      switch (c.type) {
        case 'relay':
        case 'dimmer':
          final sw = '$v'.toUpperCase() == 'ON' ? 'ON' : 'OFF';
          if (c.state['state'] != null && c.state['state'] != sw) _logEvent(d, c.name, 'relay', sw);
          c.state = {'state': sw, if (j['brightness'] is num) 'brightness': ((j['brightness'] as num) * 100 / 254).round()};
        case 'door':
          final dr = v == false ? 'ON' : 'OFF'; // contact: true = مقفول
          if (c.state['state'] != null && c.state['state'] != dr) _logEvent(d, c.name, 'door', dr);
          c.state = {'state': dr};
        case 'pir':
        case 'water':
        case 'smoke':
          final bs = v == true ? 'ON' : 'OFF';
          if (c.state['state'] != bs && bs == 'ON') _logEvent(d, c.name, c.type, 'ON');
          c.state = {'state': bs};
        default:
          if (v is num) {
            c.state = {'value': v, 'unit': c.state['unit'] ?? ''};
            _record(d, c);
          }
      }
    }
    return true;
  }

  void _z2mDevices(String msg) {
    List list;
    try {
      list = jsonDecode(msg) as List;
    } catch (_) {
      return;
    }
    for (final x in list) {
      if (x is! Map || x['type'] == 'Coordinator' || x['friendly_name'] == null) continue;
      final name = '${x['friendly_name']}';
      final id = 'z2m_$name';
      final def = x['definition'];
      final d = devices.putIfAbsent(id, () => Device(DeviceKind.z2m, id, name));
      d
        ..topic = name
        ..hasInfo = true
        ..chip = def is Map ? '${def['vendor'] ?? ''} ${def['model'] ?? ''}'.trim() : 'Zigbee';
      if (def is! Map) continue;
      d.comps.clear();
      for (final e in (def['exposes'] as List? ?? [])) {
        _z2mExpose(d, e as Map);
      }
    }
  }

  void _z2mExpose(Device d, Map e) {
    final type = '${e['type']}';
    if (type == 'switch' || type == 'light') {
      final f = (e['features'] as List? ?? []).cast<Map>();
      final st = f.firstWhere((x) => '${x['name']}' == 'state', orElse: () => {});
      if (st.isEmpty) return;
      final dim = f.any((x) => '${x['name']}' == 'brightness');
      final prop = '${st['property'] ?? 'state'}';
      final ep = e['endpoint'] != null ? ' ${e['endpoint']}' : '';
      d.comps.add(Comp(id: prop, type: dim ? 'dimmer' : 'relay', name: (type == 'light' ? 'النور' : 'المفتاح') + ep, ctrl: true));
      return;
    }
    if (type != 'binary' && type != 'numeric') return;
    final prop = '${e['property'] ?? e['name']}';
    const skip = ['linkquality', 'voltage_battery', 'update_available'];
    if (skip.contains(prop)) return;
    if (type == 'binary') {
      const map = {'occupancy': ['pir', 'الحركة'], 'contact': ['door', 'الباب'], 'water_leak': ['water', 'تسريب المياه'], 'smoke': ['smoke', 'الدخان'], 'presence': ['pir', 'التواجد']};
      final m = map[prop];
      if (m != null) d.comps.add(Comp(id: prop, type: m[0], name: m[1]));
      return;
    }
    const names = {
      'temperature': 'الحرارة', 'humidity': 'الرطوبة', 'pressure': 'الضغط', 'illuminance': 'الإضاءة', 'illuminance_lux': 'الإضاءة',
      'power': 'القدرة', 'energy': 'الاستهلاك', 'voltage': 'الجهد', 'current': 'التيار', 'battery': 'البطارية', 'co2': 'ثاني أكسيد الكربون', 'pm25': 'غبار PM2.5',
    };
    if (!names.containsKey(prop)) return;
    d.comps.add(Comp(id: prop, type: 'sensor', name: names[prop]!)..state = {'unit': '${e['unit'] ?? ''}'});
  }

  // ------------------------------------------------------------------ الأوامر
  void extraCommand(Device d, Comp c, String value) {
    final v = value.toUpperCase();
    switch (d.kind) {
      case DeviceKind.wled:
        final n = num.tryParse(value);
        if (value.startsWith('#')) {
          publish('${d.topic}/col', value);
        } else if (n != null) {
          publish(d.topic, '${(n * 2.55).round().clamp(0, 255)}');
        } else if (v == 'RAINBOW') {
          publish('${d.topic}/api', 'FX=9');
        } else {
          publish(d.topic, v == 'TOGGLE' ? 'T' : v);
        }
      case DeviceKind.obk:
        final on = v == 'TOGGLE' ? c.state['state'] != 'ON' : v == 'ON';
        publish('${d.topic}/${c.id.substring(2)}/set', on ? '1' : '0');
      case DeviceKind.z2m:
        final n = num.tryParse(value);
        final body = n != null ? {'brightness': (n * 2.54).round().clamp(0, 254), c.id: 'ON'} : {c.id: v == 'TOGGLE' ? 'TOGGLE' : (v == 'ON' ? 'ON' : 'OFF')};
        publish('${settings.z2mBase}/${d.topic}/set', jsonEncode(body));
      default:
        break;
    }
  }
}
