// بيتي v9: كل الجديد في ملف واحد.
//   1) العقل: سجل التشغيل، الكهربا، الصيانة، النصايح، المشاهد، السفر، الطوارئ، وفهم الكلام
//   2) الشكل: الأيقونات والأزرار البارزة والزجاج
//   3) الشاشات: البيت المجسم، اسأل بيتك، الطوارئ، الكهربا، الصيانة، التقرير، السفر، كود الضيف،
//      مفاتيح شاشة الموبايل، حساب الأولاد، وضع الكبار، المزيد
// كل حاجة هنا راكبة على app و hub القدام من غير ما تشيل منهم حاجة.
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'app_state.dart';
import 'gate/gate_main.dart';
import 'gate/native.dart';
import 'labels.dart';
import 'main.dart';
import 'panel.dart';
import 'screens/home_shell.dart';
import 'screens/hub_screen.dart';
import 'voice.dart';
import 'widgets/comp_tile.dart';
import 'widgets/rooms.dart';

// =====================================================================================
// 1) العقل
// =====================================================================================

int nowSec() => DateTime.now().millisecondsSinceEpoch ~/ 1000;
String two(int x) => x.toString().padLeft(2, '0');
String hm(DateTime t) => '${t.hour % 12 == 0 ? 12 : t.hour % 12}:${two(t.minute)} ${t.hour < 12 ? 'ص' : 'م'}';
String egp(double v) => v >= 100 ? v.toStringAsFixed(0) : v.toStringAsFixed(v >= 10 ? 1 : 2);
String hoursText(num h) => h < 1 ? '${(h * 60).round()} دقيقة' : '${h >= 10 ? h.round() : h.toStringAsFixed(1)} ساعة';

/// تشغيل أو إطفاء اتسجل
class Sw {
  final int t;
  final String k;
  final bool on;
  Sw(this.t, this.k, this.on);
}

/// مشهد سريع: إيه يشتغل وإيه يتطفي
class QuickScene {
  final String id;
  String name;
  Map<String, String> cmds; // المفتاح ← ON / OFF
  QuickScene(this.id, this.name, this.cmds);
}

/// تذكير صيانة بساعات التشغيل
class Maint {
  String id, title, k;
  int hours, base; // base = إجمالي ثواني التشغيل لما بدأنا نعد
  Maint(this.id, this.title, this.k, this.hours, this.base);
  Map<String, dynamic> toJson() => {'id': id, 't': title, 'k': k, 'h': hours, 'b': base};
  static Maint fromJson(Map<String, dynamic> j) => Maint('${j['id']}', '${j['t']}', '${j['k']}', (j['h'] as num).toInt(), (j['b'] as num?)?.toInt() ?? 0);
}

class GuestCode {
  final String code, name, dev;
  final int until;
  final bool once;
  GuestCode(this.code, this.name, this.dev, this.until, this.once);
  Map<String, dynamic> toJson() => {'c': code, 'n': name, 'd': dev, 'u': until, 'o': once};
  static GuestCode fromJson(Map<String, dynamic> j) => GuestCode('${j['c']}', '${j['n']}', '${j['d']}', (j['u'] as num).toInt(), j['o'] == true);
}

class Tip {
  final String id, title, text;
  final IconData icon;
  final Color color;
  final String? action;
  final void Function(BuildContext context)? run;
  const Tip(this.id, this.icon, this.color, this.title, this.text, {this.action, this.run});
}

/// رد "اسأل بيتك"
class Answer {
  final String text;
  final VoidCallback? undo;
  final String? goLabel;
  final void Function(BuildContext context)? go;
  final Future<String> Function()? confirm; // محتاج موافقة (زي أمر تلقائي بيعيد تشغيل الجهاز)
  final String confirmLabel;
  const Answer(this.text, {this.undo, this.goLabel, this.go, this.confirm, this.confirmLabel = 'أيوه، اعمله'});
}

const kRoomTypes = {
  'living': ('صالة', Icons.weekend), 'bed': ('أوضة نوم', Icons.bed), 'kids': ('أوضة أولاد', Icons.toys), 'kitchen': ('مطبخ', Icons.kitchen),
  'bath': ('حمام', Icons.bathtub), 'office': ('مكتب', Icons.desk), 'hall': ('مدخل أو طرقة', Icons.door_front_door), 'garage': ('جراج', Icons.garage),
  'store': ('محل أو مخزن', Icons.storefront), 'garden': ('جنينة', Icons.yard), 'roof': ('سطح', Icons.roofing), 'other': ('غيره', Icons.meeting_room),
};

String guessRoomType(String name) {
  final n = normAr(name);
  const m = {
    'صال': 'living', 'ريسبشن': 'living', 'ليفنج': 'living', 'معيش': 'living', 'اولاد': 'kids', 'اطفال': 'kids', 'عيال': 'kids', 'نوم': 'bed', 'مطبخ': 'kitchen',
    'حمام': 'bath', 'تواليت': 'bath', 'مكتب': 'office', 'مدخل': 'hall', 'طرق': 'hall', 'سلم': 'hall', 'جراج': 'garage', 'محل': 'store', 'مخزن': 'store', 'جنين': 'garden', 'حديق': 'garden',
    'برا': 'garden', 'سطح': 'roof', 'روف': 'roof', 'بلكون': 'garden',
  };
  for (final e in m.entries) {
    if (n.contains(e.key)) return e.value;
  }
  return 'other';
}

/// شكل الجهاز في البيت المجسم، ومنه بنعرف بيسحب كام
String fxOf(Device d, Comp c) {
  if (d.tag == 'gate') return 'gate';
  if (c.type == 'servo') return RegExp('باب|بواب|door').hasMatch(c.name) ? 'gate' : 'curtain';
  final n = normAr(c.name);
  if (n.contains('كمبيوتر') || n.contains('لابتوب')) return 'pc';
  if (n.contains('نور') || n.contains('لمب')) return 'lamp';
  return switch (guessIcon(c.name, 'switch')) {
    'fan' => 'fan', 'ac' => 'ac', 'heater' || 'heaterw' => 'heater', 'tv' => 'tv', 'curtain' => 'curtain', 'door' || 'lock' || 'garage' || 'gate' => 'gate',
    'pump' || 'valve' => 'pump', 'plug' || 'siren' || 'bell' || 'camera' => 'other', _ => 'lamp',
  };
}

const _fxWatts = {'lamp': 12, 'fan': 60, 'ac': 1300, 'heater': 1500, 'tv': 100, 'curtain': 0, 'gate': 0, 'pump': 750, 'pc': 180, 'other': 60};

class Smart extends ChangeNotifier {
  SharedPreferences? _p;
  final List<Sw> log = [];
  final Map<String, bool> _seen = {};
  final Map<String, int> acc = {}; // ثواني التشغيل اللي الأبلكيشن عدّها (للأجهزة اللي مبتعدّش لوحدها)
  final Map<String, int> watts = {};
  double price = 1.5;
  bool priceSet = false;
  final Map<String, String> roomTypes = {};
  final Map<String, String> compRoom = {};
  final Map<String, QuickScene> scenes = {
    'back': QuickScene('back', 'رجعت البيت', {}), 'film': QuickScene('film', 'سينما', {}), 'night': QuickScene('night', 'نوم', {}), 'out': QuickScene('out', 'خرجت', {}),
  };
  final List<Maint> maint = [];
  final List<GuestCode> guests = [];
  final Map<String, String> sos = {}; // gas / water ← مفتاح المحبس
  final List<List<dynamic>> widgetKeys = []; // [المفتاح، الأمر]
  final Map<String, double> _meter = {}; // قراية عداد الكهربا أول اليوم: يوم|مفتاح
  final Set<String> _hidden = {}; // نصايح اتقفلت النهارده
  bool weekly = true;

  String mode = 'normal'; // normal ، kids ، elder
  String pin = '';
  final Set<String> kidRooms = {};
  final List<String> elderKeys = [];
  String elderPhone = '';

  static String key(Device d, Comp c) => '${d.id}|${c.id}';

