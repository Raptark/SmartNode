// بيصوّر شاشات الأبلكيشن الحقيقية ببيانات تجريبية، عشان الشرح والفيديوهات
// flutter test test/screens_test.dart   ← الصور بتطلع في فولدر screenshots/
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartnode_app/app_state.dart';
import 'package:smartnode_app/gate/gate_main.dart';
import 'package:smartnode_app/hub/hub_state.dart';
import 'package:smartnode_app/main.dart';
import 'package:smartnode_app/screens/devices_screen.dart';
import 'package:smartnode_app/screens/device_screen.dart';
import 'package:smartnode_app/screens/events_screen.dart';
import 'package:smartnode_app/screens/flash_screen.dart';
import 'package:smartnode_app/screens/home_shell.dart';
import 'package:smartnode_app/screens/hub_screen.dart';
import 'package:smartnode_app/screens/panel_screen.dart';
import 'package:smartnode_app/panel.dart';
import 'package:smartnode_app/smart.dart';
import 'package:smartnode_app/screens/server_screen.dart';
import 'package:smartnode_app/screens/settings_screen.dart';

Future<void> _loadFont(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
  await l.load();
}

Device _dev(String id, String name, List<(String, String, String, Map<String, dynamic>)> comps, {String tag = ''}) {
  final d = Device(DeviceKind.smartnode, id, name)
    ..online = true
    ..chip = 'ESP8266'
    ..fw = '0.4.1'
    ..ip = '192.168.1.${30 + id.hashCode % 40}'
    ..tag = tag
    ..hasInfo = true;
  for (final c in comps) {
    d.comps.add(Comp(id: c.$1, type: c.$2, name: c.$3, ctrl: c.$2 == 'relay' || c.$2 == 'dimmer' || c.$2 == 'ws2812')..state = c.$4);
  }
  return d;
}

void _sampleData() {
  app.devices
    ..clear()
    ..['a1b2c3'] = _dev('a1b2c3', 'نور الصالة', [
      ('light1', 'relay', 'النجفة', {'state': 'ON'}),
      ('light2', 'relay', 'الأباليك', {'state': 'OFF'}),
      ('dim1', 'dimmer', 'ليد السقف', {'state': 'ON', 'brightness': 60}),
      ('pir1', 'pir', 'حركة', {'state': 'OFF'}),
    ])
    ..['d4e5f6'] = _dev('d4e5f6', 'المطبخ', [
      ('gas1', 'gas', 'حساس الغاز', {'value': 12, 'zone': 'NORMAL'}),
      ('fan1', 'relay', 'الشفاط', {'state': 'OFF'}),
      ('alarm1', 'buzzer', 'الإنذار', {'mode': 'OFF'}),
      ('t1', 'dht22', 'الجو', {'temperature': 24.5, 'humidity': 51}),
    ])
    ..['g7h8i9'] = _dev('g7h8i9', 'البوابة', [
      ('door1', 'relay', 'افتح الباب', {'state': 'OFF'}),
      ('card1', 'rfid', 'القارئ', {'state': 'GRANTED', 'uid': 'A1B2C3D4'}),
    ], tag: 'gate')
    ..['j1k2l3'] = _dev('j1k2l3', 'الخزان', [
      ('lvl1', 'ultrasonic', 'المية', {'distance': 38}),
      ('pump1', 'relay', 'الموتور', {'state': 'OFF'}),
    ]);
  app.conn = ConnState.on;
  app.settings.host = 'xxxx.s1.eu.hivemq.cloud';
  final now = DateTime.now();
  app.events
    ..clear()
    ..addAll([
      AppEvent(now.subtract(const Duration(minutes: 3)), 'البوابة', 'القارئ', 'rfid', 'GRANTED', false),
      AppEvent(now.subtract(const Duration(minutes: 20)), 'نور الصالة', 'حركة', 'pir', 'ON', false),
      AppEvent(now.subtract(const Duration(hours: 1)), 'البوابة', 'القارئ', 'rfid', 'DENIED', true),
      AppEvent(now.subtract(const Duration(hours: 2)), 'الخزان', 'الموتور', 'relay', 'ON', false),
      AppEvent(now.subtract(const Duration(hours: 3)), 'المطبخ', 'الشفاط', 'relay', 'OFF', false),
    ]);
  hub.projects
    ..clear()
    ..addAll([
      MyProject(id: 'doorkit', name: 'البوابة DoorKit', icon: '🚪', board: 'nodemcu', boardName: 'NodeMCU'),
      MyProject(id: 'gas', name: 'إنذار تسريب غاز', icon: '🔥', board: 'nodemcu', boardName: 'NodeMCU'),
      MyProject(id: 'tank', name: 'موتور الخزان', icon: '🛢️', board: 'd1mini', boardName: 'Wemos D1 mini'),
    ]);
  hub.modules.addAll(['gates', 'voice', 'share']);
}

