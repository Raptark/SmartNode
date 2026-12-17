import 'package:flutter/material.dart';

/// أبلكيشن شغال على سيرفر البيت (من فولدر server في المشروع)
class ServerApp {
  final String id, name, desc, emoji, group;
  final int port;
  final String path;
  final bool https;
  /// الأبلكيشن الرسمي على الموبايل (Android package) لو موجود
  final String? androidPkg;
  final String? tip;
  const ServerApp(this.id, this.name, this.desc, this.emoji, this.port,
      {this.group = 'home', this.path = '', this.https = false, this.androidPkg, this.tip});
}

const kServerGroups = {
  'home': 'البيت الذكي',
  'security': 'الكاميرات والأمان',
  'life': 'الحياة اليومية',
  'admin': 'السيرفر',
};

const kServerApps = <ServerApp>[
  ServerApp('ha', 'Home Assistant', 'عقل البيت كله', '🏠', 8123, androidPkg: 'io.homeassistant.companion.android',
      tip: 'أول مرة: اعمل حساب، وبعدين أضف MQTT (السيرفر 127.0.0.1) والأجهزة هتظهر لوحدها.'),
  ServerApp('homepage', 'صفحة البداية', 'كل الأبلكيشنات في صفحة', '🧭', 80),
  ServerApp('z2m', 'Zigbee2MQTT', 'حساسات Zigbee', '🐝', 8080, tip: 'Permit join، وبعدين اضغط زرار الربط في الحساس.'),
  ServerApp('nodered', 'Node-RED', 'أوامر تلقائية بالسحب', '🔀', 1880),
  ServerApp('espresense', 'ESPresense', 'مين في أنهي أوضة', '📍', 8267),
  ServerApp('frigate', 'Frigate', 'الكاميرات بالذكاء الاصطناعي', '🎥', 8971, group: 'security', https: true,
      tip: 'الباسورد الأول في سجل الحاوية: sudo docker logs frigate | grep -i password'),
  ServerApp('adguard', 'AdGuard Home', 'حجب الإعلانات لكل البيت', '🛡️', 8083, group: 'security',
      tip: 'أول مرة من البورت 3000، وبعدين خلي الراوتر يستخدم IP السيرفر كـ DNS.'),
  ServerApp('vaultwarden', 'Vaultwarden', 'باسوردات العيلة', '🔐', 8222, group: 'security', androidPkg: 'com.x8bit.bitwarden',
      tip: 'من الموبايل: أبلكيشن Bitwarden ← Self-hosted. محتاج HTTPS عن طريق Tailscale.'),
  ServerApp('immich', 'Immich', 'صور العيلة', '🖼️', 2283, group: 'life', androidPkg: 'app.alextran.immich',
      tip: 'نزّل أبلكيشن Immich وفعّل النسخ الاحتياطي التلقائي للصور.'),
  ServerApp('nextcloud', 'Nextcloud', 'الملفات والكاليندر', '☁️', 8081, group: 'life', androidPkg: 'com.nextcloud.client'),
  ServerApp('jellyfin', 'Jellyfin', 'الأفلام والمسلسلات', '🎬', 8096, group: 'life', androidPkg: 'org.jellyfin.mobile'),
  ServerApp('paperless', 'Paperless', 'أرشيف الأوراق', '🗂️', 8000, group: 'life'),
  ServerApp('mealie', 'Mealie', 'الوصفات ولستة المشتريات', '🍲', 9925, group: 'life'),
  ServerApp('grocy', 'Grocy', 'مخزون المطبخ', '🥫', 9283, group: 'life'),
  ServerApp('actual', 'Actual Budget', 'مصروف البيت', '💰', 5006, group: 'life', tip: 'محتاج HTTPS من الموبايل: افتحه عن طريق Tailscale.'),
  ServerApp('n8n', 'n8n', 'أتمتة بين الأبلكيشنات', '⚙️', 5678, group: 'admin'),
  ServerApp('kuma', 'Uptime Kuma', 'كل حاجة شغالة؟', '📈', 3001, group: 'admin'),
  ServerApp('ntfy', 'ntfy', 'سيرفر الإشعارات', '🔔', 8090, group: 'admin', androidPkg: 'io.heckel.ntfy'),
];

