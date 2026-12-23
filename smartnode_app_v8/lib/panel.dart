import 'package:flutter/material.dart';
import 'dart:convert';

/// لوحة مخصصة زي IoT MQTT Panel: كل عنصر مربوط بتوبيك MQTT تختاره إنت
/// بيشتغل مع أي جهاز (SmartNode أو Tasmota أو S.Garage أو أي حاجة بتتكلم MQTT)
/// خطوة في مشهد: أمر لمكون في جهاز، وبعدها استنى شوية
/// لو device فاضي: comp هو توبيك MQTT مباشر
class SceneStep {
  String device;
  String comp;
  String cmd;
  double wait;
  SceneStep({this.device = '', this.comp = '', this.cmd = 'ON', this.wait = 0});
  Map<String, dynamic> toJson() => {'d': device, 'c': comp, 'm': cmd, 'w': wait};
  static SceneStep fromJson(Map<String, dynamic> j) =>
      SceneStep(device: '${j['d'] ?? ''}', comp: '${j['c'] ?? ''}', cmd: '${j['m'] ?? 'ON'}', wait: (j['w'] as num?)?.toDouble() ?? 0);
}

class PanelItem {
  String id;
  String kind; // switch | button | slider | value | text | dpad | joystick | scene
  String title;
  String pubTopic; // بيبعت عليه
  String subTopic; // بيقرا منه
  String onPayload;
  String offPayload;
  String jsonKey; // لو الرسالة JSON: المفتاح (مثلاً temperature أو ENERGY.Power)
  String unit;
  double min;
  double max;
  // المشهد
  List<SceneStep> steps;
  bool repeat;
  // الجويستك: يبعت كل كام ملي ثانية
  int everyMs;
  // الغرفة (فاضي = من غير غرفة)، والأيقونة واللون
  String room;
  String icon;
  int color;

  PanelItem({
    required this.id,
    this.kind = 'switch',
    this.title = '',
    this.pubTopic = '',
    this.subTopic = '',
    this.onPayload = 'ON',
    this.offPayload = 'OFF',
    this.jsonKey = '',
    this.unit = '',
    this.min = 0,
    this.max = 100,
    List<SceneStep>? steps,
    this.repeat = false,
    this.everyMs = 150,
    this.room = '',
    this.icon = '',
    this.color = 0,
  }) : steps = steps ?? [];

  Map<String, dynamic> toJson() => {
        'id': id, 'kind': kind, 'title': title, 'pub': pubTopic, 'sub': subTopic, 'on': onPayload, 'off': offPayload,
        'key': jsonKey, 'unit': unit, 'min': min, 'max': max,
        if (steps.isNotEmpty) 'steps': steps.map((e) => e.toJson()).toList(),
        if (repeat) 'rep': true,
        if (kind == 'joystick') 'ms': everyMs,
        if (room.isNotEmpty) 'room': room,
        if (icon.isNotEmpty) 'icon': icon,
        if (color != 0) 'color': color,
      };

  static PanelItem fromJson(Map<String, dynamic> j) => PanelItem(
        id: '${j['id']}',
        kind: '${j['kind'] ?? 'switch'}',
        title: '${j['title'] ?? ''}',
        pubTopic: '${j['pub'] ?? ''}',
        subTopic: '${j['sub'] ?? ''}',
        onPayload: '${j['on'] ?? 'ON'}',
        offPayload: '${j['off'] ?? 'OFF'}',
        jsonKey: '${j['key'] ?? ''}',
        unit: '${j['unit'] ?? ''}',
        min: (j['min'] as num?)?.toDouble() ?? 0,
        max: (j['max'] as num?)?.toDouble() ?? 100,
        steps: ((j['steps'] as List?) ?? []).map((e) => SceneStep.fromJson(e as Map<String, dynamic>)).toList(),
        repeat: j['rep'] == true,
        everyMs: (j['ms'] as num?)?.toInt() ?? 150,
        room: '${j['room'] ?? ''}',
        icon: '${j['icon'] ?? ''}',
        color: (j['color'] as num?)?.toInt() ?? 0,
      );

  /// أوامر الأسهم: فوق، تحت، يمين، شمال (مفصولين بفاصلة) والوقوف لما تسيب
  List<String> get dpadCmds {
    final l = onPayload.split(',').map((e) => e.trim()).toList();
    while (l.length < 4) {
      l.add(['F', 'B', 'R', 'L'][l.length]);
    }
    return l;
  }