void _rooms() {
  app.rooms
    ..clear()
    ..addAll(['الصالة', 'المطبخ', 'السطح']);
  app.deviceRoom
    ..clear()
    ..addAll({'a1b2c3': 'الصالة', 'd4e5f6': 'المطبخ', 'j1k2l3': 'السطح'});
  app.devicesRoom = '';
  const b = 'smarthome/a1b2c3';
  app.panel
    ..clear()
    ..addAll([
      PanelItem(id: '1', title: 'النجفة', pubTopic: '$b/light1/set', subTopic: '$b/light1/state', jsonKey: 'state', room: 'الصالة', color: 0xFFFFEB3B),
      PanelItem(id: '2', title: 'الأباليك', pubTopic: '$b/light2/set', subTopic: '$b/light2/state', jsonKey: 'state', room: 'الصالة', icon: 'lamp'),
      PanelItem(id: '3', title: 'التكييف', pubTopic: 'garage1/control/relay1', subTopic: 'garage1/status/relay1', room: 'الصالة', color: 0xFF00BCD4),
      PanelItem(id: '4', title: 'الكل', pubTopic: '$b/all/set', subTopic: '$b/all/state', room: 'الصالة', icon: 'all', color: 0xFFFF9800),
      PanelItem(id: '5', kind: 'value', title: 'حرارة الصالة', subTopic: 'smarthome/d4e5f6/t1/state', jsonKey: 'temperature', unit: '°C', room: 'الصالة'),
      PanelItem(id: '6', kind: 'scene', title: 'مشهد السهرة', room: 'الصالة', steps: [SceneStep(device: 'a1b2c3', comp: 'light1', cmd: 'OFF')]),
      PanelItem(id: '7', title: 'الشفاط', pubTopic: 'smarthome/d4e5f6/fan1/set', subTopic: 'smarthome/d4e5f6/fan1/state', jsonKey: 'state', room: 'المطبخ'),
    ]);
  app.topicValues
    ..['$b/light1/state'] = '{"state":"ON"}'
    ..['$b/light2/state'] = '{"state":"OFF"}'
    ..['garage1/status/relay1'] = 'ON'
    ..['$b/all/state'] = 'OFF'
    ..['smarthome/d4e5f6/t1/state'] = '{"temperature":24.5,"humidity":51}';
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 150));
  }
}

/// بيت شغال بقاله أسبوعين: سجل، مشاهد، صيانة
void _house() {
  _rooms();
  app.settings.host = 'xxxx.s1.eu.hivemq.cloud';
  app.conn = ConnState.on;
  app.rooms
    ..clear()
    ..addAll(['الصالة', 'المطبخ', 'أوضة النوم', 'أوضة الأولاد', 'الجراج']);
  app.devices['k1'] = _dev('k1', 'أوضة النوم', [('ac1', 'relay', 'تكييف النوم', {'state': 'ON'}), ('l1', 'relay', 'نور النوم', {'state': 'OFF'}), ('k1l', 'relay', 'نور الأولاد', {'state': 'ON'}), ('k1f', 'relay', 'مروحة الأولاد', {'state': 'OFF'}), ('h1', 'relay', 'السخان', {'state': 'ON'})]);
  app.deviceRoom.addAll({'k1': 'أوضة النوم', 'g7h8i9': 'الجراج', 'j1k2l3': 'المطبخ'});
  for (final d in app.devices.values) {
    d.away = {'on': false};
    if (d.tag == 'gate') d.guest = true;
  }
  smart.compRoom.addAll({'k1|k1l': 'أوضة الأولاد', 'k1|k1f': 'أوضة الأولاد', 'k1|h1': 'المطبخ'});
  final d0 = Smart.dayStart(), now = nowSec();
  smart.log.clear();
  for (var i = 15; i >= 0; i--) {
    final s = Smart.dayStart(i);
    void sw(String k, double a, double b) {
      for (final (h, on) in [(a, true), (b, false)]) {
        final t = s + (h * 3600).round();
        if (t < now) smart.log.add(Sw(t, k, on));
      }
    }

    sw('k1|h1', 0.1, i < 7 ? 0.9 : 0.6);
    sw('a1b2c3|light1', 0.2, 6);
    sw('d4e5f6|fan1', 1, 2);
    sw('k1|ac1', 0.3, i < 7 ? 5 : 4);
    sw('k1|k1l', 2, 5);
  }
  smart.log.sort((a, b) => a.t.compareTo(b.t));
  smart.scenes['back']!.cmds = {'a1b2c3|light1': 'ON'};
  smart.maint
    ..clear()
    ..addAll([Maint('1', 'نضّف فلتر التكييف', 'k1|ac1', 60, 0), Maint('2', 'كشف على الموتور', 'j1k2l3|pump1', 500, 0)]);
  smart.guests
    ..clear()
    ..add(GuestCode('482915', 'السباك', 'g7h8i9', now + 5400, true));
  smart.widgetKeys
    ..clear()
    ..addAll([['a1b2c3|light1', 'TOGGLE'], ['scene:back', 'TOGGLE'], ['g7h8i9|door1', 'ON']]);
  smart.kidRooms.add('أوضة الأولاد');
  smart.elderKeys
    ..clear()
    ..addAll(['a1b2c3|light1', 'k1|ac1', 'g7h8i9|door1', 'scene:night']);
  smart.elderPhone = '0100';
  expect(d0, lessThanOrEqualTo(now));
}

