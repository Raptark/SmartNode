// أسماء وأيقونات وطريقة عرض حالة كل مكون (نفس اللي في أبلكيشن الويب)

const Map<String, String> kAlias = {
  'light': 'relay', 'motion': 'pir', 'door': 'binary', 'reed': 'binary', 'water': 'binary', 'flame': 'binary',
  'smoke': 'binary', 'vibration': 'binary', 'ldr': 'analog', 'gas': 'analog', 'soil': 'analog',
  'water_level': 'analog', 'rain': 'analog', 'dht11': 'dht', 'dht22': 'dht', 'hcsr04': 'ultrasonic',
  'led': 'dimmer', 'pwm': 'dimmer', 'rc522': 'rfid', 'ws2812': 'dimmer', 'rgb': 'dimmer', 'servo': 'relay',
};
String baseType(String t) => kAlias[t] ?? t;

const Map<String, String> _icons = {
  'relay': '💡', 'dimmer': '🔆', 'button': '🔘', 'switch': '🎚️', 'pir': '🚶', 'door': '🚪', 'reed': '🚪',
  'water': '💧', 'flame': '🔥', 'smoke': '💨', 'vibration': '📳', 'gas': '⚠️', 'ldr': '🌗', 'soil': '🌱',
  'water_level': '🛢️', 'rain': '🌧️', 'dht': '🌡️', 'ds18b20': '🌡️', 'bh1750': '☀️', 'ultrasonic': '📏',
  'buzzer': '🔔', 'rfid': '💳', 'binary': '⏺️', 'analog': '📈', 'sensor': '📊',
  'ws2812': '🌈', 'servo': '🪟', 'keypad': '🔢', 'ir_rx': '📡', 'ir_tx': '📺', 'bme280': '🌡️', 'pzem': '⚡', 'flow': '🚰',
};
String iconFor(String t) => _icons[t] ?? _icons[baseType(t)] ?? '⚙️';

String _num(dynamic v) {
  if (v is num) return v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
  return '$v';
}

String formatState(String type, Map<String, dynamic> s) {
  if (s.isEmpty) return '--';
  if (s['error'] == true) return 'خطأ في القراءة';
  final b = baseType(type);
  if (s['temperature'] != null) return '${_num(s['temperature'])}°${s['humidity'] != null ? ' · ${_num(s['humidity'])}%' : ''}';
  if (s['distance'] != null) return '${_num(s['distance'])} سم';
  if (s['power'] != null) return '${_num(s['power'])}W · ${_num(s['energy'])}kWh';
  if (s['flow'] != null) return '${_num(s['flow'])} L/min';
  if (type == 'ir_rx') return '${s['code'] ?? 'وجّه الريموت'}';
  if (type == 'ir_tx') return '${s['last'] ?? '--'}';
  if (type == 'keypad') return {'GRANTED': 'كود صح', 'DENIED': 'كود غلط'}[s['state']] ?? 'مستني كود';
  if (type == 'servo') return s['state'] == 'ON' ? 'مفتوح (${s['angle']}°)' : 'مقفول';
  if (type == 'ws2812' && s['state'] == 'ON' && s['effect'] == 'RAINBOW') return '🌈 ${s['brightness']}%';
  if (s['lux'] != null) return '${_num(s['lux'])} lux';
  if (type == 'sensor') return '${_num(s['value'])} ${s['unit'] ?? ''}'.trim();
  if (b == 'analog') {
    final z = s['zone'];
    return '${s['value'] != null ? '${_num(s['value'])}%' : '--'}${z == 'HIGH' ? ' · عالي' : z == 'LOW' ? ' · واطي' : ''}';
  }
  if (b == 'dimmer') return s['state'] == 'ON' ? '${s['brightness']}%' : 'مقفول';
  if (b == 'rfid') {
    final st = s['state'];
    final l = {'GRANTED': 'مسموح', 'DENIED': 'مرفوض', 'CARD': 'كارت'}[st] ?? '$st';
    return s['uid'] != null ? '$l · ${s['uid']}' : 'مستني كارت';
  }
  if (b == 'buzzer') return {'OFF': 'ساكت', 'ON': 'شغال', 'BEEP': 'بيصفّر', 'ALARM': 'إنذار'}[s['mode'] ?? s['state']] ?? '--';
  const st = {
    'door': ['مفتوح', 'مقفول'], 'reed': ['مفتوح', 'مقفول'], 'water': ['في مياه!', 'ناشف'], 'flame': ['في نار!', 'مفيش'],
    'smoke': ['في دخان!', 'مفيش'], 'vibration': ['في اهتزاز', 'هادي'], 'pir': ['في حركة', 'مفيش حركة'],
    'motion': ['في حركة', 'مفيش حركة'], 'relay': ['شغال', 'مقفول'], 'light': ['شغال', 'مقفول'],
    'button': ['مضغوط', 'سايب'], 'switch': ['ON', 'OFF'],
  };
  final m = st[type] ?? st[b];
  if (m != null) return s['state'] == 'ON' ? m[0] : m[1];
  return '${s['state'] ?? '--'}';
}

bool alarmState(String type, Map<String, dynamic> s) {
  if ((type == 'gas' || type == 'smoke') && s['zone'] == 'HIGH') return true;
  if (const ['smoke', 'flame', 'water', 'vibration'].contains(type) && s['state'] == 'ON') return true;
  return false;
}

bool isAlarmEvent(String type, String ev) {
  if (type == 'gas' || type == 'smoke') return ev == 'HIGH' || ev == 'ON';
  if (const ['flame', 'water', 'vibration'].contains(type)) return ev == 'ON';
  if (baseType(type) == 'rfid' || type == 'keypad') return ev == 'DENIED';
  return false;
}

String eventText(String type, String ev) {
  const m = {
    'gas': {'HIGH': 'تسريب غاز!', 'NORMAL': 'الغاز رجع طبيعي'},
    'smoke': {'ON': 'في دخان!', 'HIGH': 'في دخان!', 'OFF': 'الدخان راح'},
    'flame': {'ON': 'في نار!', 'OFF': 'النار انطفت'},
    'water': {'ON': 'تسريب مياه!', 'OFF': 'المياه نشفت'},
    'door': {'ON': 'الباب اتفتح', 'OFF': 'الباب اتقفل'},
    'pir': {'ON': 'في حركة', 'OFF': 'الحركة وقفت'},
    'relay': {'ON': 'اشتغل', 'OFF': 'اتقفل'},
    'dimmer': {'ON': 'اشتغل', 'OFF': 'اتقفل'},
    'rfid': {'GRANTED': 'دخول بكارت مسموح', 'DENIED': 'محاولة دخول بكارت مرفوض!', 'CARD': 'اتقرا كارت'},
    'button': {'PRESS': 'ضغطة', 'DOUBLE': 'ضغطتين', 'LONG': 'ضغطة طويلة'},
  };
  return m[type]?[ev] ?? m[baseType(type)]?[ev] ?? ev;
}