  // ------------------------------------------------------------------ تحميل وحفظ
  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    final s = _p!.getString('smart9');
    if (s != null) {
      try {
        _read(jsonDecode(s) as Map<String, dynamic>);
      } catch (e) {
        debugPrint('smart load: $e');
      }
    }
    final l = _p!.getString('smart9log');
    if (l != null) {
      for (final row in l.split('\n')) {
        final f = row.split('\t');
        if (f.length == 3) log.add(Sw(int.tryParse(f[0]) ?? 0, f[1], f[2] == '1'));
      }
    }
    for (final e in log) {
      _seen[e.k] = e.on;
    }
    app.onHist = _mergeHist;
    app.onRoomChanged = _roomChanged;
    app.addListener(_observe);
    askHook = (t) {
      final a = ask(t);
      return a.confirm == null ? a.text : '${a.text}\nافتح "اسأل بيتك" عشان توافق.';
    };
    unawaited(app.notifier.weekly(weekly));
  }

  void _read(Map<String, dynamic> j) {
    (j['acc'] as Map? ?? {}).forEach((k, v) => acc['$k'] = (v as num).toInt());
    (j['watts'] as Map? ?? {}).forEach((k, v) => watts['$k'] = (v as num).toInt());
    (j['types'] as Map? ?? {}).forEach((k, v) => roomTypes['$k'] = '$v');
    (j['croom'] as Map? ?? {}).forEach((k, v) => compRoom['$k'] = '$v');
    (j['sos'] as Map? ?? {}).forEach((k, v) => sos['$k'] = '$v');
    (j['meter'] as Map? ?? {}).forEach((k, v) => _meter['$k'] = (v as num).toDouble());
    (j['scenes'] as Map? ?? {}).forEach((k, v) => scenes['$k']?.cmds = {for (final e in (v as Map).entries) '${e.key}': '${e.value}'});
    maint.addAll((j['maint'] as List? ?? []).map((e) => Maint.fromJson(e as Map<String, dynamic>)));
    guests.addAll((j['guests'] as List? ?? []).map((e) => GuestCode.fromJson(e as Map<String, dynamic>)));
    widgetKeys.addAll((j['wk'] as List? ?? []).map((e) => List<dynamic>.from(e as List)));
    _hidden.addAll((j['hid'] as List? ?? []).map((e) => '$e'));
    price = (j['price'] as num?)?.toDouble() ?? 1.5;
    priceSet = j['ps'] == true;
    weekly = j['weekly'] != false;
    mode = '${j['mode'] ?? 'normal'}';
    pin = '${j['pin'] ?? ''}';
    kidRooms.addAll((j['kr'] as List? ?? []).map((e) => '$e'));
    elderKeys.addAll((j['ek'] as List? ?? []).map((e) => '$e'));
    elderPhone = '${j['ep'] ?? ''}';
  }

  void save() {
    _p?.setString(
        'smart9',
        jsonEncode({
          'acc': acc, 'watts': watts, 'types': roomTypes, 'croom': compRoom, 'sos': sos, 'meter': _meter, 'scenes': {for (final s in scenes.values) s.id: s.cmds},
          'maint': maint.map((e) => e.toJson()).toList(), 'guests': guests.map((e) => e.toJson()).toList(), 'wk': widgetKeys, 'hid': _hidden.toList(),
          'price': price, 'ps': priceSet, 'weekly': weekly, 'mode': mode, 'pin': pin, 'kr': kidRooms.toList(), 'ek': elderKeys, 'ep': elderPhone,
        }));
    notifyListeners();
  }

  Timer? _logT;
  void _saveLog() {
    _logT?.cancel();
    _logT = Timer(const Duration(seconds: 3), () => _p?.setString('smart9log', log.map((e) => '${e.t}\t${e.k}\t${e.on ? 1 : 0}').join('\n')));
  }

  void _roomChanged(String from, String? to) {
    final t = roomTypes.remove(from);
    if (to != null) roomTypes[to] = t ?? guessRoomType(from);
    to == null ? compRoom.removeWhere((k, v) => v == from) : compRoom.updateAll((k, v) => v == from ? to : v);
    if (kidRooms.remove(from) && to != null) kidRooms.add(to);
    save();
  }

  // ------------------------------------------------------------------ مفيد للكل
  List<(Device, Comp)> get controls => app.controllable.where((e) => baseType(e.$2.type) != 'buzzer' && e.$2.type != 'ir_tx').toList();

  (Device, Comp)? find(String k) {
    final i = k.lastIndexOf('|');
    if (i < 0) return null;
    final d = app.devices[k.substring(0, i)];
    final c = d?.comp(k.substring(i + 1));
    return d == null || c == null ? null : (d, c);
  }

  static bool isOn(Comp c) => c.state['state'] == 'ON';

  String roomOf(Device d, Comp c) => compRoom[key(d, c)] ?? app.roomOf(d);
  String typeOf(String room) => roomTypes[room] ?? guessRoomType(room);
  List<(Device, Comp)> inRoom(String room) => controls.where((e) => roomOf(e.$1, e.$2) == room).toList();
  int wattsOf(Device d, Comp c) => watts[key(d, c)] ?? _fxWatts[fxOf(d, c)] ?? 0;

  void turn(Device d, Comp c, bool on) => app.command(d, c, c.type == 'servo' ? (on ? 'OPEN' : 'CLOSE') : (on ? 'ON' : 'OFF'));

  /// ينفذ مجموعة أوامر ويرجع "تراجع"
  VoidCallback apply(Map<String, String> cmds) {
    final before = <String, bool>{};
    cmds.forEach((k, v) {
      final e = find(k);
      if (e == null) return;
      before[k] = isOn(e.$2);
      turn(e.$1, e.$2, v == 'ON');
    });
    return () => before.forEach((k, v) {
          final e = find(k);
          if (e != null) turn(e.$1, e.$2, v);
        });
  }

  // ------------------------------------------------------------------ السجل
  void _add(int t, String k, bool on) {
    var i = log.length;
    while (i > 0 && log[i - 1].t > t) {
      i--;
    }
    for (var j = i - 1; j >= 0 && log[j].t > t - 6; j--) {
      if (log[j].k == k && log[j].on == on) return; // متسجل خلاص
    }
    if (!on) {
      for (var j = i - 1; j >= 0; j--) {
        if (log[j].k != k) continue;
        if (log[j].on) acc[k] = (acc[k] ?? 0) + (t - log[j].t).clamp(0, 86400);
        break;
      }
    }
    log.insert(i, Sw(t, k, on));
    final old = nowSec() - 16 * 86400;
    if (log.length > 6000 || (log.isNotEmpty && log.first.t < old)) log.removeWhere((e) => e.t < old);
    if (log.length > 6000) log.removeRange(0, log.length - 6000);
    _saveLog();
  }

  void _observe() {
    var changed = false;
    for (final (d, c) in controls) {
      if (c.state.isEmpty) continue;
      final k = key(d, c), on = isOn(c);
      if (_seen[k] == on) continue;
      final first = !_seen.containsKey(k);
      _seen[k] = on;
      changed = true;
      if (d.hist != null) continue; // الجهاز بيبعت سجله بنفسه، وأدق
      if (!(first && !on)) _add(nowSec(), k, on);
    }
    for (final d in app.devices.values) {
      for (final c in d.comps) {
        final e = c.state['energy'];
        if (e is num) {
          final mk = '${_day(DateTime.now())}|${key(d, c)}';
          if (!_meter.containsKey(mk)) {
            _meter[mk] = e.toDouble();
            if (_meter.length > 60) _meter.remove(_meter.keys.first);
            changed = true;
          }
        }
      }
    }
    if (changed) notifyListeners();
  }

  void _mergeHist(Device d) {
    for (final e in d.hist ?? const []) {
      if (e is List && e.length >= 3 && e[0] is num) _add((e[0] as num).toInt(), '${d.id}|${e[1]}', e[2] == 1);
    }
    notifyListeners();
  }

  static String _day(DateTime t) => '${t.year}-${two(t.month)}-${two(t.day)}';

  /// حالة كل مفتاح في لحظة معينة
  Map<String, bool> stateAt(int t) {
    final m = <String, bool>{};
    for (final e in log) {
      if (e.t > t) break;
      m[e.k] = e.on;
    }
    return m;
  }

  /// ثواني التشغيل بين وقتين
  int secondsOn(String k, int from, int to) {
    var on = false, start = from, sum = 0;
    for (final e in log) {
      if (e.k != k) continue;
      if (e.t <= from) {
        on = e.on;
        continue;
      }
      if (e.t >= to) break;
      if (e.on && !on) {
        start = e.t;
        on = true;
      } else if (!e.on && on) {
        sum += e.t - start;
        on = false;
      }
    }
    if (on) sum += to - start;
    return max(0, sum);
  }

  int? onSince(String k) {
    for (final e in log.reversed) {
      if (e.k == k) return e.on ? e.t : null;
    }
    return null;
  }

  /// إجمالي ساعات التشغيل: من عدّاد الجهاز نفسه لو موجود، وإلا من اللي الأبلكيشن شافه
  int totalOn(String k) {
    final e = find(k);
    if (e != null && e.$1.stats.containsKey(e.$2.id)) return e.$1.stats[e.$2.id]!;
    final s = onSince(k);
    return (acc[k] ?? 0) + (s == null ? 0 : nowSec() - s);
  }

  // ------------------------------------------------------------------ الكهربا
  /// أول عداد حقيقي (PZEM) لو موجود
  (Device, Comp)? get meter {
    for (final d in app.sortedDevices) {
      for (final c in d.comps) {
        if (c.state['power'] is num) return (d, c);
      }
    }
    return null;
  }

  double get wattsNow {
    final m = meter;
    if (m != null) return (m.$2.state['power'] as num).toDouble();
    return controls.where((e) => isOn(e.$2)).fold(0.0, (s, e) => s + wattsOf(e.$1, e.$2));
  }

  double kwh(String k, int from, int to) {
    final e = find(k);
    return e == null ? 0 : secondsOn(k, from, to) / 3600 * wattsOf(e.$1, e.$2) / 1000;
  }

  double totalKwh(int from, int to) => controls.fold(0.0, (s, e) => s + kwh(key(e.$1, e.$2), from, to));

  /// استهلاك النهارده من العداد الحقيقي
  double? get meterToday {
    final m = meter, e = m?.$2.state['energy'];
    if (m == null || e is! num) return null;
    final base = _meter['${_day(DateTime.now())}|${key(m.$1, m.$2)}'];
    return base == null || e < base ? null : e - base;
  }

  static int dayStart([int back = 0]) {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day - back).millisecondsSinceEpoch ~/ 1000;
  }

  // ------------------------------------------------------------------ المشاهد
  VoidCallback? runScene(String id) {
    final s = scenes[id];
    if (s == null || s.cmds.isEmpty) return null;
    return apply(s.cmds);
  }

  /// اقتراح أول مرة: النور حسب المشهد، والحاجات التقيلة تتطفي في الخروج والنوم
  Map<String, String> suggest(String id) {
    final m = <String, String>{};
    for (final (d, c) in controls) {
      final fx = fxOf(d, c), k = key(d, c), living = typeOf(roomOf(d, c)) == 'living';
      if (fx == 'gate' || fx == 'curtain' || fx == 'pump') continue;
      if (id == 'out' && (fx != 'other')) m[k] = 'OFF';
      if (id == 'night' && (fx == 'lamp' || fx == 'tv')) m[k] = 'OFF';
      if (id == 'back' && fx == 'lamp' && living) m[k] = 'ON';
      if (id == 'film' && fx == 'lamp' && living) m[k] = 'OFF';
      if (id == 'film' && fx == 'tv') m[k] = 'ON';
    }
    return m;
  }

  // ------------------------------------------------------------------ وضع السفر (بيتنفذ على الأجهزة نفسها)
  List<Device> get awayDevices => app.sortedDevices.where((d) => d.kind == DeviceKind.smartnode && d.away != null).toList();
  bool get awayOn => awayDevices.any((d) => d.away?['on'] == true);

  void setAway(bool on, Set<String> keys, int from, int to) {
    for (final d in awayDevices) {
      final ids = [for (final k in keys) if (k.startsWith('${d.id}|')) k.substring(d.id.length + 1)];
      if (on && ids.isEmpty && d.away?['on'] != true) continue;
      app.publish('${app.settings.prefix}/${d.topic}/away/set', jsonEncode({'on': on && ids.isNotEmpty, 'c': ids.isEmpty ? (d.away?['c'] ?? []) : ids, 'from': from, 'to': to}));
    }
  }

  // ------------------------------------------------------------------ النصايح
  bool hideTip(String id) {
    _hidden.removeWhere((h) => !h.startsWith(_day(DateTime.now())));
    final r = _hidden.add('${_day(DateTime.now())}|$id');
    save();
    return r;
  }

  List<Tip> get tips {
    final out = <Tip>[], now = DateTime.now(), t = nowSec();
    if (app.frozen) {
      out.add(Tip('frozen', Icons.lock, kRed, 'المفاتيح مقفولة عشان الغاز', 'لما تتأكد إن الريحة راحت، افتحها من الطوارئ.', action: 'الطوارئ', run: (c) => openSos(c)));
    }
    for (final (d, c) in controls) {
      if (!isOn(c)) continue;
      final k = key(d, c), s = onSince(k), fx = fxOf(d, c);
      if (s == null) continue;
      final h = (t - s) / 3600, lim = switch (fx) { 'heater' => 2, 'pump' => 1, _ => 0 };
      if (lim > 0 && h >= lim) {
        out.add(Tip('long|$k', Icons.local_fire_department, kOrange, '${c.name} شغال من ${hoursText(h)}', 'بيسحب حوالي ${wattsOf(d, c)} وات. لو نسيته، اطفيه من هنا.', action: 'اطفيه', run: (_) => turn(d, c, false)));
      }
    }
    if (now.hour >= 9 && now.hour < 16) {
      final l = controls.where((e) => isOn(e.$2) && fxOf(e.$1, e.$2) == 'lamp' && (t - (onSince(key(e.$1, e.$2)) ?? t)) > 7200).toList();
      if (l.length >= 2) {
        out.add(Tip('day', Icons.wb_sunny, Colors.amber, '${l.length} لمبات منوّرين في عز النهار', l.take(3).map((e) => e.$2.name).join('، '), action: 'اطفيهم', run: (_) => apply({for (final e in l) key(e.$1, e.$2): 'OFF'})));
      }
    }
    for (final m in maint) {
      final h = (totalOn(m.k) - m.base) / 3600;
      if (h >= m.hours) out.add(Tip('mt|${m.id}', Icons.build, Colors.lightBlueAccent, m.title, 'عدّى ${h.round()} ساعة تشغيل من آخر مرة.', action: 'افتح', run: (c) => pushPage(c, 'الصيانة', const MaintScreen())));
    }
    final h = app.settings.host;
    if ((h.contains('broker.hivemq.com') || h.contains('broker.emqx.io')) && app.settings.prefix == 'smarthome') {
      out.add(Tip('prefix', Icons.shield, kRed, 'أي حد يقدر يتحكم في أجهزتك', 'إنت على سيرفر عام بالـ Prefix الافتراضي. غيّره لكلمة محدش يخمنها.', action: 'غيّره', run: openSettings));
    }
    if (app.connected || app.conn == ConnState.on) {
      final off = app.sortedDevices.where((d) => d.online == false).toList();
      if (off.isNotEmpty) out.add(Tip('off', Icons.wifi_off, Colors.amber, off.length == 1 ? '${off.first.name} مش متصل' : '${off.length} أجهزة مش متصلة', 'اتأكد من الكهربا والواي فاي عندهم.', action: 'شوفهم', run: (c) => HomeShell.of(c)?.goTo(1)));
    }
    if (app.rooms.isEmpty && app.sortedDevices.isNotEmpty) {
      out.add(Tip('rooms', Icons.home_work, kGreen, 'خلّي البيت المجسم يبقى بيتك', 'اختار غرفك وحط كل جهاز في غرفته، والبيت هيترسم عليها.', action: 'رتّبه', run: (c) => pushPage(c, 'رتّب بيتك', const HouseSetupScreen())));
    }
    if (awayOn) out.add(Tip('away', Icons.flight, Colors.lightBlueAccent, 'وضع السفر شغال', 'النور بيفتح ويقفل لوحده في الوقت اللي اخترته.', action: 'اقفله', run: (_) => setAway(false, {}, 1080, 1410)));
    final day = _day(now);
    return out.where((x) => !_hidden.contains('$day|${x.id}')).toList();
  }

  // ------------------------------------------------------------------ حساب الأولاد ووضع الكبار
  static String hash(String s) => sha256.convert(utf8.encode('bayti9:$s')).toString();
  bool checkPin(String s) => pin.isEmpty || hash(s) == pin;
  void setMode(String m) {
    mode = m;
    save();
  }

  // ------------------------------------------------------------------ مفاتيح شاشة الموبايل
  Future<void> pushWidget() async {
    final btns = <Map<String, dynamic>>[];
    for (final w in widgetKeys) {
      final k = '${w[0]}', cmd = '${w[1]}';
      var name = '', msgs = <(String, String)>[];
      if (k.startsWith('scene:')) {
        final s = scenes[k.substring(6)];
        if (s == null) continue;
        name = s.name;
        msgs = app.messagesFor(() => apply(s.cmds));
      } else {
        final e = find(k);
        if (e == null) continue;
        name = e.$2.name;
        msgs = app.messagesFor(() => app.command(e.$1, e.$2, cmd));
      }
      if (msgs.isNotEmpty) btns.add({'n': name, 'm': [for (final m in msgs) [m.$1, m.$2]]});
    }
    final s = app.settings;
    await Native.setWidget(jsonEncode({'host': s.host, 'port': s.port, 'tls': s.tls, 'user': s.user, 'pass': s.pass, 'b': btns}));
  }

  // ------------------------------------------------------------------ اسأل بيتك
  static const _rn = {'الصبح': 7, 'الضهر': 13, 'العصر': 16, 'المغرب': 18, 'العشا': 20, 'بالليل': 23};

  Answer ask(String q) {
    final s = ' ${normAr(q).replaceAllMapped(RegExp('[٠-٩]'), (m) => '${'٠١٢٣٤٥٦٧٨٩'.indexOf(m[0]!)}')} ';
    bool has(List<String> l) => l.any((x) => s.contains(x));
    final num0 = RegExp(r'\d+').firstMatch(s), n = num0 == null ? null : int.parse(num0[0]!);
    if (s.trim().isEmpty) return const Answer('مسمعتش حاجة.');
    if (RegExp('^ (لما|كل ما|اول ما|كل يوم|الساعه) ').hasMatch(s)) return _askRule(s, n);

    if (has(['ريحه غاز', 'حريق', 'نار ', 'ماسوره', 'طوارئ', 'حرامي'])) {
      final kind = has(['غاز']) ? 'gas' : has(['ماسوره']) ? 'water' : has(['حرامي']) ? 'thief' : has(['حريق', 'نار ']) ? 'fire' : null;
      return Answer('لو فيه خطر دلوقتي، افتح الطوارئ على طول.', goLabel: 'الطوارئ', go: (c) => openSos(c, kind: kind));
    }
    if (has(['ايه اللي شغال', 'ايه شغال', 'مين شغال', 'شغال ايه', 'ايه منور'])) {
      final l = controls.where((e) => isOn(e.$2)).toList();
      return Answer(l.isEmpty ? 'مفيش حاجة شغالة.' : '${l.length} شغالين: ${l.take(8).map((e) => e.$2.name + (roomOf(e.$1, e.$2).isEmpty ? '' : ' (${roomOf(e.$1, e.$2)})')).join('، ')}.');
    }
    if (has(['كهربا', 'بيسحب', 'فاتوره', 'استهلاك'])) {
      return Answer('بيسحب حوالي ${wattsNow.round()} وات، يعني ${egp(wattsNow / 1000 * price)} جنيه في الساعة.', goLabel: 'التفاصيل', go: (c) => pushPage(c, 'الكهربا', const PowerScreen()));
    }
    if (has(['تقرير', 'الاسبوع'])) return Answer('التقرير الأسبوعي جاهز.', goLabel: 'افتحه', go: (c) => pushPage(c, 'تقرير الأسبوع', const ReportScreen()));
    if (has(['كود ضيف', 'كود للضيف', 'ضيف جاي'])) return Answer('هعملك كود مؤقت للبوابة.', goLabel: 'كود الضيف', go: (c) => pushPage(c, 'كود الضيف', const GuestScreen()));
    if (has(['مين فتح', 'اخر واحد فتح'])) {
      final e = app.events.where((e) => baseType(e.type) == 'rfid' || e.comp == 'القارئ' || e.comp.contains('باب')).take(3).toList();
      return Answer(e.isEmpty ? 'مفيش دخول متسجل.' : e.map((x) => '${hm(x.t)}: ${x.comp} ${eventText(x.type, x.ev)}').join('\n'), goLabel: 'كل الأحداث', go: openEvents);
    }
    if (has(['مسافر', 'وضع السفر'])) return Answer('وضع السفر بينوّر ويطفي لوحده كأنكم موجودين.', goLabel: 'وضع السفر', go: (c) => pushPage(c, 'وضع السفر', const AwayScreen()));

    // المشاهد السريعة
    String? sc;
    if (has([' نازل', ' خارج', ' خرجت', 'انا ماشي'])) sc = 'out';
    if (has(['هنام', 'تصبح', 'وضع النوم'])) sc = 'night';
    if (has(['رجعت', 'وصلت البيت'])) sc = 'back';
    if (has(['سينما', 'فيلم'])) sc = 'film';
    if (sc != null) {
      final u = runScene(sc), sn = scenes[sc]!, id = sc;
      if (u != null) return Answer('شغّلت مشهد "${sn.name}" (${sn.cmds.length} حاجة).', undo: u);
      return Answer('مشهد "${sn.name}" لسه فاضي. اختار إيه يشتغل وإيه يتطفي.', goLabel: 'ظبّطه', go: (c) => editScene(c, id));
    }

    // غرفة + نوع + رقم
    // "نور" في أول الجملة أمر، وفي نصها اسم اللمبة. والسؤال (شغال؟ مطفي؟) عمره ما بينفّذ حاجة
    final asking = RegExp(r' (هل|شغال|شغاله|شغالين|منور|منوره|مطفي|مطفيه|مفتوح|مفتوحه|مقفول|مقفوله|كام|ليه|امتي|مين) ').hasMatch(s);
    final lit = RegExp(r'^ (و|يا بيتي )?(نور|نورلي|نورلنا) ').hasMatch(s);
    final off = !asking && has(['طف', 'اقفل', ' قفل', 'وقف', 'بطل']), on = !asking && !off && (lit || has(['شغل', 'افتح', 'نورلي', 'ولع', ' فتح', ' خلي']));
    final rooms = app.rooms.where((r) => wordsAr(r).where((w) => w.length > 2 && !const ['اوضه', 'غرفه'].contains(w)).any((w) => s.contains(w))).toList();
    final fx = has(['نور', 'لمب', 'نجف', 'ليد']) ? 'lamp' : has(['تكييف', 'تكيف']) ? 'ac' : has(['مروح', 'شفاط']) ? 'fan' : has(['سخان', 'دفاي']) ? 'heater' : has(['ستار', 'شيش']) ? 'curtain' : has(['بواب', 'جراج']) ? 'gate' : has(['موتور', ' ري', 'الري']) ? 'pump' : has(['تلفزيون', 'تليفزيون', 'شاشه']) ? 'tv' : null;
    final all = has([' كله ', 'كل حاجه', 'كل النور', 'كل الانوار']);
    if (asking && (rooms.isNotEmpty || fx != null) && !has([' كام '])) {
      final l = controls.where((e) => (rooms.isEmpty || rooms.contains(roomOf(e.$1, e.$2))) && (fx == null || fxOf(e.$1, e.$2) == fx)).toList();
      if (l.isNotEmpty) return Answer(l.take(8).map((e) => '${e.$2.name}: ${fxOf(e.$1, e.$2) == 'gate' ? (isOn(e.$2) ? 'مفتوح' : 'مقفول') : (isOn(e.$2) ? 'شغال' : 'مطفي')}').join('\n'));
    }
    if (has(['حراره', 'رطوبه']) && !app.devices.values.any((d) => d.comps.any((c) => c.state['temperature'] != null || c.state['humidity'] != null))) return const Answer('مفيش حساس حرارة متوصل. ضيف DHT22 لأي جهاز من المصمم وهقولك.');
    if (!asking && (on || off || n != null) && (rooms.isNotEmpty || (all && fx != null))) {
      var l = controls.where((e) => (rooms.isEmpty || rooms.contains(roomOf(e.$1, e.$2))) && (fx == null || fxOf(e.$1, e.$2) == fx)).toList();
      if (fx == null) l = l.where((e) => fxOf(e.$1, e.$2) != 'gate').toList(); // "طفي الصالة" ميفتحش بوابات
      // لو ذكر اسم بعينه (النجفة) ناخده هو بس
      final said = wordsAr(q), named = l.where((e) => scoreName(said.where((w) => !rooms.any((r) => wordsAr(r).contains(w)) && w != 'نور').toList(), e.$2.name) >= 3).toList();
      if (named.isNotEmpty) l = named;
      if (l.isNotEmpty) {
        final before = {for (final e in l) key(e.$1, e.$2): isOn(e.$2)};
        final level = n != null && !off && n <= 100 && l.any((e) => baseType(e.$2.type) == 'dimmer');
        for (final (d, c) in l) {
          level && baseType(c.type) == 'dimmer' ? app.command(d, c, '$n') : turn(d, c, !off);
        }
        final what = l.length > 3 ? '${l.length} أجهزة' : l.map((e) => e.$2.name).join(' و');
        return Answer('${off ? (fx == 'gate' || fx == 'curtain' ? 'قفلت' : 'طفيت') : (fx == 'gate' || fx == 'curtain' ? 'فتحت' : 'شغّلت')} $what${rooms.isEmpty ? '' : ' في ${rooms.join(' و')}'}${level ? ' على $n%' : ''}.',
            undo: () => before.forEach((k, v) {
                  final e = find(k);
                  if (e != null) turn(e.$1, e.$2, v);
                }));
      }
      return Answer('مفيش ${fx == null ? 'أجهزة' : 'حاجة بالوصف ده'}${rooms.isEmpty ? '' : ' في ${rooms.first}'}. حط كل جهاز في غرفته الأول.', goLabel: 'رتّب بيتك', go: (c) => pushPage(c, 'رتّب بيتك', const HouseSetupScreen()));
    }
    // الباقي زي الأوامر الصوتية القديمة بالظبط (الأسماء، والمشاهد بتاعة لوحتي، و"الحرارة كام")
    final snap = {for (final e in controls) key(e.$1, e.$2): isOn(e.$2)};
    final r = runVoiceCommand(lit ? 'شغل ${normAr(q).replaceFirst(RegExp(r'^(و|يا بيتي )?(نور|نورلي|نورلنا) '), '')}' : q);
    final did = r.startsWith('شغّلت') || r.startsWith('طفيت') || r.startsWith('عكست');
    return Answer(r, undo: did && !r.contains('مشهد') ? () => snap.forEach((k, v) {
      final e = find(k);
      if (e != null && fxOf(e.$1, e.$2) != 'gate' && isOn(e.$2) != v) turn(e.$1, e.$2, v);
    }) : null);
  }

  /// "لما حد يتحرك في الجراج نوّر الجراج" · "كل يوم الساعة 6 نوّر الجنينة"
  Answer _askRule(String s, int? n) {
    bool has(List<String> l) => l.any((x) => s.contains(x));
    final cmd = has(['طف', 'اقفل', ' قفل', 'وقف']) ? 'OFF' : 'ON';
    // اللي هيشتغل: من أول كلمة الأمر
    final m = RegExp('(نور|ولع|شغل|افتح|طف|اطف|اقفل|قفل|وقف)').allMatches(s).lastOrNull;
    final tail = m == null ? s : s.substring(m.start), headS = m == null ? s : s.substring(0, m.start);
    final said = wordsAr(tail);
    (Device, Comp)? target;
    var best = 1;
    for (final (d, c) in controls) {
      if (d.kind != DeviceKind.smartnode || d.tag == 'gate') continue;
      final room = roomOf(d, c), sc = scoreName(said, c.name) * 2 + scoreName(said, d.name) + (room.isEmpty ? 0 : scoreName(said, room) * 2) + (fxOf(d, c) == 'lamp' && tail.contains('نور') ? 1 : 0);
      if (sc > best) {
        best = sc;
        target = (d, c);
      }
    }
    if (target == null) return const Answer('مش عارف أنهي جهاز. قول اسمه، زي: "كل يوم الساعة 6 نوّر الجنينة". الأوامر التلقائية بتتعمل على أجهزة SmartNode.');
    final (d, c) = target;
    final act = '${cmd == 'ON' ? 'شغّل' : 'اطفي'} ${c.name}';
    if (d.fw.compareTo('0.2') < 0 && d.fw.isNotEmpty) return Answer('سوفت ${d.name} قديم. حدّثه الأول.');

    // بميعاد
    int? hour, minute = 0;
    final hasClock = headS.contains('الساعه') || headS.contains('كل يوم') || s.contains('الساعه');
    if (hasClock && n != null && n <= 24) {
      hour = n;
      if (s.contains('ونص')) minute = 30;
      if (s.contains('وربع')) minute = 15;
      final pm = has(['بالليل', 'المغرب', 'العصر', 'الضهر', 'العشا', ' م ', 'مساء']) && !(n == 12 && has(['بالليل']));
      if (pm && hour < 12) hour += 12;
      if (n == 12 && has(['بالليل'])) hour = 0;
    } else {
      for (final e in _rn.entries) {
        if (s.contains(normAr(e.key))) hour = e.value;
      }
    }
    // بحساس على نفس البوردة
    String? ev;
    Comp? src;
    Comp? sensor(bool Function(Comp) f) => d.comps.where(f).firstOrNull;
    String need = '';
    if (hour == null) {
      if (has(['تحرك', 'حركه', 'حد يعدي', 'يعدي'])) {
        src = sensor((x) => baseType(x.type) == 'pir');
        ev = 'ON';
        need = 'حساس حركة';
      } else if (has(['ضلم', 'تضلم'])) {
        src = sensor((x) => x.type == 'ldr');
        ev = 'LOW';
        need = 'حساس ضوء';
        if (src == null) hour = 18; // من غير حساس: بميعاد المغرب
      } else if (has(['غاز'])) {
        src = sensor((x) => x.type == 'gas');
        ev = 'HIGH';
        need = 'حساس غاز';
      } else if (has(['مايه', 'ميه', 'مياه'])) {
        src = sensor((x) => x.type == 'water');
        ev = 'ON';
        need = 'حساس مية';
      } else if (has(['الباب', 'الشباك'])) {
        src = sensor((x) => x.type == 'door' || x.type == 'reed');
        ev = s.contains('يتقفل') ? 'OFF' : 'ON';
        need = 'حساس باب';
      } else if (has(['زرار', 'ادوس'])) {
        src = sensor((x) => x.type == 'button');
        ev = 'PRESS';
        need = 'زرار';
      } else {
        return const Answer('مفهمتش "إمتى". جرّب: "لما حد يتحرك..."، "لما الدنيا تضلم..."، أو "كل يوم الساعة 7 بالليل...".');
      }
      if (src == null && hour == null) return Answer('"${d.name}" مفيهوش $need. الأمر التلقائي محتاج الحساس والجهاز على نفس البوردة. لو على بوردتين، اعمله من Home Assistant أو Node-RED في سيرفري.');
    }
    final h2 = hour, when = src != null ? 'لما ${src.name}: ${eventText(src.type, ev!)}' : 'كل يوم الساعة ${hm(DateTime(2026, 1, 1, h2!, minute!))}';
    final note = need == 'حساس ضوء' && src == null ? ' (مفيش حساس ضوء على البوردة، فهيبقى بميعاد)' : '';
    return Answer('$when، $act$note.\nالجهاز هيعيد التشغيل ثواني عشان يحفظ الأمر.', confirm: () async {
      final cfg = await fetchConfig(d);
      if (cfg == null) return '${d.name} مردّش. اتأكد إنه متصل وجرّب تاني.';
      if (src != null) {
        final rules = List<dynamic>.from(cfg['rules'] as List? ?? []);
        if (rules.any((r) => r is Map && r['when'] == src!.id && r['event'] == ev && r['do'] == c.id && r['cmd'] == cmd)) return 'الأمر ده موجود خلاص.';
        rules.add({'when': src.id, 'event': ev, 'do': c.id, 'cmd': cmd});
        app.sendConfig(d, {'rules': rules});
      } else {
        final sch = List<dynamic>.from(cfg['schedules'] as List? ?? []);
        sch.add({'time': '${two(h2!)}:${two(minute!)}', 'days': '0123456', 'do': c.id, 'cmd': cmd});
        app.sendConfig(d, {'schedules': sch});
      }
      return 'تمام، الأمر اتبعت لـ ${d.name}. هتلاقيه في صفحة الجهاز.';
    });
  }

  /// يطلب إعدادات الجهاز ويستنى الرد
  Future<Map<String, dynamic>?> fetchConfig(Device d) async {
    d.config = null;
    app.requestConfig(d);
    for (var i = 0; i < 40; i++) {
      await Future.delayed(const Duration(milliseconds: 200));
      if (d.config != null) return d.config;
    }
    return null;
  }
}

