import 'dart:convert';

/// لوحة مخصصة زي IoT MQTT Panel: كل عنصر مربوط بتوبيك MQTT تختاره إنت
/// بيشتغل مع أي جهاز (SmartNode أو Tasmota أو Sabry أو أي حاجة بتتكلم MQTT)
class PanelItem {
  String id;
  String kind; // switch | button | slider | value | text
  String title;
  String pubTopic; // بيبعت عليه
  String subTopic; // بيقرا منه
  String onPayload;
  String offPayload;
  String jsonKey; // لو الرسالة JSON: المفتاح (مثلاً temperature أو ENERGY.Power)
  String unit;
  double min;
  double max;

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
  });

  Map<String, dynamic> toJson() => {
        'id': id, 'kind': kind, 'title': title, 'pub': pubTopic, 'sub': subTopic, 'on': onPayload, 'off': offPayload,
        'key': jsonKey, 'unit': unit, 'min': min, 'max': max,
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
      );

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

const Map<String, String> kPanelKinds = {
  'switch': 'مفتاح (تشغيل / إطفاء)',
  'button': 'زرار (يبعت رسالة واحدة)',
  'slider': 'Slider (رقم)',
  'value': 'قراءة حساس (رقم + وحدة)',
  'text': 'نص',
};
