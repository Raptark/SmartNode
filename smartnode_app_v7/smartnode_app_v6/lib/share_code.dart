import 'dart:convert';

import 'app_state.dart';
import 'panel.dart';

/// أكواد المشاركة (QR):
/// 1) إعدادات البيت: لينك بيفتح أبلكيشن الويب متظبط، وأبلكيشن الأندرويد بيقراه بالكاميرا
///    https://raptark.github.io/SmartNode/#sn=<base64url>
/// 2) لوحة: snpanel:<base64url>
const String kWebApp = 'https://raptark.github.io/SmartNode/';

String _b64(String s) => base64Url.encode(utf8.encode(s)).replaceAll('=', '');

String _unb64(String s) {
  var t = s.trim();
  while (t.length % 4 != 0) {
    t += '=';
  }
  return utf8.decode(base64Url.decode(t));
}

/// كود إعدادات البيت (السيرفر + اليوزر + الباسورد + أجهزة S.Garage)
String homeShareLink(AppState a) {
  final s = a.settings;
  final j = <String, dynamic>{
    'v': 1,
    'h': s.host,
    'p': s.port,
    't': s.tls ? 1 : 0,
    'u': s.user,
    'k': s.pass,
    'x': s.prefix,
    if (a.sabry.isNotEmpty) 'sb': a.sabry.map((e) => e.toJson()).toList(),
  };
  return '$kWebApp#sn=${_b64(jsonEncode(j))}';
}

String panelShareCode(List<PanelItem> items) => 'snpanel:${_b64(jsonEncode({'v': 1, 'items': items.map((e) => e.toJson()).toList()}))}';

/// نتيجة قراءة كود
class SharedThing {
  Settings? settings;
  List<SabryEntry> sabry = [];
  List<PanelItem>? panel;
  String? error;
}

SharedThing parseShareCode(String raw) {
  final r = SharedThing();
  final text = raw.trim();
  try {
    if (text.startsWith('snpanel:')) {
      final j = jsonDecode(_unb64(text.substring(8))) as Map<String, dynamic>;
      if ((j['v'] as num? ?? 1) > 1) {
        r.error = 'اللوحة دي معمولة بإصدار أحدث من الأبلكيشن. حدّث الأبلكيشن وجرب تاني';
        return r;
      }
      r.panel = (j['items'] as List).map((e) => PanelItem.fromJson(e as Map<String, dynamic>)).toList();
      return r;
    }
    final i = text.indexOf('#sn=');
    if (i >= 0) {
      final j = jsonDecode(_unb64(text.substring(i + 4))) as Map<String, dynamic>;
      r.settings = Settings()
        ..host = '${j['h'] ?? ''}'
        ..port = (j['p'] as num?)?.toInt() ?? 8883
        ..tls = j['t'] != 0
        ..user = '${j['u'] ?? ''}'
        ..pass = '${j['k'] ?? ''}'
        ..prefix = '${j['x'] ?? 'smarthome'}';
      r.sabry = ((j['sb'] as List?) ?? []).map((e) => SabryEntry.fromJson(e as Map<String, dynamic>)).toList();
      return r;
    }
  } catch (_) {}
  r.error = 'الكود ده مش من أبلكيشن SmartNode';
  return r;
}