final smart = Smart();

// =====================================================================================
// 2) الشكل: زجاج لامع وأزرار بتغطس
// =====================================================================================

const kGlow = {
  'green': [Color(0xFF6FF0AB), Color(0xFF0B8F49)], 'amber': [Color(0xFFFFE08A), Color(0xFFD98206)], 'red': [Color(0xFFFF9D9F), Color(0xFFC9222A)],
  'sky': [Color(0xFF9BE4FF), Color(0xFF0474AD)], 'pink': [Color(0xFFFF9AD0), Color(0xFFB52A78)], 'navy': [Color(0xFF8FA9D4), Color(0xFF28406D)], 'off': [Color(0xFF6E7F97), Color(0xFF2B3A50)],
};

/// تدريج لامع من أي لون
List<Color> glowOf(Color c) => [Color.lerp(c, Colors.white, .45)!, Color.lerp(c, Colors.black, .32)!];

class GlossIcon extends StatelessWidget {
  final IconData icon;
  final List<Color> colors;
  final double size;
  const GlossIcon(this.icon, this.colors, {super.key, this.size = 46});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * .35),
          gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: colors),
          boxShadow: [BoxShadow(color: colors.last.withValues(alpha: .5), blurRadius: 14, spreadRadius: -4, offset: const Offset(0, 9))],
        ),
        child: Stack(alignment: Alignment.center, children: [
          Positioned(
            top: size * .06,
            left: size * .08,
            right: size * .08,
            height: size * .42,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.vertical(top: Radius.circular(size * .28), bottom: Radius.elliptical(size, size * .4)),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white.withValues(alpha: .55), Colors.white.withValues(alpha: 0)]),
              ),
            ),
          ),
          Icon(icon, size: size * .5, color: Colors.white, shadows: const [Shadow(color: Colors.black38, blurRadius: 3, offset: Offset(0, 2))]),
        ]),
      );
}

/// زرار بارز بيغطس لما تدوس
class PressButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final Color color;
  final bool ghost;
  const PressButton(this.label, {super.key, this.icon, this.onTap, this.color = kGreen, this.ghost = false});

  @override
  State<PressButton> createState() => _PressButtonState();
}

class _PressButtonState extends State<PressButton> {
  bool down = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.ghost ? const Color(0xFF3A4A61) : widget.color;
    final fg = widget.ghost || widget.color.computeLuminance() < .3 ? Colors.white : const Color(0xFF04210F);
    return Semantics(
      button: true,
      child: GestureDetector(
        onTapDown: (_) => setState(() => down = true),
        onTapCancel: () => setState(() => down = false),
        onTapUp: (_) => setState(() => down = false),
        onTap: widget.onTap == null
            ? null
            : () {
                HapticFeedback.lightImpact();
                widget.onTap!();
              },
        child: Opacity(
          opacity: widget.onTap == null ? .5 : 1,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 80),
            margin: EdgeInsets.only(top: down ? 4 : 0, bottom: down ? 1 : 5),
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(c, Colors.white, .32)!, c]),
              boxShadow: [BoxShadow(color: Color.lerp(c, Colors.black, .45)!, offset: Offset(0, down ? 1 : 5)), if (!down) BoxShadow(color: c.withValues(alpha: .28), blurRadius: 18, offset: const Offset(0, 12))],
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
              if (widget.icon != null) ...[Icon(widget.icon, size: 20, color: fg), const SizedBox(width: 8)],
              Flexible(child: Text(widget.label, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: fg))),
            ]),
          ),
        ),
      ),
    );
  }
}

class Glass extends StatelessWidget {
  final Widget child;
  final Color? tint;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  const Glass({super.key, required this.child, this.tint, this.padding = const EdgeInsets.all(14), this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = tint;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: t == null ? const [Color(0x26FFFFFF), Color(0x0DFFFFFF)] : [t.withValues(alpha: .3), t.withValues(alpha: .08)]),
        border: Border.all(color: t == null ? kLine : t.withValues(alpha: .5)),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 20, offset: Offset(0, 10))],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(borderRadius: BorderRadius.circular(24), onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
  }
}

const _muted = TextStyle(fontSize: 12.5, color: Colors.white60, height: 1.5);
const _h3 = TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.4);
Widget _gap([double h = 12]) => SizedBox(height: h, width: h);
void _snack(BuildContext c, String t, {VoidCallback? undo}) {
  final m = ScaffoldMessenger.of(c);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(content: Text(t), action: undo == null ? null : SnackBarAction(label: 'تراجع', textColor: kGreen, onPressed: undo)));
}

Widget _page(List<Widget> children, {EdgeInsets padding = const EdgeInsets.fromLTRB(14, 6, 14, 30)}) => ListView.separated(padding: padding, itemCount: children.length, separatorBuilder: (_, __) => _gap(), itemBuilder: (_, i) => children[i]);

List<Color> _fxGlow(String fx, bool on) => kGlow[!on ? 'off' : switch (fx) { 'lamp' => 'amber', 'ac' || 'fan' => 'sky', 'heater' => 'red', 'curtain' => 'pink', 'gate' => 'green', _ => 'navy' }]!;
IconData fxIcon(String fx) => switch (fx) {
      'lamp' => Icons.lightbulb, 'ac' => Icons.ac_unit, 'fan' => Icons.air, 'heater' => Icons.hot_tub, 'tv' => Icons.tv, 'curtain' => Icons.curtains, 'gate' => Icons.garage, 'pump' => Icons.water_drop, 'pc' => Icons.computer, _ => Icons.power,
    };

/// اختار جهاز من أجهزتك
Future<String?> pickControl(BuildContext context, {String title = 'اختار', bool Function(Device, Comp)? where, bool none = false, bool scenes = false}) => showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * .7),
          child: ListView(shrinkWrap: true, children: [
            ListTile(title: Text(title, style: _h3)),
            if (none) ListTile(leading: const Icon(Icons.block), title: const Text('مفيش'), onTap: () => Navigator.pop(c, '')),
            if (scenes)
              for (final s in smart.scenes.values.where((s) => s.cmds.isNotEmpty)) ListTile(leading: const Icon(Icons.auto_awesome), title: Text('مشهد ${s.name}'), onTap: () => Navigator.pop(c, 'scene:${s.id}')),
            for (final (d, x) in smart.controls.where((e) => where?.call(e.$1, e.$2) ?? true))
              ListTile(
                leading: Icon(fxIcon(fxOf(d, x))),
                title: Text(x.name),
                subtitle: Text([smart.roomOf(d, x), d.name].where((e) => e.isNotEmpty).join(' · '), style: _muted),
                onTap: () => Navigator.pop(c, Smart.key(d, x)),
              ),
            if (smart.controls.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Text('مفيش أجهزة ظاهرة. اتأكد إن الأبلكيشن متصل بالسيرفر.', style: _muted)),
          ]),
        ),
      ),
    );