void _serverUp() {
  hub.serverHost = '192.168.1.10';
  for (final id in ['ha', 'homepage', 'z2m', 'nodered', 'frigate', 'adguard', 'immich', 'nextcloud', 'jellyfin', 'paperless', 'kuma', 'ntfy']) {
    hub.svcUp[id] = true;
  }
  for (final id in ['espresense', 'vaultwarden', 'mealie', 'grocy', 'actual', 'n8n']) {
    hub.svcUp[id] = false;
  }
}

const _titles = ['بيتي', 'أجهزتي', 'لوحتي', 'مصمم المشاريع', 'سيرفري', 'المزيد', 'اسأل بيتك'];

/// نفس شكل الشاشة الرئيسية في الأبلكيشن (العنوان فوق والتبويبات تحت)
Widget _shell(int tab, Widget body) => Scaffold(
      appBar: AppBar(title: Text(_titles[tab]), actions: const [
        Icon(Icons.notifications_outlined),
        SizedBox(width: 14),
        Icon(Icons.settings_outlined),
        SizedBox(width: 14),
        Padding(padding: EdgeInsetsDirectional.only(end: 14), child: ConnBadge()),
      ]),
      body: body,
      bottomNavigationBar: GlossDock(index: tab, onTap: (_) {}),
    );

Widget _page(String title, Widget body) => Scaffold(appBar: AppBar(title: Text(title)), body: body);

final _key = GlobalKey();