ServerApp? serverApp(String id) {
  for (final a in kServerApps) {
    if (a.id == id) return a;
  }
  return null;
}

/// قدرة في الأبلكيشن: بتظهر في الرئيسية لما تحتاجها
class AppModule {
  final String id, name, desc;
  final IconData icon;
  final Color color;
  const AppModule(this.id, this.name, this.desc, this.icon, this.color);
}

const kModules = <AppModule>[
  AppModule('devices', 'أجهزتي', 'كل أجهزة SmartNode والبيت', Icons.devices_other, Color(0xFF16C062)),
  AppModule('panel', 'لوحتي', 'زراير وقرايات على مزاجك', Icons.dashboard_customize, Color(0xFF0B5FD9)),
  AppModule('designer', 'مشروع جديد', 'صمم واحرق مشروع أردوينو', Icons.design_services, Color(0xFFF2683C)),
  AppModule('flash', 'احرق من الموبايل', 'بكابل OTG من غير كمبيوتر', Icons.usb, Color(0xFFFFC83D)),
  AppModule('gates', 'البوابات', 'افتح، كروت، أكواد، مستخدمين', Icons.door_front_door, Color(0xFF8E7CFF)),
  AppModule('notify', 'الإنذارات', 'الأحداث والإشعارات', Icons.notifications_active, Color(0xFFFF5A5F)),
  AppModule('voice', 'الأوامر بالصوت', '"ولّع نور الصالة"', Icons.mic, Color(0xFF00B8D9)),
  AppModule('wled', 'شرايط الليد', 'WLED: ألوان وتأثيرات', Icons.light_mode, Color(0xFFFF7AC6)),
  AppModule('zigbee', 'حساسات Zigbee', 'Zigbee2MQTT', Icons.hub, Color(0xFFFFB020)),
  AppModule('tuya', 'أجهزة Tuya و Sonoff', 'OpenBeken و Tasmota', Icons.power, Color(0xFF7BD389)),
  AppModule('server', 'سيرفر البيت', 'كل الأبلكيشنات اللي على السيرفر', Icons.dns, Color(0xFF5AA9FF)),
  AppModule('ha', 'Home Assistant', 'لوحات البيت جوه الأبلكيشن', Icons.home_work, Color(0xFF41BDF5)),
  AppModule('cameras', 'الكاميرات', 'Frigate', Icons.videocam, Color(0xFFB0BEC5)),
  AppModule('share', 'شارك البيت', 'كود للعيلة يدخلوا بيه', Icons.qr_code_2, Color(0xFF9CCC65)),
  AppModule('help', 'الشرح والفيديوهات', 'فيديوهات ودليل PDF لكل حاجة', Icons.ondemand_video, Color(0xFFFF8A65)),
];

AppModule? moduleOf(String id) {
  for (final m in kModules) {
    if (m.id == id) return m;
  }
  return null;
}

/// المشروع ده محتاج أنهي قدرات في الأبلكيشن
Set<String> modulesForProject(String id) => switch (id) {
      'doorkit' || 'gate' => {'gates', 'notify', 'devices'},
      'garage' || 'safe' || 'attendance' => {'notify', 'devices', 'panel'},
      'gas' || 'leak' || 'fire' || 'motion' || 'window' || 'laser' || 'panic' || 'fridge' || 'doorbell' => {'notify', 'devices'},
      'wled' || 'rgb' => {'wled', 'devices'},
      'espresense' || 'meter' => {'server', 'ha'},
      'lights' || 'stairs' || 'bathroom' || 'shutter' => {'devices', 'panel', 'voice'},
      _ => {'devices', 'panel'},
    };