// =====================================================================================
// 3) الشاشات
// =====================================================================================

/// بنرجّع البيت لساعة فاتت: (كام يوم ورا، الساعة) أو null = دلوقتي
final houseReplay = ValueNotifier<(int, double)?>(null);
final houseFocus = ValueNotifier<String?>(null);
final houseAlarm = ValueNotifier<String?>(null);
final houseOn = ValueNotifier<bool>(true); // بيقف لما تبقى في تبويب تاني (توفير بطارية)

List<Color> skyAt(double h) {
  const k = [(0.0, 0xFF050B1A, 0xFF0F2344), (5.0, 0xFF0A1634, 0xFF1C3560), (6.4, 0xFF2A4A86, 0xFFFF9D63), (8.0, 0xFF3F86CF, 0xFFA9D8F2), (15.5, 0xFF2F7CC9, 0xFFA5D5EF), (17.4, 0xFF33427F, 0xFFFF8A57), (19.0, 0xFF0C1838, 0xFF223A66), (24.0, 0xFF050B1A, 0xFF0F2344)];
  var i = 0;
  while (i < k.length - 2 && h > k[i + 1].$1) {
    i++;
  }
  final p = ((h - k[i].$1) / (k[i + 1].$1 - k[i].$1)).clamp(0.0, 1.0);
  return [Color.lerp(Color(k[i].$2), Color(k[i + 1].$2), p)!, Color.lerp(Color(k[i].$3), Color(k[i + 1].$3), p)!];
}

double _hourNow() {
  final n = DateTime.now();
  return n.hour + n.minute / 60;
}

/// البيت المجسم: صفحة صغيرة جوه الأبلكيشن (assets/designer/house.html) بترسم غرفك وأجهزتك
class HouseView extends StatefulWidget {
  final double height;
  const HouseView({super.key, this.height = 330});

  @override
  State<HouseView> createState() => _HouseViewState();
}

class _HouseViewState extends State<HouseView> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true; // ميتحمّلش من الأول كل ما تنزل وتطلع في الصفحة

  WebViewController? _web;
  bool _ready = false, _in = false, _nogl = false;
  String _cfg = '';
  final Map<String, String> _sent = {};
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    try {
      _web = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(const Color(0x00000000))
        ..addJavaScriptChannel('SmartNodeHouse', onMessageReceived: (m) => _msg(m.message))
        ..loadFlutterAsset('assets/designer/house.html');
    } catch (_) {
      _nogl = true; // مفيش WebView (زي الاختبارات)
    }
    app.addListener(_sync);
    smart.addListener(_sync);
    houseReplay.addListener(_time);
    houseFocus.addListener(_focus);
    houseAlarm.addListener(_alarm);
    houseOn.addListener(_onOff);
    _clock = Timer.periodic(const Duration(minutes: 5), (_) => _time());
  }

  @override
  void dispose() {
    _clock?.cancel();
    app.removeListener(_sync);
    smart.removeListener(_sync);
    houseReplay.removeListener(_time);
    houseFocus.removeListener(_focus);
    houseAlarm.removeListener(_alarm);
    houseOn.removeListener(_onOff);
    super.dispose();
  }

  void _js(String s) => _web?.runJavaScript(s);

  void _msg(String raw) {
    final m = jsonDecode(raw) as Map<String, dynamic>;
    switch (m['t']) {
      case 'ready':
        _ready = true;
        _cfg = '';
        _sent.clear();
        _time();
        _sync();
      case 'in':
        if (mounted) setState(() => _in = true);
      case 'nogl':
        if (mounted) setState(() => _nogl = true);
      case 'room':
        if (mounted) openRoom(context, '${m['id']}');
    }
  }

  static const sample = [
    {'id': 'الصالة', 'name': 'الصالة', 'type': 'living', 'items': []},
    {'id': 'المطبخ', 'name': 'المطبخ', 'type': 'kitchen', 'items': []},
    {'id': 'أوضة النوم', 'name': 'أوضة النوم', 'type': 'bed', 'items': []},
  ];

  void _sync() {
    if (!_ready) return;
    final rooms = app.rooms.isEmpty
        ? sample
        : [
            for (final r in app.rooms)
              {
                'id': r, 'name': r, 'type': smart.typeOf(r),
                'items': [for (final (d, c) in smart.inRoom(r)) {'k': Smart.key(d, c), 'fx': fxOf(d, c), 'n': c.name}],
              }
          ];
    final cfg = jsonEncode({'rooms': rooms});
    if (cfg != _cfg) {
      _cfg = cfg;
      _sent.clear();
      _js('snLoad($cfg)');
    }
    _states();
  }

  void _states() {
    final r = houseReplay.value, past = r == null ? null : smart.stateAt(_at(r));
    final out = <String, List<dynamic>>{};
    for (final (d, c) in smart.controls) {
      final k = Smart.key(d, c), on = past == null ? Smart.isOn(c) : past[k] == true;
      final b = c.state['brightness'], col = '${c.state['color'] ?? ''}';
      final v = [on ? (past == null && b is num ? .25 + b / 100 * .75 : 1) : 0, RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(col) && on ? col : null];
      final s = '$v';
      if (_sent[k] == s) continue;
      _sent[k] = s;
      out[k] = v;
    }
    if (out.isNotEmpty) _js('snState(${jsonEncode(out)})');
  }

  int _at((int, double) r) => Smart.dayStart(r.$1) + (r.$2 * 3600).round();

  void _time() {
    if (!_ready) return;
    _js('snHour(${(houseReplay.value?.$2 ?? _hourNow()).toStringAsFixed(2)})');
    _states();
    if (mounted) setState(() {});
  }

  void _focus() {
    if (_ready) _js('snFocus(${jsonEncode(houseFocus.value)})');
  }

  void _onOff() {
    if (_ready) _js('snOn(${houseOn.value})');
  }

  void _alarm() {
    if (_ready) _js('snAlarm(${jsonEncode(houseAlarm.value)})');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return SizedBox(
      height: widget.height,
      child: Stack(children: [
        if (_web != null && !_nogl)
          Positioned.fill(
            child: WebViewWidget(controller: _web!, gestureRecognizers: {
              Factory<HorizontalDragGestureRecognizer>(() => HorizontalDragGestureRecognizer()),
              Factory<TapGestureRecognizer>(() => TapGestureRecognizer()),
            }),
          ),
        if (_nogl || !_in)
          Positioned.fill(child: IgnorePointer(child: AnimatedOpacity(opacity: _nogl || !_ready ? 1 : 0, duration: const Duration(milliseconds: 500), child: Image.asset('assets/house_poster.png', fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox())))),
      ]),
    );
  }
}

/// دوسة على غرفة: البيت بيقرّب عليها، وأجهزتها بتظهر تحت
Future<void> openRoom(BuildContext context, String room) async {
  if (app.rooms.isEmpty) {
    await pushPage(context, 'رتّب بيتك', const HouseSetupScreen());
    return;
  }
  houseFocus.value = room;
  final sc = Scrollable.maybeOf(context);
  if (sc != null) unawaited(sc.position.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut));
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    barrierColor: Colors.transparent,
    backgroundColor: const Color(0xF20B192E),
    builder: (c) => ConstrainedBox(constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * .5), child: RoomPanel(room)),
  );
  houseFocus.value = null;
}

class RoomPanel extends StatelessWidget {
  final String room;
  const RoomPanel(this.room, {super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app, smart]),
        builder: (context, _) {
          final ctl = smart.inRoom(room), on = ctl.where((e) => Smart.isOn(e.$2)).toList();
          // الحساسات بتاعة أجهزة الغرفة كمان
          final ids = {for (final e in ctl) e.$1.id};
          final sens = [
            for (final d in app.sortedDevices)
              if (ids.contains(d.id) || app.roomOf(d) == room)
                for (final c in d.comps)
                  if (!ctl.any((e) => identical(e.$2, c)) && smart.compRoom[Smart.key(d, c)] == null && !smart.controls.any((e) => identical(e.$2, c))) (d, c)
          ];
          final all = [...ctl, ...sens];
          return Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
              child: Row(children: [
                GlossIcon(kRoomTypes[smart.typeOf(room)]?.$2 ?? Icons.meeting_room, kGlow[on.isEmpty ? 'off' : 'amber']!, size: 40),
                _gap(10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(room, style: _h3), Text(ctl.isEmpty ? 'مفيش أجهزة هنا لسه' : '${on.length} من ${ctl.length} شغالين', style: _muted)])),
                if (on.isNotEmpty)
                  TextButton.icon(
                    onPressed: () {
                      final u = smart.apply({for (final e in on) if (fxOf(e.$1, e.$2) != 'gate') Smart.key(e.$1, e.$2): 'OFF'});
                      _snack(context, '$room: كله اتطفى', undo: u);
                    },
                    icon: const Icon(Icons.power_settings_new, size: 18),
                    label: const Text('اطفي الكل'),
                  ),
              ]),
            ),
            if (all.isEmpty)
              Padding(
                padding: const EdgeInsets.all(18),
                child: PressButton('حط أجهزة في الغرفة دي', icon: Icons.add, onTap: () {
                  Navigator.pop(context);
                  pushPage(context, 'رتّب بيتك', const HouseSetupScreen());
                }),
              )
            else
              Flexible(
                child: GridView.builder(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 18),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 190, mainAxisSpacing: 8, crossAxisSpacing: 8, mainAxisExtent: 146),
                  itemCount: all.length,
                  itemBuilder: (_, i) => CompTile(device: all[i].$1, comp: all[i].$2),
                ),
              ),
          ]);
        },
      );
}

/// أول الرئيسية: البيت، وشريط اليوم، والمشاهد، والنصايح
class HomeTop extends StatelessWidget {
  final bool fresh; // أول مرة: البيت، وتحته على طول خطوات البداية
  const HomeTop({super.key, this.fresh = false});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app, smart, houseReplay]),
        builder: (context, _) {
          final h = houseReplay.value?.$2 ?? _hourNow(), sky = skyAt(h), n = DateTime.now().hour;
          final on = smart.controls.where((e) => Smart.isOn(e.$2)).length, tips = smart.tips.take(3).toList(), gates = smart.controls.where((e) => e.$1.tag == 'gate').toList();
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(30),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [sky[0], sky[1]]),
                border: Border.all(color: Colors.white24),
                boxShadow: [BoxShadow(color: sky[0].withValues(alpha: .6), blurRadius: 30, offset: const Offset(0, 16))],
              ),
              child: Stack(children: [
                const HouseView(),
                PositionedDirectional(
                  top: 12,
                  start: 16,
                  end: 12,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: IgnorePointer(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(n < 5 ? 'مساء الخير' : n < 12 ? 'صباح الخير' : n < 18 ? 'أهلًا بيك' : 'مساء الخير', style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, height: 1.3, shadows: [Shadow(color: Colors.black54, blurRadius: 10)])),
                          Text(houseReplay.value != null ? 'بتتفرج على اللي فات' : smart.controls.isEmpty ? 'بيتك المجسم' : '$on شغالين دلوقتي', style: const TextStyle(fontSize: 13, shadows: [Shadow(color: Colors.black87, blurRadius: 8)])),
                        ]),
                      ),
                    ),
                    Semantics(
                      button: true,
                      label: 'طوارئ',
                      child: GestureDetector(onTap: () => openSos(context), child: GlossIcon(Icons.emergency_share, kGlow['red']!, size: 46)),
                    ),
                  ]),
                ),
                PositionedDirectional(
                  bottom: 10,
                  start: 12,
                  child: ActionChip(
                    backgroundColor: const Color(0x99050E1C),
                    side: const BorderSide(color: Colors.white24),
                    avatar: const Icon(Icons.edit, size: 15),
                    label: Text(app.rooms.isEmpty ? 'خليه بيتك' : 'رتّب البيت', style: const TextStyle(fontSize: 12)),
                    onPressed: () => pushPage(context, 'رتّب بيتك', const HouseSetupScreen()),
                  ),
                ),
              ]),
            ),
            if (!fresh) _gap(),
            if (!fresh) ..._rest(context, tips, gates),
          ]);
        },
      );

  List<Widget> _rest(BuildContext context, List<Tip> tips, List<(Device, Comp)> gates) => [
            const TimeStrip(),
            _gap(),
            Row(children: [
              for (final (i, s) in smart.scenes.values.indexed) ...[if (i > 0) _gap(8), Expanded(child: _sceneTile(context, s))],
            ]),
            for (final t in tips) ...[_gap(), TipCard(t)],
            _gap(),
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(
                  child: Glass(
                    onTap: () => pushPage(context, 'الكهربا', const PowerScreen()),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(smart.meter == null ? 'الكهربا (تقديري)' : 'الكهربا (العداد)', style: _muted),
                      TweenAnimationBuilder<double>(tween: Tween(begin: 0, end: smart.wattsNow), duration: const Duration(milliseconds: 700), builder: (_, v, __) => Text('${v.round()} وات', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, height: 1.4))),
                      Text('${egp(smart.wattsNow / 1000 * smart.price)} جنيه في الساعة', style: _muted),
                    ]),
                  ),
                ),
                _gap(10),
                Expanded(
                  child: Glass(
                    onTap: () => gates.isEmpty ? Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GatesScreen())) : openGate(context, gates.first.$1, gates.first.$2),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('البوابة', style: _muted),
                      Text(gates.isEmpty ? 'ضيفها' : gates.first.$1.online == false ? 'مش متصلة' : Smart.isOn(gates.first.$2) ? 'مفتوحة' : 'مقفولة', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, height: 1.4)),
                      Text(smart.guests.any((g) => g.until > nowSec()) ? 'كود ضيف شغال' : 'دوس تفتح أو تعمل كود', style: _muted),
                    ]),
                  ),
                ),
              ]),
            ),
          ];

  Widget _sceneTile(BuildContext context, QuickScene s) {
    final (ic, col) = switch (s.id) { 'back' => (Icons.home, 'green'), 'film' => (Icons.movie, 'red'), 'night' => (Icons.bedtime, 'sky'), _ => (Icons.logout, 'navy') };
    return GestureDetector(
      onLongPress: () => editScene(context, s.id),
      child: Glass(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
        onTap: () {
          if (s.cmds.isEmpty) {
            editScene(context, s.id);
            return;
          }
          HapticFeedback.mediumImpact();
          final u = smart.runScene(s.id);
          _snack(context, 'مشهد "${s.name}" اشتغل', undo: u);
        },
        child: Column(children: [GlossIcon(ic, kGlow[col]!), _gap(6), Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))]),
      ),
    );
  }
}

class TipCard extends StatelessWidget {
  final Tip t;
  const TipCard(this.t, {super.key});

  @override
  Widget build(BuildContext context) => Dismissible(
        key: ValueKey('tip${t.id}'),
        onDismissed: (_) => smart.hideTip(t.id),
        child: Glass(
          tint: t.color,
          child: Row(children: [
            GlossIcon(t.icon, glowOf(t.color), size: 42),
            _gap(10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t.title, style: const TextStyle(fontWeight: FontWeight.w800, height: 1.35)), Text(t.text, style: _muted)])),
            if (t.action != null) ...[_gap(8), FilledButton(style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10)), onPressed: () => t.run?.call(context), child: Text(t.action!))],
          ]),
        ),
      );
}

/// شريط اليوم: تسحبه وتشوف البيت كان عامل إزاي في أي ساعة
class TimeStrip extends StatefulWidget {
  const TimeStrip({super.key});

  @override
  State<TimeStrip> createState() => _TimeStripState();
}

class _TimeStripState extends State<TimeStrip> {
  int day = 0;