Future<void> _shoot(WidgetTester tester, String name, Widget screen, {Future<void> Function(WidgetTester)? before}) async {
  debugDisableShadows = false; // الضل الحقيقي في الصور
  await tester.pumpWidget(RepaintBoundary(key: _key, child: SmartNodeApp(home: screen)));
  await tester.runAsync(() async {
    await GoogleFonts.pendingFonts();
    await Future<void>.delayed(const Duration(milliseconds: 200));
  });
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
  if (before != null) await before(tester);
  await tester.runAsync(() async {
    final b = _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory('screenshots').createSync(recursive: true);
    File('screenshots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
  debugDisableShadows = true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    final root = Platform.environment['FLUTTER_ROOT'] ?? '';
    await _loadFont('MaterialIcons', '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    await _loadFont('NotoColorEmoji', '/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf');
    await hub.load();
    _sampleData();
  });

  setUp(() {
    // شاشة موبايل عادية: 390×844
    final v = TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    v.physicalSize = const Size(1170, 2532);
    v.devicePixelRatio = 3;
  });

  final shots = <String, (Widget Function(), Future<void> Function(WidgetTester)?)>{
    '01_home_first_time': (() {
      return _shell(0, const HubScreen());
    }, null),
    '02_home': (() {
      _serverUp();
      return _shell(0, const HubScreen());
    }, null),
    '03_devices': (() => _shell(1, const DevicesScreen()), null),
    '04_device': (() => const DeviceScreen(deviceId: 'a1b2c3'), null),
    '05_server_apps': (() {
      _serverUp();
      return _shell(4, const ServerScreen());
    }, null),
    '06_server_none': (() {
      hub.serverHost = '';
      hub.svcUp.clear();
      hub.scanMsg = '';
      return _shell(4, const ServerScreen());
    }, (t) async {
      await t.tap(find.textContaining('أنهي جهاز؟'));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 150));
      }
    }),
    '07_flash': (() => const FlashScreen(request: {'bin': 'auto', 'title': 'إنذار تسريب غاز', 'cfg': {'components': []}}), null),
    '08_events': (() => _page('الأحداث', const EventsScreen()), null),
    '09_settings': (() => _page('الإعدادات', const SettingsScreen()), null),
    '10_home_projects': (() {
      _serverUp();
      return _shell(0, const HubScreen());
    }, (t) async {
      await t.drag(find.byType(Scrollable).first, const Offset(0, -620));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 150));
      }
    }),
    '11_gates': (() => const GatesScreen(), null),
    '12_devices_rooms': (() {
      _rooms();
      return _shell(1, const DevicesScreen());
    }, null),
    '13_panel_rooms': (() {
      _rooms();
      app.panelRoom = 'الصالة';
      return _shell(2, const PanelScreen());
    }, null),
    '14_panel_editor': (() {
      _rooms();
      app.panelRoom = 'الصالة';
      return _shell(2, const PanelScreen());
    }, (t) async {
      await t.tap(find.text('إضافة'));
      await _settle(t);
    }),
    '15_settings_guide': (() {
      app.settings.host = '';
      return _page('الإعدادات', const SettingsScreen());
    }, null),
    '16_device_topics': (() {
      app.settings.host = 'broker.hivemq.com';
      app.settings.port = 1883;
      app.settings.tls = false;
      _rooms();
      return const DeviceScreen(deviceId: 'a1b2c3');
    }, (t) async {
      await t.dragUntilVisible(find.text('الأوامر (Topics)'), find.byType(Scrollable).first, const Offset(0, -300));
      await t.tap(find.text('الأوامر (Topics)'));
      await _settle(t);
      await t.drag(find.byType(Scrollable).first, const Offset(0, -500));
      await _settle(t);
    }),
    '20_home9': (() {
      _house();
      _serverUp();
      return _shell(0, const HubScreen());
    }, null),
    '21_home9_more': (() => _shell(0, const HubScreen()), (t) async {
      await t.drag(find.byType(Scrollable).first, const Offset(0, -560));
      await _settle(t);
    }),
    '22_room': (() => _shell(0, const HubScreen()), (t) async {
      openRoom(t.element(find.byType(HomeTop)), 'الصالة');
      await _settle(t);
    }),
    '23_ask': (() => _shell(6, const AskScreen()), (t) async {
      for (final q in ['إيه اللي شغال؟', 'طفي النجفة', 'الكهربا كام؟', 'كل يوم الساعة 6 المغرب نوّر الأباليك']) {
        await t.enterText(find.byType(TextField), q);
        await t.testTextInput.receiveAction(TextInputAction.send);
        await _settle(t);
      }
    }),
    '24_more': (() => _shell(5, const MoreScreen()), null),
    '25_sos': (() => const SosScreen(), null),
    '26_sos_gas': (() => const SosScreen(kind: 'gas', room: 'المطبخ'), null),
    '27_power': (() => _page('الكهربا', const PowerScreen()), null),
    '28_maint': (() => _page('الصيانة', const MaintScreen()), null),
    '29_report': (() => _page('تقرير الأسبوع', const ReportScreen()), null),
    '30_away': (() => _page('وضع السفر', const AwayScreen()), null),
    '31_guest': (() => _page('كود الضيف', const GuestScreen()), null),
    '32_widget': (() => _page('مفاتيح على شاشة الموبايل', const WidgetScreen()), null),
    '33_modes': (() => _page('مين هيستخدم الموبايل ده؟', const ModesScreen()), null),
    '34_kids': (() => const KidsHome(), null),
    '35_elder': (() => const ElderHome(), null),
    '36_setup': (() => _page('رتّب بيتك', const HouseSetupScreen()), null),
    '37_scene': (() => _shell(0, const HubScreen()), (t) async {
      editScene(t.element(find.byType(HomeTop)), 'night');
      await _settle(t);
    }),
  };

  for (final e in shots.entries) {
    testWidgets(e.key, (tester) async {
      if (e.key == '01_home_first_time') {
        // أول مرة: مفيش أجهزة ولا مشاريع
        final saved = Map.of(app.devices), sp = List.of(hub.projects);
        app.devices.clear();
        hub.projects.clear();
        await _shoot(tester, e.key, e.value.$1(), before: e.value.$2);
        app.devices.addAll(saved);
        hub.projects.addAll(sp);
      } else {
        await _shoot(tester, e.key, e.value.$1(), before: e.value.$2);
      }
    });
  }
}