  /// القيمة اللي هتتعرض من آخر رسالة على التوبيك
  String extract(String? raw) {
    if (raw == null) return '--';
    if (jsonKey.isEmpty) return raw;
    try {
      dynamic v = jsonDecode(raw);
      for (final part in jsonKey.split('.')) {
        if (v is Map) {
          v = v[part];
        } else {
          return '--';
        }
      }
      if (v == null) return '--';
      if (v is num) return v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
      return '$v';
    } catch (_) {
      return raw;
    }
  }
}

/// أيقونات المفاتيح: الاسم ← الشكل
const Map<String, IconData> kPanelIcons = {
  'bulb': Icons.lightbulb,
  'lamp': Icons.light,
  'strip': Icons.wb_iridescent,
  'fan': Icons.air,
  'ac': Icons.ac_unit,
  'heater': Icons.local_fire_department,
  'plug': Icons.power,
  'tv': Icons.tv,
  'door': Icons.door_front_door,
  'lock': Icons.lock,
  'garage': Icons.garage,
  'gate': Icons.fence,
  'curtain': Icons.curtains,
  'pump': Icons.water_drop,
  'valve': Icons.plumbing,
  'heaterw': Icons.hot_tub,
  'bell': Icons.notifications,
  'siren': Icons.campaign,
  'camera': Icons.videocam,
  'wifi': Icons.wifi,
  'power': Icons.power_settings_new,
  'all': Icons.select_all,
  'temp': Icons.thermostat,
  'humid': Icons.water,
  'motion': Icons.directions_run,
  'gas': Icons.gas_meter,
  'energy': Icons.bolt,
  'car': Icons.directions_car,
  'robot': Icons.smart_toy,
  'star': Icons.star,
};

/// ألوان المفتاح وهو شغال
const List<int> kPanelColors = [0xFF16C062, 0xFFFFEB3B, 0xFFFF9800, 0xFFF44336, 0xFFE91E63, 0xFF9C27B0, 0xFF2196F3, 0xFF00BCD4, 0xFFFFFFFF];

/// أيقونة مقترحة من الاسم (لو اليوزر ماختارش)
String guessIcon(String title, String kind) {
  final t = title.toLowerCase();
  const m = {
    'نور': 'bulb', 'لمبة': 'bulb', 'light': 'bulb', 'نجفة': 'lamp', 'أباجورة': 'lamp', 'ليد': 'strip', 'led': 'strip',
    'مروحة': 'fan', 'شفاط': 'fan', 'fan': 'fan', 'تكييف': 'ac', 'تكيف': 'ac', 'سخان': 'heaterw', 'دفاية': 'heater',
    'فيشة': 'plug', 'بريزة': 'plug', 'تلفزيون': 'tv', 'شاشة': 'tv', 'باب': 'door', 'قفل': 'lock', 'جراج': 'garage',
    'بوابة': 'gate', 'ستارة': 'curtain', 'موتور': 'pump', 'مضخة': 'pump', 'ري': 'valve', 'محبس': 'valve', 'جرس': 'bell',
    'إنذار': 'siren', 'انذار': 'siren', 'بازر': 'siren', 'كاميرا': 'camera', 'الكل': 'all', 'حرارة': 'temp', 'رطوبة': 'humid',
    'حركة': 'motion', 'غاز': 'gas', 'كهربا': 'energy', 'عربية': 'car', 'روبوت': 'robot',
  };
  for (final e in m.entries) {
    if (t.contains(e.key)) return e.value;
  }
  return switch (kind) { 'value' => 'temp', 'scene' => 'star', 'dpad' || 'joystick' => 'car', 'button' => 'power', _ => 'bulb' };
}

const Map<String, String> kPanelKinds = {
  'switch': 'مفتاح (تشغيل / إطفاء)',
  'button': 'زرار (يبعت رسالة واحدة)',
  'slider': 'Slider (رقم)',
  'value': 'قراءة حساس (رقم + وحدة)',
  'text': 'نص',
  'dpad': 'أسهم عربية / روبوت',
  'joystick': 'جويستك',
  'scene': 'مشهد (أوامر ورا بعض)',
};