  @override
  Widget build(BuildContext context) {
    final r = houseReplay.value, h = r?.$2 ?? _hourNow(), start = Smart.dayStart(day), marks = smart.log.where((e) => e.t >= start && e.t < start + 86400).toList();
    String line = 'اسحب عشان تشوف البيت كان عامل إزاي في أي ساعة.';
    if (r != null) {
      final at = start + (h * 3600).round(), last = marks.where((e) => e.t <= at).lastOrNull, c = last == null ? null : smart.find(last.k);
      line = last == null ? (marks.isEmpty ? 'مفيش حاجة متسجلة في اليوم ده. السجل بيبدأ من النسخة دي.' : 'لسه مفيش حاجة حصلت لحد الساعة دي.') : '${c?.$2.name ?? 'جهاز'} ${last.on ? 'اشتغل' : 'اتطفى'} الساعة ${hm(DateTime.fromMillisecondsSinceEpoch(last.t * 1000))}';
    }
    const names = ['النهارده', 'امبارح', 'أول امبارح'];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(r == null ? 'يومك في البيت' : '${day < 3 ? names[day] : 'من $day أيام'}، ${hm(DateTime(2026, 1, 1, h.floor() % 24, ((h % 1) * 60).floor()))}', style: _h3)),
        if (r != null)
          TextButton(
              onPressed: () {
                setState(() => day = 0);
                houseReplay.value = null;
              },
              child: const Text('ارجع لدلوقتي')),
        PopupMenuButton<int>(
          tooltip: 'يوم تاني',
          icon: const Icon(Icons.calendar_month, size: 20),
          onSelected: (v) {
            setState(() => day = v);
            houseReplay.value = (v, v == 0 ? _hourNow() : 20);
          },
          itemBuilder: (_) => [for (var i = 0; i < 8; i++) PopupMenuItem(value: i, child: Text(i < 3 ? names[i] : 'من $i أيام'))],
        ),
      ]),
      SizedBox(
        height: 40,
        child: LayoutBuilder(builder: (_, box) {
          const pad = 14.0;
          final w = box.maxWidth - pad * 2;
          return Stack(alignment: Alignment.center, children: [
            Positioned(
              left: pad - 6,
              right: pad - 6,
              child: Container(
                height: 14,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(9),
                  gradient: LinearGradient(begin: AlignmentDirectional.centerStart.resolve(Directionality.of(context)), end: AlignmentDirectional.centerEnd.resolve(Directionality.of(context)), colors: const [Color(0xFF16233F), Color(0xFF26407A), Color(0xFFFFB56B), Color(0xFF8FD0FF), Color(0xFF8FD0FF), Color(0xFFFF8F52), Color(0xFF2C2F66), Color(0xFF101A33)], stops: const [0, .22, .27, .4, .62, .74, .82, 1]),
                ),
              ),
            ),
            for (final e in marks.length > 60 ? marks.sublist(marks.length - 60) : marks) PositionedDirectional(start: pad + w * (e.t - start) / 86400 - 2, top: 2, child: Container(width: 5, height: 5, decoration: BoxDecoration(shape: BoxShape.circle, color: e.on ? Colors.amber : Colors.white38))),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(trackHeight: 0, thumbColor: Colors.white, overlayShape: const RoundSliderOverlayShape(overlayRadius: 14), thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 12, elevation: 5), activeTrackColor: Colors.transparent, inactiveTrackColor: Colors.transparent),
              child: Slider(
                value: h.clamp(0.0, 24.0),
                max: 24,
                onChanged: (v) => houseReplay.value = (day, day == 0 ? min(v, _hourNow()) : min(v, 23.99)),
              ),
            ),
          ]);
        }),
      ),
      Text(line, style: _muted),
    ]);
  }
}

/// محرر المشهد: كل جهاز يشتغل أو يتطفي أو يفضل زي ما هو
Future<void> editScene(BuildContext context, String id) {
  final s = smart.scenes[id]!, m = Map.of(s.cmds.isEmpty ? smart.suggest(id) : s.cmds);
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * .8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text('مشهد "${s.name}"', style: _h3), subtitle: const Text('اختار لكل جهاز. بعد كده دوسة واحدة على المشهد بتعمل كل ده.', style: _muted)),
          Flexible(
            child: ListView(shrinkWrap: true, children: [
              if (smart.controls.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Text('مفيش أجهزة ظاهرة لسه.', style: _muted)),
              for (final (d, x) in smart.controls)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  child: Row(children: [
                    Icon(fxIcon(fxOf(d, x)), size: 20, color: Colors.white60),
                    _gap(10),
                    Expanded(child: Text(x.name + (smart.roomOf(d, x).isEmpty ? '' : '، ${smart.roomOf(d, x)}'), maxLines: 1, overflow: TextOverflow.ellipsis)),
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      style: const ButtonStyle(visualDensity: VisualDensity.compact, padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 9))),
                      segments: const [ButtonSegment(value: 'ON', label: Text('شغّل')), ButtonSegment(value: '', label: Text('سيبه')), ButtonSegment(value: 'OFF', label: Text('اطفي'))],
                      selected: {m[Smart.key(d, x)] ?? ''},
                      onSelectionChanged: (v) => set(() => v.first.isEmpty ? m.remove(Smart.key(d, x)) : m[Smart.key(d, x)] = v.first),
                    ),
                  ]),
                ),
            ]),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: SizedBox(width: double.infinity, child: PressButton('احفظ المشهد', icon: Icons.check, onTap: () {
                s.cmds = m;
                smart.save();
                unawaited(smart.pushWidget());
                Navigator.pop(c);
              })),
            ),
          ),
        ]),
      ),
    ),
  );
}

/// فتح البوابة بالسحب (عشان متتفتحش بالغلط)
Future<void> openGate(BuildContext context, Device d, Comp c) => showModalBottomSheet(
      context: context,
      builder: (x) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: ListenableBuilder(
            listenable: app,
            builder: (x, _) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [GlossIcon(Icons.garage, kGlow[Smart.isOn(c) ? 'green' : 'off']!), _gap(), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(d.name, style: _h3), Text(d.online == false ? 'مش متصلة' : Smart.isOn(c) ? 'مفتوحة' : 'مقفولة', style: _muted)]))]),
              _gap(16),
              SlideToAct(label: 'اسحب عشان تفتح', onDone: () => app.command(d, c, 'ON')),
              _gap(),
              Row(children: [
                Expanded(child: PressButton('كود ضيف', icon: Icons.key, ghost: true, onTap: () {
                  Navigator.pop(x);
                  pushPage(context, 'كود الضيف', const GuestScreen());
                })),
                _gap(10),
                Expanded(child: PressButton('كل الإعدادات', icon: Icons.tune, ghost: true, onTap: () {
                  Navigator.pop(x);
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GatesScreen()));
                })),
              ]),
            ]),
          ),
        ),
      ),
    );

class SlideToAct extends StatefulWidget {
  final String label;
  final VoidCallback onDone;
  const SlideToAct({super.key, required this.label, required this.onDone});

  @override
  State<SlideToAct> createState() => _SlideToActState();
}

class _SlideToActState extends State<SlideToAct> {
  double x = 0;
  bool drag = false;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, b) {
        final maxX = b.maxWidth - 78, rtl = Directionality.of(context) == TextDirection.rtl;
        return Semantics(
          button: true,
          label: widget.label,
          onTap: widget.onDone,
          child: GestureDetector(
            onHorizontalDragStart: (_) => setState(() => drag = true),
            onHorizontalDragUpdate: (e) => setState(() => x = (x + (rtl ? -e.delta.dx : e.delta.dx)).clamp(0.0, max(0.0, maxX))),
            onHorizontalDragEnd: (_) {
              if (x > maxX * .75) {
                HapticFeedback.heavyImpact();
                widget.onDone();
              }
              setState(() {
                x = 0;
                drag = false;
              });
            },
            child: Container(
              height: 64,
              decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(22), border: Border.all(color: kLine)),
              child: Stack(alignment: Alignment.center, children: [
                Text(widget.label, style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.white70)),
                AnimatedPositionedDirectional(
                  duration: Duration(milliseconds: drag ? 0 : 260),
                  start: 6 + x,
                  top: 6,
                  child: Container(width: 66, height: 52, decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF5DF3A1), kGreen])), child: const Icon(Icons.keyboard_double_arrow_left, color: Color(0xFF04210F))),
                ),
              ]),
            ),
          ),
        );
      });
}

// ---------------------------------------------------------------------- رتّب بيتك
class HouseSetupScreen extends StatelessWidget {
  const HouseSetupScreen({super.key});

  static const templates = {
    'شقة': ['الصالة', 'المطبخ', 'أوضة النوم', 'أوضة الأولاد', 'الحمام'],
    'فيلا': ['الصالة', 'المطبخ', 'الجراج', 'أوضة النوم', 'أوضة الأولاد', 'الحمام', 'المكتب', 'الجنينة', 'السطح'],
    'محل': ['المحل', 'المخزن', 'المكتب'],
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app, smart]),
        builder: (context, _) => _page([
          if (app.rooms.isEmpty)
            Glass(
              tint: kGreen,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('ابدأ من تقسيمة جاهزة', style: _h3),
                const Text('وبعدين غيّر الأسامي وضيف وشيل زي ما تحب.', style: _muted),
                _gap(10),
                Row(children: [
                  for (final (i, t) in templates.entries.indexed) ...[
                    if (i > 0) _gap(8),
                    Expanded(child: PressButton(t.key, onTap: () => t.value.forEach(app.addRoom))),
                  ],
                ]),
              ]),
            ),
          Row(children: [
            const Expanded(child: Text('الغرف', style: _h3)),
            TextButton.icon(
                onPressed: () async {
                  final n = await askRoomName(context);
                  if (n != null) app.addRoom(n);
                },
                icon: const Icon(Icons.add),
                label: const Text('غرفة')),
          ]),
          for (final r in app.rooms)
            Glass(
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
              child: Row(children: [
                GlossIcon(kRoomTypes[smart.typeOf(r)]!.$2, kGlow['sky']!, size: 38),
                _gap(10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(r, style: _h3), Text('${kRoomTypes[smart.typeOf(r)]!.$1}، ${smart.inRoom(r).length} أجهزة', style: _muted)])),
                PopupMenuButton<String>(
                  tooltip: 'نوع الغرفة',
                  icon: const Icon(Icons.category_outlined),
                  onSelected: (v) {
                    smart.roomTypes[r] = v;
                    smart.save();
                  },
                  itemBuilder: (_) => [for (final e in kRoomTypes.entries) PopupMenuItem(value: e.key, child: Row(children: [Icon(e.value.$2, size: 18), _gap(8), Text(e.value.$1)]))],
                ),
                IconButton(tooltip: 'غيّر أو احذف', icon: const Icon(Icons.more_vert), onPressed: () => roomActions(context, r)),
              ]),
            ),
          if (app.rooms.length > 9) const Text('البيت المجسم بيرسم لحد 9 غرف جوه البيت، والباقي بيفضل في "أجهزتي".', style: _muted),
          if (smart.controls.isNotEmpty) const Text('كل جهاز فين؟', style: _h3),
          if (smart.controls.isNotEmpty) const Text('لو البوردة الواحدة بتشغّل أكتر من غرفة، حط كل مفتاح في غرفته.', style: _muted),
          for (final (d, c) in smart.controls)
            Glass(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              onTap: () async {
                final r = await pickRoom(context, smart.roomOf(d, c));
                if (r == null) return;
                smart.compRoom[Smart.key(d, c)] = r;
                smart.save();
              },
              child: Row(children: [
                Icon(fxIcon(fxOf(d, c)), color: Colors.white70),
                _gap(10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)), Text(d.name, style: _muted)])),
                Text(roomTitle(smart.roomOf(d, c)), style: TextStyle(color: smart.roomOf(d, c).isEmpty ? Colors.white38 : kGreen, fontWeight: FontWeight.w700)),
                const Icon(Icons.arrow_drop_down),
              ]),
            ),
        ]),
      );
}

// ---------------------------------------------------------------------- اسأل بيتك
class AskScreen extends StatefulWidget {
  const AskScreen({super.key});

  @override
  State<AskScreen> createState() => _AskScreenState();
}

class _AskScreenState extends State<AskScreen> {
  final _t = TextEditingController(), _sc = ScrollController();
  final SpeechToText _stt = SpeechToText();
  final List<(bool, Answer)> chat = [(false, const Answer('أهلًا. اكتب أو دوس على المايك وقول اللي عايزه بالعامية.'))];
  bool listening = false;
  final Set<int> done = {};

  void _send(String q) {
    q = q.trim();
    if (q.isEmpty) return;
    _t.clear();
    final a = app.conn == ConnState.on ? smart.ask(q) : const Answer('مش متصل بالسيرفر، فمش هقدر أنفّذ. اتأكد من النت أو من الإعدادات.', goLabel: 'الإعدادات', go: openSettings);
    setState(() => chat.addAll([(true, Answer(q)), (false, a)]));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_sc.hasClients) _sc.animateTo(_sc.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    });
  }

  Future<void> _mic() async {
    if (listening) {
      await _stt.stop();
      return;
    }
    final ok = await _stt.initialize(onStatus: (s) {
      if (mounted && (s == 'done' || s == 'notListening')) setState(() => listening = false);
    }, onError: (_) {
      if (mounted) setState(() => listening = false);
    });
    if (!mounted) return;
    if (!ok) {
      _snack(context, 'اسمح للأبلكيشن بالمايك من إعدادات الموبايل');
      return;
    }
    final ids = (await _stt.locales()).map((l) => l.localeId).toList();
    final loc = ids.firstWhere((x) => x == 'ar_EG' || x == 'ar-EG', orElse: () => ids.firstWhere((x) => x.startsWith('ar'), orElse: () => 'ar_EG'));
    if (!mounted) return;
    setState(() => listening = true);
    await _stt.listen(
      onResult: (r) {
        if (!mounted) return;
        setState(() => _t.text = r.recognizedWords);
        if (r.finalResult) _send(r.recognizedWords);
      },
      localeId: loc,
      listenFor: const Duration(seconds: 12),
      pauseFor: const Duration(seconds: 3),
      listenOptions: SpeechListenOptions(partialResults: true),
    );
  }

  @override
  void dispose() {
    _stt.stop();
    _t.dispose();
    _sc.dispose();
    super.dispose();
  }

  List<String> get _ideas {
    final r = app.rooms.isEmpty ? null : app.rooms.first;
    return ['إيه اللي شغال؟', if (r != null) 'طفي $r', 'الكهربا كام؟', if (r != null) 'كل يوم الساعة 6 المغرب نوّر $r', 'أنا نازل', 'الحرارة كام', 'مين فتح الباب؟'];
  }

  Widget _bubble(int i) {
    final (me, a) = chat[i];
    return Align(
      alignment: me ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: me ? const [Color(0xFF5DF3A1), kGreen] : const [Color(0x2BFFFFFF), Color(0x12FFFFFF)]),
          border: me ? null : Border.all(color: kLine),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(a.text, style: TextStyle(height: 1.6, fontWeight: me ? FontWeight.w700 : null, color: me ? const Color(0xFF04210F) : Colors.white)),
          if (a.undo != null && !done.contains(i))
            TextButton(
                onPressed: () {
                  a.undo!();
                  setState(() => done.add(i));
                },
                child: const Text('تراجع')),
          if (a.go != null) TextButton(onPressed: () => a.go!(context), child: Text(a.goLabel ?? 'افتح')),
          if (a.confirm != null && !done.contains(i))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: PressButton(a.confirmLabel, onTap: () async {
                setState(() {
                  done.add(i);
                  chat.add((false, const Answer('لحظة، بكلّم الجهاز...')));
                });
                final r = await a.confirm!();
                if (mounted) setState(() => chat.last = (false, Answer(r)));
              }),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Expanded(child: ListView.builder(controller: _sc, padding: const EdgeInsets.fromLTRB(14, 10, 14, 10), itemCount: chat.length, itemBuilder: (_, i) => _bubble(i))),
        SizedBox(
          height: 46,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [for (final s in _ideas) Padding(padding: const EdgeInsetsDirectional.only(end: 6), child: ActionChip(label: Text(s, style: const TextStyle(fontSize: 12.5)), onPressed: () => _send(s)))]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
          child: Row(children: [
            Expanded(child: TextField(controller: _t, onSubmitted: _send, textInputAction: TextInputAction.send, decoration: InputDecoration(hintText: listening ? 'بسمعك...' : 'طفي نور الصالة', suffixIcon: IconButton(tooltip: 'ابعت', icon: const Icon(Icons.send), onPressed: () => _send(_t.text))))),
            _gap(8),
            GestureDetector(onTap: _mic, child: GlossIcon(listening ? Icons.graphic_eq : Icons.mic, kGlow[listening ? 'red' : 'green']!, size: 50)),
          ]),
        ),
      ]);
}

