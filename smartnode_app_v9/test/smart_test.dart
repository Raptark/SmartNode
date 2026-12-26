// حساب السجل والكهربا، وفهم الكلام، والتأكد إن مفيش حاجة قديمة ضاعت من القوايم
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartnode_app/app_state.dart';
import 'package:smartnode_app/hub/hub_state.dart';
import 'package:smartnode_app/main.dart';
import 'package:smartnode_app/screens/home_shell.dart';
import 'package:smartnode_app/smart.dart';

Device _d(String id, String name, List<(String, String, String, String)> cs, {String tag = ''}) {
  final d = Device(DeviceKind.smartnode, id, name)
    ..online = true
    ..topic = id
    ..tag = tag
    ..fw = '0.5.0'
    ..hasInfo = true;
  for (final c in cs) {
    d.comps.add(Comp(id: c.$1, type: c.$2, name: c.$3, ctrl: true)..state = {'state': c.$4});
  }
  return d;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await hub.load();
    app.devices
      ..clear()
      ..['s1'] = _d('s1', 'الصالة', [('l1', 'relay', 'النجفة', 'ON'), ('l2', 'relay', 'الأباليك', 'OFF'), ('ac', 'relay', 'تكييف الصالة', 'ON')])
      ..['k1'] = _d('k1', 'المطبخ', [('l1', 'relay', 'نور المطبخ', 'ON'), ('p', 'relay', 'الموتور', 'OFF'), ('h', 'relay', 'السخان', 'ON')])
      ..['g1'] = _d('g1', 'البوابة', [('door', 'relay', 'الباب', 'OFF')], tag: 'gate');
    app.rooms.addAll(['الصالة', 'المطبخ']);
    app.deviceRoom.addAll({'s1': 'الصالة', 'k1': 'المطبخ'});
    app.conn = ConnState.on;
  });

  test('السجل: الثواني والكهربا والحالة في وقت فات', () {
    final now = nowSec(), a = now - 7200;
    smart.log
      ..clear()
      ..addAll([Sw(a, 's1|l2', true), Sw(a + 3600, 's1|l2', false)]);
    expect(smart.secondsOn('s1|l2', a - 100, now), 3600);
    expect(smart.secondsOn('s1|l2', a + 1800, now), 1800);
    smart.watts['s1|l2'] = 1000;
    expect(smart.kwh('s1|l2', a, now), closeTo(1, .001));
    expect(smart.stateAt(a + 60)['s1|l2'], true);
    expect(smart.stateAt(a + 4000)['s1|l2'], false);
    smart.log.clear();
  });

  /// بيرجّع اللي اتبعت فعلًا للسيرفر
  List<String> say(String q) => app.messagesFor(() => smart.ask(q)).map((e) => '$e').toList();

  test('اسأل بيتك: الأوامر بتوصل للجهاز الصح بس', () {
    final all = <String, List<String>>{for (final q in ['طفي النجفة', 'نوّر الأباليك', 'اطفي كل النور', 'طفي نور المطبخ', 'شغل التكييف', 'اقفل السخان', 'نور المطبخ', 'شغل كل حاجة']) q: say(q)};
    all.forEach((q, m) => debugPrint('ASK $q -> $m | ${smart.ask(q).text}'));
    expect(all['طفي النجفة']!.length, 1);
    expect(all['طفي النجفة']!.first, allOf(contains('s1/l1'), contains('OFF')));
    expect(all['نوّر الأباليك']!.first, allOf(contains('s1/l2'), contains('ON')));
    expect(all['اطفي كل النور']!.any((e) => e.contains('k1/h/') || e.contains('ac/') || e.contains('g1')), false);
    expect(all['طفي نور المطبخ']!.every((e) => e.contains('k1/l1')), true);
    expect(all['شغل التكييف']!.first, contains('s1/ac'));
    expect(all['نور المطبخ']!.single, allOf(contains('k1/l1'), contains('ON')));
    expect(all['شغل كل حاجة']!.any((e) => e.contains('g1')), false);
    expect(all['اقفل السخان']!.first, contains('k1/h'));
  });

  test('اسأل بيتك: السؤال عمره ما بيشغّل حاجة', () {
    for (final q in ['إيه اللي شغال؟', 'الكهربا كام؟', 'مين فتح الباب؟', 'النجفة شغالة؟', 'هو نور الصالة شغال؟', 'نور المطبخ مطفي؟', 'هل البوابة مفتوحة؟', 'الحرارة كام', 'بحبك', 'كل يوم الساعة 6 المغرب نوّر الأباليك', '']) {
      final m = say(q);
      debugPrint('ASK $q -> ${smart.ask(q).text}');
      expect(m, isEmpty, reason: q);
    }
  });

  test('ريحة غاز: كل المفاتيح بتتقفل', () {
    final toasts = <String>[];
    app.onToast = toasts.add;
    app.frozen = true;
    smart.turn(app.devices['s1']!, app.devices['s1']!.comps.first, false);
    expect(toasts.join(), contains('الغاز'));
    app.frozen = false;
    app.onToast = null;
  });

  testWidgets('كل القديم موجود: التبويبات والأحداث والإعدادات والموديولات', (t) async {
    // المصمم محتاج WebView حقيقي، ومش موجود في الاختبار: نتجاهل خطأه هو بس
    final old = FlutterError.onError, errs = <String>[];
    FlutterError.onError = (d) {
      final m = d.exceptionAsString();
      if (!m.contains('WebViewPlatform') && !m.contains('debugSize')) errs.add(m);
    };
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    await t.pumpWidget(SmartNodeApp(home: HomeShell(key: HomeShell.shellKey)));
    await t.runAsync(() async {
      await GoogleFonts.pendingFonts();
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    final stack = t.widget<IndexedStack>(find.byType(IndexedStack).first);
    expect(stack.children.length, 7);
    await t.tap(find.text('المزيد').last);
    await t.pump(const Duration(milliseconds: 300));
    final list = find.descendant(of: find.byType(MoreScreen), matching: find.byType(Scrollable)).first;
    for (final x in ['الكهربا بالجنيه', 'كود ضيف', 'وضع السفر', 'لوحتي', 'سيرفري', 'البوابات', 'احرق من الموبايل', 'الأحداث', 'الشرح والفيديوهات', 'الإعدادات والمشاركة']) {
      await t.scrollUntilVisible(find.descendant(of: find.byType(MoreScreen), matching: find.text(x)), 120, scrollable: list);
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
    FlutterError.onError = old;
    expect(errs, isEmpty);
  });
}