// ---------------------------------------------------------------------- الطوارئ
class SosCase {
  final String id, title, phoneName, phone;
  final IconData icon;
  final String color;
  final List<String> you;
  const SosCase(this.id, this.title, this.icon, this.color, this.phoneName, this.phone, this.you);
}

const kSos = [
  SosCase('gas', 'ريحة غاز', Icons.gas_meter, 'amber', 'طوارئ الغاز', '129', ['متولّعش نار، ومتدوسش على أي مفتاح نور، لا فتح ولا قفل.', 'اقفل محبس الغاز بإيدك لو قريب، وافتح الشبابيك.', 'اخرج برا، وبعدين اتصل.']),
  SosCase('water', 'ماسورة ضربت', Icons.water_damage, 'sky', 'طوارئ المياه', '125', ['ابعد عن أي فيشة أو مشترك حواليه مية.', 'لو المية وصلت للكهربا، انزّل المفتاح العمومي من مكان ناشف.', 'اقفل المحبس العمومي.']),
  SosCase('fire', 'حريق', Icons.local_fire_department, 'red', 'المطافي', '180', ['اخرج فورًا وخد اللي معاك، وسيب الحاجات.', 'اقفل الباب وراك ومتستخدمش الأسانسير.', 'اتصل من برا.']),
  SosCase('thief', 'حد غريب في البيت', Icons.shield, 'navy', 'النجدة', '122', ['متدخلش البيت لوحدك.', 'بص على الكاميرات من بعيد لو عندك.', 'اتصل بالنجدة على طول.']),
];

void openSos(BuildContext context, {String? kind, String? room}) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SosScreen(kind: kind, room: room)));

class SosScreen extends StatefulWidget {
  final String? kind, room;
  const SosScreen({super.key, this.kind, this.room});

  @override
  State<SosScreen> createState() => _SosScreenState();
}

class _SosScreenState extends State<SosScreen> {
  late SosCase? k = kSos.where((e) => e.id == widget.kind).firstOrNull;
  final List<String> doneList = [];

  @override
  void initState() {
    super.initState();
    if (widget.room != null) houseAlarm.value = widget.room;
  }

  @override
  void dispose() {
    houseAlarm.value = null;
    super.dispose();
  }

  /// اللي البيت يقدر يعمله فعلًا بالأجهزة الموجودة: (الوصف، التنفيذ)
  List<(String, VoidCallback)> _plan(String id) {
    final out = <(String, VoidCallback)>[], c = smart.controls;
    void off(Iterable<(Device, Comp)> l, String what) {
      final on = l.where((e) => Smart.isOn(e.$2)).toList();
      if (on.isNotEmpty) out.add(('أطفي $what: ${on.map((e) => e.$2.name).join('، ')}', () => on.forEach((e) => smart.turn(e.$1, e.$2, false))));
    }

    final lamps = c.where((e) => fxOf(e.$1, e.$2) == 'lamp').toList(), gates = c.where((e) => e.$1.tag == 'gate').toList();
    final buzz = [for (final d in app.sortedDevices) for (final x in d.comps) if (baseType(x.type) == 'buzzer') (d, x)];
    final valve = smart.sos[id] == null ? null : smart.find(smart.sos[id]!);
    switch (id) {
      case 'gas':
        if (valve != null) out.add(('أقفل محبس الغاز (${valve.$2.name})', () => smart.turn(valve.$1, valve.$2, false)));
        out.add(('أقفل كل مفاتيح الأبلكيشن عشان محدش يعمل شرارة', () => app.frozen = true));
      case 'water':
        if (valve != null) out.add(('أقفل محبس المية (${valve.$2.name})', () => smart.turn(valve.$1, valve.$2, false)));
        off(c.where((e) => const ['pump', 'heater'].contains(fxOf(e.$1, e.$2)) && Smart.key(e.$1, e.$2) != smart.sos[id]), 'الموتور والسخان');
      case 'fire':
        if (gates.isNotEmpty) out.add(('أفتح البوابة عشان تخرجوا', () => gates.forEach((e) => app.command(e.$1, e.$2, 'ON'))));
        if (lamps.isNotEmpty) out.add(('أنوّر البيت كله (${lamps.length} لمبات)', () => lamps.forEach((e) => smart.turn(e.$1, e.$2, true))));
        if (buzz.isNotEmpty) out.add(('أشغّل الصفارة', () => buzz.forEach((e) => app.command(e.$1, e.$2, 'ALARM'))));
      case 'thief':
        if (lamps.isNotEmpty) out.add(('أنوّر البيت كله (${lamps.length} لمبات)', () => lamps.forEach((e) => smart.turn(e.$1, e.$2, true))));
        if (buzz.isNotEmpty) out.add(('أشغّل الصفارة', () => buzz.forEach((e) => app.command(e.$1, e.$2, 'ALARM'))));
    }
    return out;
  }

  Future<void> _run(String id) async {
    final p = _plan(id);
    for (final (t, f) in p) {
      f();
      if (!mounted) return;
      setState(() => doneList.add(t));
      await Future.delayed(const Duration(milliseconds: 350));
    }
    if (id == 'gas') app.frozen = true;
    smart.save();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(k?.title ?? 'حصل إيه؟')),
        body: ListenableBuilder(listenable: Listenable.merge([app, smart]), builder: (context, _) => k == null ? _pick(context) : _case(context, k!)),
      );

  Widget _pick(BuildContext context) => _page([
        const Text('اختار، وهقولك تعمل إيه، والبيت يساعدك باللي يقدر عليه.', style: _muted),
        if (app.frozen) _unfreeze(),
        for (var i = 0; i < kSos.length; i += 2)
          Row(children: [
            for (final (j, e) in kSos.sublist(i, i + 2).indexed) ...[
              if (j > 0) _gap(10),
              Expanded(
                child: Glass(
                  onTap: () => setState(() {
                    k = e;
                    doneList.clear();
                  }),
                  child: SizedBox(height: 104, child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [GlossIcon(e.icon, kGlow[e.color]!, size: 52), Text(e.title, style: _h3)])),
                ),
              ),
            ],
          ]),
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('جهّزها من دلوقتي', style: _h3),
            const Text('لو عندك محبس كهربائي متوصل بريلاي، اختاره هنا عشان البيت يقفله وقت الطوارئ.', style: _muted),
            for (final (id, l) in [('gas', 'محبس الغاز'), ('water', 'محبس المية')])
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l),
                trailing: Text(smart.find(smart.sos[id] ?? '')?.$2.name ?? 'مفيش', style: const TextStyle(color: kGreen, fontWeight: FontWeight.w700)),
                onTap: () async {
                  final v = await pickControl(context, title: l, none: true);
                  if (v == null) return;
                  v.isEmpty ? smart.sos.remove(id) : smart.sos[id] = v;
                  smart.save();
                },
              ),
          ]),
        ),
        const Text('لو عندك حساس غاز أو مية أو نار، الشاشة دي بتفتح لوحدها أول ما يحس، طول ما الأبلكيشن مفتوح. والأجهزة نفسها بتشغّل إنذارها حتى والموبايل مقفول.', style: _muted),
      ]);

  Widget _unfreeze() => Glass(
        tint: kRed,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('كل المفاتيح مقفولة من الأبلكيشن', style: _h3),
          const Text('افتحها بس لما الريحة تروح خالص وحد متخصص يطمنك.', style: _muted),
          _gap(8),
          PressButton('الريحة راحت، افتح المفاتيح', ghost: true, onTap: () {
            app.frozen = false;
            smart.save();
          }),
        ]),
      );

  Widget _case(BuildContext context, SosCase e) {
    final plan = _plan(e.id);
    return _page([
      Glass(
        tint: kRed,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('اعمل إنت دلوقتي', style: _h3),
          for (final (i, s) in e.you.indexed) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${i + 1}. $s', style: const TextStyle(fontSize: 15.5, height: 1.6))),
        ]),
      ),
      PressButton('اتصل بـ ${e.phoneName}: ${e.phone}', icon: Icons.call, color: const Color(0xFFD3262C), onTap: () async {
        if (!await launchUrl(Uri.parse('tel:${e.phone}')) && context.mounted) _snack(context, 'اتصل بـ ${e.phone}');
      }),
      if (doneList.isEmpty && plan.isNotEmpty)
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('البيت يقدر يعمل كمان', style: _h3),
            for (final p in plan) Padding(padding: const EdgeInsets.only(top: 4), child: Text('• ${p.$1}', style: const TextStyle(height: 1.5))),
            _gap(10),
            PressButton('خلّي البيت يتصرف', icon: Icons.bolt, color: Colors.amber, onTap: () => _run(e.id)),
          ]),
        ),
      if (doneList.isNotEmpty)
        Glass(
          tint: kGreen,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('الأوامر اتبعتت', style: _h3),
            for (final s in doneList) Padding(padding: const EdgeInsets.only(top: 6), child: Row(children: [const Icon(Icons.check_circle, color: kGreen, size: 20), _gap(8), Expanded(child: Text(s))])),
          ]),
        ),
      if (plan.isEmpty && doneList.isEmpty) const Text('مفيش أجهزة عندك تقدر تساعد في الحالة دي. الخطوات اللي فوق هي المهمة.', style: _muted),
      PressButton('ابعت رسالة للعيلة', icon: Icons.share, ghost: true, onTap: () => Share.share('⚠️ ${e.title} في البيت${widget.room == null ? '' : ' (${widget.room})'}، الساعة ${hm(DateTime.now())}. ${e.phoneName}: ${e.phone}')),
      if (app.frozen) _unfreeze(),
    ]);
  }
}

// ---------------------------------------------------------------------- الكهربا بالجنيه
class PowerScreen extends StatelessWidget {
  const PowerScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app, smart]),
        builder: (context, _) {
          final now = nowSec(), d0 = Smart.dayStart(), w = smart.wattsNow, today = smart.meterToday ?? smart.totalKwh(d0, now), real = smart.meter != null;
          final hours = [for (var h = 0; h < 24; h++) d0 + h * 3600 >= now ? 0.0 : smart.totalKwh(d0 + h * 3600, min(now, d0 + (h + 1) * 3600))], top = max(.001, hours.reduce(max)), cur = DateTime.now().hour;
          final list = [for (final (d, c) in smart.controls) (d, c, smart.secondsOn(Smart.key(d, c), d0, now), smart.kwh(Smart.key(d, c), d0, now))]..sort((a, b) => b.$4.compareTo(a.$4));
          final m = list.isEmpty ? 1.0 : max(.0001, list.first.$4);
          return _page([
            Glass(
              child: Column(children: [
                Text(real ? 'من عداد الكهربا' : 'حساب تقديري من ساعات التشغيل', style: _muted),
                Text('${w.round()} وات', style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w800, height: 1.3)),
                Text('النهارده ${today.toStringAsFixed(2)} كيلو وات ساعة، حوالي ${egp(today * smart.price)} جنيه', textAlign: TextAlign.center),
              ]),
            ),
            Glass(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('النهارده بالساعة', style: _h3),
                _gap(),
                SizedBox(height: 110, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  for (var h = 0; h < 24; h++) Expanded(child: Container(margin: const EdgeInsets.symmetric(horizontal: 1.5), height: max(4, hours[h] / top * 110), decoration: BoxDecoration(borderRadius: BorderRadius.circular(4), gradient: h > cur ? null : LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: h == cur ? const [Color(0xFFFFE08A), Color(0xFFF0A020)] : const [Color(0xFF7DFFB5), kGreen]), color: h > cur ? Colors.white12 : null))),
                ])),
                _gap(4),
                const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('12 بالليل', style: _muted), Text('الضهر', style: _muted), Text('12 بالليل', style: _muted)]),
              ]),
            ),
            Glass(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('مين اللي بيسحب', style: _h3),
                const Text('دوس على أي جهاز وظبط الوات بتاعه (مكتوب على الجهاز نفسه).', style: _muted),
                if (list.isEmpty) const Padding(padding: EdgeInsets.only(top: 8), child: Text('مفيش أجهزة لسه.', style: _muted)),
                for (final (d, c, s, k) in list)
                  InkWell(
                    onTap: () => _editWatts(context, d, c),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [Expanded(child: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700))), Text('${smart.wattsOf(d, c)} وات، ${s == 0 ? 'مشتغلش' : hoursText(s / 3600)}', style: _muted), _gap(8), Text('${egp(k * smart.price)} ج', style: const TextStyle(fontWeight: FontWeight.w800))]),
                        _gap(4),
                        ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(minHeight: 9, value: (k / m).clamp(0.0, 1.0), color: kGreen, backgroundColor: Colors.white12)),
                      ]),
                    ),
                  ),
              ]),
            ),
            Glass(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [const Expanded(child: Text('سعر الكيلو وات', style: _h3)), Text('${smart.price.toStringAsFixed(2)} جنيه', style: const TextStyle(fontWeight: FontWeight.w800))]),
                Slider(
                    value: smart.price.clamp(.3, 5.0),
                    min: .3,
                    max: 5,
                    divisions: 94,
                    onChanged: (v) {
                      smart.price = v;
                      smart.priceSet = true;
                      smart.save();
                    }),
                Text(smart.priceSet ? 'اقسم قيمة فاتورتك على عدد الكيلوهات عشان تبقى مظبوطة.' : 'ده رقم افتراضي. اقسم قيمة فاتورتك على عدد الكيلوهات وظبطه.', style: _muted),
              ]),
            ),
            if (!real) const Text('عايز أرقام دقيقة؟ مشروع "عداد الكهربا" في المصمم (حساس PZEM) بيقيس اللي بيتسحب فعلًا، والشاشة دي بتاخد منه لوحدها.', style: _muted),
          ]);
        },
      );

  Future<void> _editWatts(BuildContext context, Device d, Comp c) async {
    final t = TextEditingController(text: '${smart.wattsOf(d, c)}');
    final v = await showDialog<String>(
      context: context,
      builder: (x) => AlertDialog(
        title: Text(c.name),
        content: TextField(controller: t, autofocus: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'بيسحب كام وات وهو شغال؟')),
        actions: [TextButton(onPressed: () => Navigator.pop(x), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(x, t.text), child: const Text('حفظ'))],
      ),
    );
    final n = int.tryParse(v ?? '');
    if (n == null || n < 0) return;
    smart.watts[Smart.key(d, c)] = n;
    smart.save();
  }
}

// ---------------------------------------------------------------------- الصيانة بالساعات
class MaintScreen extends StatelessWidget {
  const MaintScreen({super.key});

  static const presets = {'ac': ('نضّف فلتر التكييف', 250), 'pump': ('كشف على الموتور', 500), 'heater': ('كشف على السخان', 1000), 'fan': ('نضّف المروحة', 700), 'lamp': ('غيّر اللمبة', 8000)};

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app, smart]),
        builder: (context, _) => _page([
          const Text('بيعد ساعات التشغيل الحقيقية، ويفكرك في وقتها. أجهزة SmartNode (سوفت 0.5) بتعد لوحدها حتى والموبايل مقفول.', style: _muted),
          for (final m in smart.maint) _tile(context, m),
          if (smart.maint.isEmpty) const Glass(child: Text('لسه مفيش تذكير. مثال: "نضّف فلتر التكييف كل 250 ساعة تشغيل".')),
          PressButton('ضيف تذكير', icon: Icons.add, onTap: () => _edit(context, null)),
          const Text('الساعات المقترحة تقريبية. خد الرقم الصح من كتيب الجهاز.', style: _muted),
        ]),
      );

  Widget _tile(BuildContext context, Maint m) {
    final h = max(0, smart.totalOn(m.k) - m.base) / 3600, p = (h / m.hours).clamp(0.0, 1.0), due = p >= 1;
    return Glass(
      tint: due ? kOrange : null,
      onTap: () => _edit(context, m),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          GlossIcon(Icons.build, kGlow[due ? 'red' : 'sky']!, size: 42),
          _gap(10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(m.title, style: _h3), Text('${smart.find(m.k)?.$2.name ?? 'الجهاز مش ظاهر'}، ${hoursText(h)} من ${m.hours}', style: _muted)])),
          TextButton(
              onPressed: () {
                final old = m.base;
                m.base = smart.totalOn(m.k);
                smart.save();
                _snack(context, 'تمام، بدأنا نعد من الأول', undo: () {
                  m.base = old;
                  smart.save();
                });
              },
              child: const Text('خلصتها')),
        ]),
        _gap(8),
        ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(minHeight: 10, value: p, color: due ? kOrange : kGreen, backgroundColor: Colors.white12)),
      ]),
    );
  }

  Future<void> _edit(BuildContext context, Maint? m) async {
    final k = m?.k ?? await pickControl(context, title: 'صيانة أنهي جهاز؟');
    if (k == null || !context.mounted) return;
    final e = smart.find(k), pre = e == null ? null : presets[fxOf(e.$1, e.$2)];
    final t = TextEditingController(text: m?.title ?? pre?.$1 ?? 'صيانة ${e?.$2.name ?? ''}'), h = TextEditingController(text: '${m?.hours ?? pre?.$2 ?? 500}');
    final r = await showDialog<String>(
      context: context,
      builder: (x) => AlertDialog(
        title: Text(m == null ? 'تذكير جديد' : 'عدّل التذكير'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [TextField(controller: t, decoration: const InputDecoration(labelText: 'أفكرك بإيه؟')), _gap(10), TextField(controller: h, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'كل كام ساعة تشغيل؟'))]),
        actions: [if (m != null) TextButton(onPressed: () => Navigator.pop(x, 'del'), child: const Text('احذف', style: TextStyle(color: kRed))), TextButton(onPressed: () => Navigator.pop(x), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(x, 'ok'), child: const Text('حفظ'))],
      ),
    );
    if (r == 'del') smart.maint.remove(m);
    if (r == 'ok') {
      final hrs = max(1, int.tryParse(h.text) ?? 500);
      if (m == null) {
        smart.maint.add(Maint('${DateTime.now().millisecondsSinceEpoch}', t.text.trim(), k, hrs, smart.totalOn(k)));
      } else {
        m
          ..title = t.text.trim()
          ..hours = hrs;
      }
    }
    if (r != null) smart.save();
  }
}

// ---------------------------------------------------------------------- تقرير الأسبوع
class ReportScreen extends StatelessWidget {
  const ReportScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app, smart]),
        builder: (context, _) {
          final now = nowSec(), a = now - 7 * 86400, b = a - 7 * 86400, first = smart.log.isEmpty ? now : smart.log.first.t;
          final cur = smart.totalKwh(a, now), prev = smart.totalKwh(b, a), full = first <= b + 86400, diff = prev <= 0 ? 0.0 : (cur - prev) / prev * 100;
          final rows = [for (final (d, c) in smart.controls) (c.name, smart.kwh(Smart.key(d, c), a, now), smart.kwh(Smart.key(d, c), b, a), smart.secondsOn(Smart.key(d, c), a, now))]..sort((x, y) => y.$2.compareTo(x.$2));
          final up = full ? (rows.where((r) => r.$2 > r.$3 * 1.15 && r.$2 - r.$3 > .05).toList()..sort((x, y) => (y.$2 - y.$3).compareTo(x.$2 - x.$3))) : <(String, double, double, int)>[];
          final ev = app.events.where((e) => e.t.millisecondsSinceEpoch ~/ 1000 >= a).toList(), alarms = ev.where((e) => e.alarm).length;
          final days = [for (var i = 6; i >= 0; i--) (Smart.dayStart(i), smart.totalKwh(Smart.dayStart(i), i == 0 ? now : Smart.dayStart(i - 1)))], top = max(.001, days.map((e) => e.$2).reduce(max));
          const wd = ['ن', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'];
          return _page([
            Glass(
              tint: kGreen,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('آخر 7 أيام (تقديري)', style: _muted),
                Text('${egp(cur * smart.price)} جنيه', style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w800, height: 1.3)),
                Text(full && prev > 0 ? '${diff >= 0 ? 'أكتر' : 'أقل'} من الأسبوع اللي فات بـ ${diff.abs().round()}%' : 'المقارنة بالأسبوع اللي فات هتظهر بعد أسبوعين تسجيل.'),
              ]),
            ),
            Glass(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('يوم بيوم', style: _h3),
                _gap(),
                SizedBox(
                  height: 122,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    for (final (i, d) in days.indexed)
                      Expanded(
                        child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                          Container(margin: const EdgeInsets.symmetric(horizontal: 6), height: max(4, d.$2 / top * 92), decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: i == 6 ? const [Color(0xFFFFE08A), Color(0xFFF0A020)] : const [Color(0xFF7DFFB5), kGreen]))),
                          Text(wd[DateTime.fromMillisecondsSinceEpoch(d.$1 * 1000).weekday - 1], style: _muted),
                        ]),
                      ),
                  ]),
                ),
              ]),
            ),
            if (up.isNotEmpty) Glass(tint: kOrange, child: Text('أكتر حاجة زادت: ${up.first.$1}، بـ ${egp((up.first.$2 - up.first.$3) * smart.price)} جنيه عن الأسبوع اللي فات.', style: const TextStyle(fontWeight: FontWeight.w700))),
            Glass(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('الأكتر استهلاكًا', style: _h3),
                for (final r in rows.where((r) => r.$2 > 0).take(6)) Padding(padding: const EdgeInsets.only(top: 8), child: Row(children: [Expanded(child: Text(r.$1)), Text(hoursText(r.$4 / 3600), style: _muted), _gap(10), Text('${egp(r.$2 * smart.price)} ج', style: const TextStyle(fontWeight: FontWeight.w800))])),
                if (cur <= 0) const Text('لسه مفيش تشغيل متسجل. السجل بيبدأ من النسخة دي.', style: _muted),
              ]),
            ),
            Glass(child: Row(children: [Expanded(child: Text('الإنذارات: $alarms')), Expanded(child: Text('الأحداث: ${ev.length}'))])),
            PressButton('شارك التقرير', icon: Icons.share, onTap: () => Share.share('تقرير بيتي، آخر 7 أيام\nالكهربا (تقديري): ${egp(cur * smart.price)} جنيه، ${cur.toStringAsFixed(1)} كيلو وات ساعة\n${rows.where((r) => r.$2 > 0).take(5).map((r) => '${r.$1}: ${hoursText(r.$4 / 3600)}، ${egp(r.$2 * smart.price)} جنيه').join('\n')}\nالإنذارات: $alarms')),
            SwitchListTile(
                title: const Text('فكرني بالتقرير كل أسبوع'),
                value: smart.weekly,
                onChanged: (v) {
                  smart.weekly = v;
                  smart.save();
                  unawaited(app.notifier.weekly(v));
                }),
          ]);
        },
      );
}

// ---------------------------------------------------------------------- وضع السفر
class AwayScreen extends StatefulWidget {
  const AwayScreen({super.key});

  @override
  State<AwayScreen> createState() => _AwayScreenState();
}

class _AwayScreenState extends State<AwayScreen> {
  final Set<String> keys = {};
  TimeOfDay from = const TimeOfDay(hour: 18, minute: 0), to = const TimeOfDay(hour: 23, minute: 30);

  @override
  void initState() {
    super.initState();
    for (final d in smart.awayDevices) {
      final a = d.away!;
      for (final c in (a['c'] as List? ?? const [])) {
        keys.add('${d.id}|$c');
      }
      if (a['from'] is num) from = TimeOfDay(hour: (a['from'] as num).toInt() ~/ 60, minute: (a['from'] as num).toInt() % 60);
      if (a['to'] is num) to = TimeOfDay(hour: (a['to'] as num).toInt() ~/ 60 % 24, minute: (a['to'] as num).toInt() % 60);
    }
    if (keys.isEmpty) keys.addAll(_lamps.take(4).map((e) => Smart.key(e.$1, e.$2)));
  }

  List<(Device, Comp)> get _lamps => smart.controls.where((e) => e.$1.away != null && fxOf(e.$1, e.$2) == 'lamp').toList();
  String _tm(TimeOfDay t) => hm(DateTime(2026, 1, 1, t.hour, t.minute));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final on = smart.awayOn, l = _lamps;
          return _page([
            Glass(
              tint: on ? kGreen : null,
              child: Row(children: [
                GlossIcon(Icons.flight, kGlow[on ? 'green' : 'sky']!, size: 52),
                _gap(),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(on ? 'شغال' : 'مقفول', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)), const Text('النور بيفتح ويقفل على مدد مختلفة كأن حد في البيت. الأجهزة بتعملها لوحدها، فالموبايل ممكن يبقى مقفول.', style: _muted)])),
              ]),
            ),
            Row(children: [
              for (final (i, e) in [('من', from), ('لحد', to)].indexed) ...[
                if (i > 0) _gap(10),
                Expanded(
                  child: Glass(
                    onTap: () async {
                      final t = await showTimePicker(context: context, initialTime: e.$2);
                      if (t != null) setState(() => i == 0 ? from = t : to = t);
                    },
                    child: Column(children: [Text(e.$1, style: _muted), Text(_tm(e.$2), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800))]),
                  ),
                ),
              ],
            ]),
            const Text('أنهي لمبات؟', style: _h3),
            if (l.isEmpty) const Glass(tint: kOrange, child: Text('محتاج جهاز SmartNode عليه نور بسوفت 0.5 أو أحدث. حدّث السوفت من صفحة الحرق، والجهاز هيظهر هنا لوحده.')),
            for (final (d, c) in l)
              CheckboxListTile(
                value: keys.contains(Smart.key(d, c)),
                title: Text(c.name),
                subtitle: Text(roomTitle(smart.roomOf(d, c)), style: _muted),
                onChanged: (v) => setState(() => v == true ? keys.add(Smart.key(d, c)) : keys.remove(Smart.key(d, c))),
              ),
            if (l.isNotEmpty)
              PressButton(on ? 'رجعت، اقفله' : 'أنا مسافر، شغّله', icon: on ? Icons.home : Icons.flight_takeoff, color: on ? Colors.amber : kGreen, onTap: on || keys.isNotEmpty
                  ? () {
                      smart.setAway(!on, keys, from.hour * 60 + from.minute, to.hour * 60 + to.minute);
                      _snack(context, on ? 'وضع السفر اتقفل' : 'اتبعت للأجهزة. رحلة سعيدة');
                    }
                  : null),
            const Text('النور بس هو اللي بيشتغل. السخان والموتور والبوابة عمرهم ما بيدخلوا فيه.', style: _muted),
          ]);
        },
      );
}

// ---------------------------------------------------------------------- كود الضيف
class GuestScreen extends StatefulWidget {
  const GuestScreen({super.key});

  @override
  State<GuestScreen> createState() => _GuestScreenState();
}

class _GuestScreenState extends State<GuestScreen> {
  final name = TextEditingController();
  int mins = 60;
  bool once = true;

  List<Device> get gates => app.sortedDevices.where((d) => d.tag == 'gate').toList();

  void _make(Device g) {
    final code = '${1000 + Random.secure().nextInt(9000)}${Random.secure().nextInt(90) + 10}';
    final n = name.text.trim().isEmpty ? 'ضيف' : name.text.trim();
    app.publish('${app.settings.prefix}/${g.topic}/cmd', 'GUEST ${jsonEncode({'code': code, 'name': n, 'mins': mins, 'once': once})}');
    smart.guests.insert(0, GuestCode(code, n, g.id, nowSec() + mins * 60, once));
    name.clear();
    smart.save();
  }

  void _share(GuestCode g) {
    final d = app.devices[g.dev];
    Share.share('كود الدخول: ${g.code}\n${g.once ? 'لمرة واحدة، و' : ''}شغال لحد ${hm(DateTime.fromMillisecondsSinceEpoch(g.until * 1000))}.\nاتصل بواي فاي البيت وافتح http://${d?.ip ?? ''} واكتب الكود، أو ابعته لبوت البوابة على تليجرام.');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app, smart]),
        builder: (context, _) {
          smart.guests.removeWhere((g) => g.until < nowSec() - 86400);
          final gs = gates;
          return _page([
            if (gs.isEmpty)
              const Glass(tint: kOrange, child: Text('مفيش بوابة DoorKit متصلة بالسيرفر. افتح البوابات ← البوابة ← إعدادات MQTT وشغّلها، وهتظهر هنا.'))
            else if (!gs.any((g) => g.guest))
              const Glass(tint: kOrange, child: Text('سوفت البوابة قديم. احرق "البوابة DoorKit" من الأبلكيشن أو من صفحة الحرق (إعداداتك وكروتك هتفضل موجودة)، وأكواد الضيوف هتشتغل.'))
            else
              Glass(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Text('كود جديد', style: _h3),
                  _gap(8),
                  TextField(controller: name, decoration: const InputDecoration(labelText: 'لمين؟ (اختياري)', hintText: 'السباك')),
                  _gap(10),
                  Wrap(spacing: 8, children: [for (final (m, l) in [(60, 'ساعة'), (180, '3 ساعات'), (1440, 'يوم'), (10080, 'أسبوع')]) ChoiceChip(label: Text(l), selected: mins == m, onSelected: (_) => setState(() => mins = m))]),
                  SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('يفتح مرة واحدة بس'), value: once, onChanged: (v) => setState(() => once = v)),
                  PressButton('اعمل الكود', icon: Icons.key, onTap: () => _make(gs.firstWhere((g) => g.guest))),
                ]),
              ),
            for (final g in smart.guests)
              Glass(
                tint: g.until > nowSec() ? kGreen : null,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(g.name, style: _h3), Text(g.until > nowSec() ? 'لحد ${hm(DateTime.fromMillisecondsSinceEpoch(g.until * 1000))}${g.once ? '، مرة واحدة' : ''}' : 'انتهى', style: _muted)])), Text(g.code, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: 3))]),
                  Row(children: [
                    TextButton.icon(onPressed: () => _share(g), icon: const Icon(Icons.share, size: 18), label: const Text('ابعته')),
                    TextButton(
                        onPressed: () {
                          final d = app.devices[g.dev];
                          if (d != null && g.until > nowSec()) app.publish('${app.settings.prefix}/${d.topic}/cmd', 'GUEST ${jsonEncode({'code': g.code, 'del': true})}');
                          smart.guests.remove(g);
                          smart.save();
                        },
                        child: Text(g.until > nowSec() ? 'الغيه' : 'شيله', style: const TextStyle(color: kRed))),
                  ]),
                ]),
              ),
            const Text('الضيف بيكتب الكود في صفحة البوابة وهو على واي فاي البيت، أو يبعته لبوت تليجرام بتاعها. ولو البوابة رفضت الكود هتظهرلك رسالة.', style: _muted),
          ]);
        },
      );
}

// ---------------------------------------------------------------------- مفاتيح على شاشة الموبايل
class WidgetScreen extends StatelessWidget {
  const WidgetScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app, smart]),
        builder: (context, _) => _page([
          const Glass(child: Text('اختار لحد 4 مفاتيح، وحطهم على الشاشة الرئيسية بتاعة الموبايل. الدوسة بتبعت الأمر على طول من غير ما الأبلكيشن يفتح.')),
          for (final (i, w) in smart.widgetKeys.indexed)
            Glass(
              padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
              child: Row(children: [
                GlossIcon('${w[0]}'.startsWith('scene:') ? Icons.auto_awesome : fxIcon(smart.find('${w[0]}') == null ? '' : fxOf(smart.find('${w[0]}')!.$1, smart.find('${w[0]}')!.$2)), kGlow['green']!, size: 38),
                _gap(10),
                Expanded(child: Text('${w[0]}'.startsWith('scene:') ? 'مشهد ${smart.scenes['${w[0]}'.substring(6)]?.name ?? ''}' : smart.find('${w[0]}')?.$2.name ?? 'جهاز مش ظاهر', style: _h3)),
                IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      smart.widgetKeys.removeAt(i);
                      smart.save();
                      unawaited(smart.pushWidget());
                    }),
              ]),
            ),
          if (smart.widgetKeys.length < 4)
            PressButton('ضيف مفتاح', icon: Icons.add, ghost: true, onTap: () async {
              final k = await pickControl(context, title: 'أنهي مفتاح؟', scenes: true);
              if (k == null) return;
              final e = smart.find(k);
              // S.Garage مبيفهمش TOGGLE، والبوابة أمر فتح بس
              smart.widgetKeys.add([k, e != null && e.$1.tag == 'gate' ? 'ON' : 'TOGGLE']);
              smart.save();
              unawaited(smart.pushWidget());
            }),
          PressButton('حطها على شاشة الموبايل', icon: Icons.add_to_home_screen, onTap: smart.widgetKeys.isEmpty
              ? null
              : () async {
                  await smart.pushWidget();
                  final ok = await Native.pinWidget();
                  if (context.mounted) _snack(context, ok ? 'وافق على الرسالة اللي ظهرت، وهتلاقيها على الشاشة' : 'اضغط ضغطة طويلة على الشاشة الرئيسية ← الأدوات (Widgets) ← بيتي');
                }),
          const Text('مفتاح البوابة من هنا بيفتح على طول، فلو موبايلك بيتفتح من غير باسورد متحطوش.', style: _muted),
        ]),
      );
}

// ---------------------------------------------------------------------- مين هيستخدم الموبايل ده
class ModesScreen extends StatelessWidget {
  const ModesScreen({super.key});

  static Future<String?> askPin(BuildContext context, String title) {
    final t = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (x) => AlertDialog(
        title: Text(title),
        content: TextField(controller: t, autofocus: true, obscureText: true, keyboardType: TextInputType.number, maxLength: 6, decoration: const InputDecoration(labelText: 'رقم سري (4 أرقام أو أكتر)')),
        actions: [TextButton(onPressed: () => Navigator.pop(x), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(x, t.text), child: const Text('تمام'))],
      ),
    );
  }

  /// الخروج من حساب الأولاد أو وضع الكبار
  static Future<void> exit(BuildContext context) async {
    if (smart.pin.isNotEmpty) {
      final p = await askPin(context, 'الرقم السري');
      if (p == null) return;
      if (!smart.checkPin(p)) {
        if (context.mounted) _snack(context, 'الرقم غلط');
        return;
      }
    }
    smart.setMode('normal');
  }

  Future<bool> _needPin(BuildContext context) async {
    if (smart.pin.isNotEmpty) return true;
    final p = await askPin(context, 'اعمل رقم سري عشان ترجع بيه');
    if (p == null || p.length < 4) {
      if (p != null && context.mounted) _snack(context, 'لازم 4 أرقام على الأقل');
      return false;
    }
    smart.pin = Smart.hash(p);
    smart.save();
    return true;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app, smart]),
        builder: (context, _) => _page([
          Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [GlossIcon(Icons.child_care, kGlow['pink']!), _gap(10), const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('حساب الأولاد', style: _h3), Text('الغرف اللي تختارها بس. من غير بوابة ولا سخان ولا إعدادات.', style: _muted)]))]),
              _gap(8),
              if (app.rooms.isEmpty) const Text('اعمل الغرف الأول من "رتّب بيتك".', style: _muted),
              Wrap(spacing: 8, children: [
                for (final r in app.rooms)
                  FilterChip(
                      label: Text(r),
                      selected: smart.kidRooms.contains(r),
                      onSelected: (v) {
                        v ? smart.kidRooms.add(r) : smart.kidRooms.remove(r);
                        smart.save();
                      }),
              ]),
              _gap(8),
              PressButton('حوّل الموبايل ده لحساب أولاد', onTap: smart.kidRooms.isEmpty
                  ? null
                  : () async {
                      if (await _needPin(context) && context.mounted) {
                        Navigator.of(context).popUntil((r) => r.isFirst);
                        smart.setMode('kids');
                      }
                    }),
            ]),
          ),
          Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [GlossIcon(Icons.elderly, kGlow['green']!), _gap(10), const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('وضع الكبار', style: _h3), Text('شاشة واحدة بأربع زراير كبيرة، وزرار اتصال بيك.', style: _muted)]))]),
              for (var i = 0; i < 4; i++)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('الزرار ${i + 1}'),
                  trailing: Text(i < smart.elderKeys.length ? _nm(smart.elderKeys[i]) : 'اختار', style: const TextStyle(color: kGreen, fontWeight: FontWeight.w700)),
                  onTap: () async {
                    final k = await pickControl(context, title: 'الزرار ${i + 1}', scenes: true, none: i < smart.elderKeys.length);
                    if (k == null) return;
                    if (k.isEmpty) {
                      smart.elderKeys.removeAt(i);
                    } else {
                      i < smart.elderKeys.length ? smart.elderKeys[i] = k : smart.elderKeys.add(k);
                    }
                    smart.save();
                  },
                ),
              TextFormField(
                  initialValue: smart.elderPhone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'رقمك (زرار "كلّمني")'),
                  onChanged: (v) {
                    smart.elderPhone = v.trim();
                    smart.save();
                  }),
              _gap(10),
              PressButton('حوّل الموبايل ده لوضع الكبار', onTap: smart.elderKeys.isEmpty
                  ? null
                  : () {
                      Navigator.of(context).popUntil((r) => r.isFirst);
                      smart.setMode('elder');
                    }),
            ]),
          ),
          const Text('الحساب ده بيقفل شاشات الأبلكيشن على الموبايل نفسه. بيانات السيرفر بتفضل متخزنة عليه، فهو مناسب للأولاد، مش حماية من حد متخصص.', style: _muted),
        ]),
      );

  static String _nm(String k) => k.startsWith('scene:') ? 'مشهد ${smart.scenes[k.substring(6)]?.name ?? ''}' : smart.find(k)?.$2.name ?? 'مش ظاهر';
}

class KidsHome extends StatelessWidget {
  const KidsHome({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('أوضتي'), actions: [IconButton(tooltip: 'خروج', icon: const Icon(Icons.lock_outline), onPressed: () => ModesScreen.exit(context))]),
        body: ListenableBuilder(
          listenable: Listenable.merge([app, smart]),
          builder: (context, _) => _page([
            for (final r in app.rooms.where(smart.kidRooms.contains)) ...[
              Text(r, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              Wrap(spacing: 12, runSpacing: 12, children: [
                for (final (d, c) in smart.inRoom(r).where((e) => !const ['gate', 'heater', 'pump'].contains(fxOf(e.$1, e.$2)))) _BigKey(d, c),
              ]),
            ],
            if (!app.rooms.any((r) => smart.kidRooms.contains(r) && smart.inRoom(r).isNotEmpty)) const Text('لسه مفيش أجهزة في أوضتك.', style: _muted),
          ]),
        ),
      );
}

class _BigKey extends StatelessWidget {
  final Device d;
  final Comp c;
  const _BigKey(this.d, this.c);

  @override
  Widget build(BuildContext context) {
    final on = Smart.isOn(c), w = (MediaQuery.of(context).size.width - 28 - 12) / 2;
    return SizedBox(
      width: w,
      height: 150,
      child: Glass(
        tint: on ? Colors.amber : null,
        onTap: () {
          HapticFeedback.lightImpact();
          smart.turn(d, c, !on);
        },
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [GlossIcon(fxIcon(fxOf(d, c)), _fxGlow(fxOf(d, c), on), size: 66), _gap(8), Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))]),
      ),
    );
  }
}

class ElderHome extends StatelessWidget {
  const ElderHome({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: ListenableBuilder(
            listenable: Listenable.merge([app, smart]),
            builder: (context, _) => Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (app.conn != ConnState.on) const Padding(padding: EdgeInsets.only(bottom: 10), child: Text('مفيش اتصال. اتأكد من النت.', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, color: Colors.amber))),
                for (final k in smart.elderKeys) Expanded(child: Padding(padding: const EdgeInsets.only(bottom: 12), child: _key(context, k))),
                if (smart.elderPhone.isNotEmpty)
                  SizedBox(height: 84, child: Glass(tint: kRed, onTap: () => launchUrl(Uri.parse('tel:${smart.elderPhone}')), child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.call, size: 34), SizedBox(width: 12), Text('كلّمني', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800))]))),
                TextButton(onLongPress: () => ModesScreen.exit(context), onPressed: () => _snack(context, 'اضغط ضغطة طويلة عشان ترجع للأبلكيشن الكامل'), child: const Text('الأبلكيشن الكامل', style: TextStyle(color: Colors.white54))),
              ]),
            ),
          ),
        ),
      );

  Widget _key(BuildContext context, String k) {
    if (k.startsWith('scene:')) {
      final s = smart.scenes[k.substring(6)];
      return Glass(
          tint: kBlue,
          onTap: () {
            HapticFeedback.mediumImpact();
            smart.runScene(s?.id ?? '');
            _snack(context, '${s?.name}: تم');
          },
          child: Row(children: [GlossIcon(Icons.auto_awesome, kGlow['sky']!, size: 64), _gap(16), Expanded(child: Text(s?.name ?? '', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)))]));
    }
    final e = smart.find(k);
    if (e == null) return const Glass(child: Center(child: Text('الجهاز مش ظاهر', style: TextStyle(fontSize: 22))));
    final (d, c) = e;
    final on = Smart.isOn(c), fx = fxOf(d, c);
    return Glass(
      tint: on ? Colors.amber : null,
      onTap: () {
        HapticFeedback.mediumImpact();
        fx == 'gate' ? app.command(d, c, 'ON') : smart.turn(d, c, !on);
      },
      child: Row(children: [
        GlossIcon(fxIcon(fx), _fxGlow(fx, on), size: 64),
        _gap(16),
        Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, height: 1.3)), Text(fx == 'gate' ? 'دوس عشان تفتح' : on ? 'شغال' : 'مطفي', style: TextStyle(fontSize: 19, color: on ? Colors.amber : Colors.white60))])),
      ]),
    );
  }
}

// ---------------------------------------------------------------------- المزيد: كل حاجة في الأبلكيشن
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    void page(String t, Widget w) => pushPage(context, t, w);
    final shell = HomeShell.of(context);
    final now = <(String, String, IconData, String, VoidCallback)>[
      ('الكهربا بالجنيه', 'مين بيسحب وبكام', Icons.bolt, 'amber', () => page('الكهربا', const PowerScreen())),
      ('كود ضيف', 'للبوابة، بمدة', Icons.key, 'green', () => page('كود الضيف', const GuestScreen())),
      ('وضع السفر', 'النور كأنكم موجودين', Icons.flight, 'sky', () => page('وضع السفر', const AwayScreen())),
      ('الصيانة', 'بساعات التشغيل', Icons.build, 'navy', () => page('الصيانة', const MaintScreen())),
      ('تقرير الأسبوع', 'صرفت كام وإيه زاد', Icons.bar_chart, 'green', () => page('تقرير الأسبوع', const ReportScreen())),
      ('مفاتيح الشاشة', 'على شاشة الموبايل', Icons.add_to_home_screen, 'pink', () => page('مفاتيح على شاشة الموبايل', const WidgetScreen())),
      ('الأولاد والكبار', 'شاشة على قد كل واحد', Icons.family_restroom, 'amber', () => page('مين هيستخدم الموبايل ده؟', const ModesScreen())),
      ('الطوارئ', 'غاز، مية، حريق', Icons.emergency_share, 'red', () => openSos(context)),
    ];
    final old = <(String, String, IconData, String, VoidCallback)>[
      ('لوحتي', 'زراير وقرايات على مزاجك', Icons.dashboard_customize, 'sky', () => shell?.goTo(2)),
      ('سيرفري', 'سيرفر البيت وأبلكيشناته', Icons.dns, 'navy', () => shell?.goTo(4)),
      ('البوابات', 'كروت وأكواد ومستخدمين', Icons.garage, 'green', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GatesScreen()))),
      ('احرق من الموبايل', 'بكابل OTG', Icons.usb, 'amber', () => HubScreen.openModule(context, 'flash')),
      ('الأحداث', 'كل اللي حصل', Icons.notifications_active, 'red', () => openEvents(context)),
      ('رتّب بيتك', 'الغرف والأجهزة', Icons.home_work, 'green', () => page('رتّب بيتك', const HouseSetupScreen())),
      ('الشرح والفيديوهات', 'خطوة بخطوة', Icons.ondemand_video, 'pink', () => HubScreen.openModule(context, 'help')),
      ('الإعدادات والمشاركة', 'السيرفر والـ QR', Icons.settings, 'navy', () => openSettings(context)),
    ];
    Widget grid(List<(String, String, IconData, String, VoidCallback)> l) => GridView.count(
          crossAxisCount: MediaQuery.of(context).size.width > 600 ? 4 : 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.24,
          children: [
            for (final m in l)
              Glass(
                onTap: m.$5,
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  GlossIcon(m.$3, kGlow[m.$4]!, size: 42),
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(m.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, height: 1.3)), Text(m.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: _muted.copyWith(fontSize: 11.5, height: 1.3))]),
                ]),
              ),
          ],
        );
    return _page([const Text('الجديد', style: _h3), grid(now), const Text('كل حاجة تانية', style: _h3), grid(old)]);
  }
}

// ---------------------------------------------------------------------- الشريط العايم تحت
class GlossDock extends StatelessWidget {
  final int index; // 0 رئيسية، 1 أجهزتي، 2 لوحتي، 3 مصمم، 4 سيرفري، 5 المزيد، 6 اسأل
  final ValueChanged<int> onTap;
  const GlossDock({super.key, required this.index, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final sel = index == 2 || index == 4 ? 5 : index;
    Widget item(int i, IconData ic, String t) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => onTap(i),
            child: SizedBox(height: 57, child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(ic, size: 23, color: sel == i ? const Color(0xFF7DFFB5) : Colors.white60), Text(t, style: TextStyle(fontSize: 11.5, height: 1.4, fontWeight: FontWeight.w700, color: sel == i ? const Color(0xFF7DFFB5) : Colors.white60))])),
          ),
        );
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
          Material(
            color: Colors.transparent,
            child: Container(
              margin: const EdgeInsets.only(top: 14),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xF2223A5C), Color(0xF20F1D30)]),
                border: Border.all(color: Colors.white24),
                boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 24, offset: Offset(0, 12))],
              ),
              child: Row(children: [item(0, Icons.home_rounded, 'الرئيسية'), item(1, Icons.devices_other, 'أجهزتي'), const SizedBox(width: 74), item(3, Icons.design_services, 'المصمم'), item(5, Icons.menu, 'المزيد')]),
            ),
          ),
          Semantics(
            button: true,
            label: 'اسأل بيتك',
            child: GestureDetector(
              onTap: () => onTap(6),
              child: Container(
                width: 62,
                height: 60,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(23), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF7DFFB5), kGreen]), boxShadow: const [BoxShadow(color: Color(0xFF0A7A3D), offset: Offset(0, 5)), BoxShadow(color: Color(0x6616C062), blurRadius: 20, offset: Offset(0, 14))]),
                child: const Icon(Icons.mic, size: 29, color: Color(0xFF04210F)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
