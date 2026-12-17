import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'gate_main.dart';
import 'native.dart';
import 'ui.dart';

/// تشغيل طلب مع رسالة الخطأ لو حصل.
Future<T?> run<T>(BuildContext context, Future<T> Function() f, {String? done}) async {
  try {
    final r = await f();
    if (done != null && context.mounted) toast(context, done);
    return r;
  } catch (e) {
    if (context.mounted) showErr(context, e);
    return null;
  }
}

// =====================================================================
// الرئيسية: فتح الباب + الحالة
// =====================================================================
class OpenTab extends StatefulWidget {
  const OpenTab({super.key});
  @override
  State<OpenTab> createState() => _OpenTabState();
}

class _OpenTabState extends State<OpenTab> {
  Map<String, dynamic>? st;
  String? error;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(seconds: 6), (_) => load());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final j = await Api.I.get('/api/status');
      if (!mounted) return;
      setState(() {
        st = Map<String, dynamic>.from(j as Map);
        error = null;
      });
    } catch (e) {
      if (!mounted) return;
      if (e is ApiError && e.code == 401) {
        showErr(context, e);
        return;
      }
      setState(() => error = e.toString());
    }
  }

  Future<void> open(int relay) async {
    final r = await run(context, () => Api.I.post('/api/open', {'relay': relay}));
    if (r != null && mounted) {
      HapticFeedback.mediumImpact();
      toast(context, relay == 1 ? '✅ الباب اتفتح' : '✅ تم');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = st;
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(padding: const EdgeInsets.only(top: 12, bottom: 24), children: [
        Section(title: '', children: [
          BigButton(label: '🔓 افتح الباب', height: 96, onPressed: () => open(1)),
          if (s != null && s['r2'] == true) ...[
            const SizedBox(height: 10),
            BigButton(label: '🔒 ${s['r2label'] ?? 'الريلاي التاني'}', color: const Color(0xFF334155), height: 64, onPressed: () => open(2)),
          ],
        ]),
        Section(title: 'الحالة', children: [
          if (error != null) Text('⚠️ $error', style: const TextStyle(color: Color(0xFFFCA5A5))),
          if (s == null && error == null) const Text('بيحمّل...', style: muteStyle),
          if (s != null) ...[
            _line(s['wifi'] == true, 'واي فاي البيت: ${s['wifi'] == true ? '${s['ssid']} — ${s['ip']} (${s['rssi']} dBm)' : 'مش متصل'}'),
            _line(true, 'نقطة البوردة: ${s['apSsid']} — ${s['apIp']}'),
            Text('الكروت: ${s['cards']} • الأكواد: ${s['codes'] ?? 0} • الموبايلات: ${s['phones'] ?? 0}', style: muteStyle),
            Text('الوقت: ${s['time']}', style: muteStyle),
            Text('شغال من: ${(s['uptime'] ?? 0) ~/ 3600} ساعة ${((s['uptime'] ?? 0) ~/ 60) % 60} دقيقة', style: muteStyle),
          ],
        ]),
        if (Api.I.admin) const LogSection(),
      ]),
    );
  }

  Widget _line(bool okDot, String t) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(children: [
          Icon(Icons.circle, size: 10, color: okDot ? green : Colors.redAccent),
          const SizedBox(width: 8),
          Expanded(child: Text(t, style: muteStyle)),
        ]),
      );
}

class LogSection extends StatefulWidget {
  const LogSection({super.key});
  @override
  State<LogSection> createState() => _LogSectionState();
}

class _LogSectionState extends State<LogSection> {
  List<dynamic> items = [];

  Future<void> load() async {
    final j = await run(context, () => Api.I.get('/api/log'));
    if (j is List && mounted) setState(() => items = j);
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  Widget build(BuildContext context) {
    return Section(title: 'السجل', children: [
      Align(alignment: AlignmentDirectional.centerStart, child: TextButton.icon(onPressed: load, icon: const Icon(Icons.refresh), label: const Text('تحديث'))),
      if (items.isEmpty) const Text('فاضي', style: muteStyle),
      for (final x in items.take(40))
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${x['t']}', textDirection: TextDirection.ltr, style: const TextStyle(color: muted, fontSize: 11)),
            Text('${x['m']}'),
          ]),
        ),
    ]);
  }
}

// =====================================================================
// الكروت + الموبايلات + الأكواد (أدمن)
// =====================================================================
class CardsTab extends StatefulWidget {
  const CardsTab({super.key});
  @override
  State<CardsTab> createState() => _CardsTabState();
}

class _CardsTabState extends State<CardsTab> {
  List<dynamic> cards = [], phones = [], codes = [];
  bool phoneLearn = false;
  String lastUid = '';
  bool cardLearn = false;
  final cardName = TextEditingController();
  final cardUid = TextEditingController();
  final phoneName = TextEditingController();
  final phoneKey = TextEditingController();
  final codeNum = TextEditingController();
  final codeName = TextEditingController();
  Timer? poll;

  @override
  void initState() {
    super.initState();
    loadAll();
  }

  @override
  void dispose() {
    poll?.cancel();
    super.dispose();
  }

  Future<void> loadAll() async {
    try {
      final c = await Api.I.get('/api/cards');
      final p = await Api.I.get('/api/phones');
      final k = await Api.I.get('/api/codes');
      final s = await Api.I.get('/api/status');
      if (!mounted) return;
      setState(() {
        cards = c as List;
        phones = (p['list'] ?? []) as List;
        phoneLearn = p['learn'] == true;
        codes = k as List;
        cardLearn = s['learn'] == true;
        lastUid = (s['lastUid'] ?? '').toString();
      });
    } catch (e) {
      if (mounted) showErr(context, e);
    }
  }

  void startPolling() {
    poll?.cancel();
    int n = 0;
    poll = Timer.periodic(const Duration(seconds: 2), (t) async {
      await loadAll();
      n++;
      if (n > 32 || (!cardLearn && !phoneLearn)) t.cancel();
    });
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: loadAll,
      child: ListView(padding: const EdgeInsets.only(top: 12, bottom: 24), children: [
        // ----- الكروت -----
        Section(title: '💳 إضافة كارت', children: [
          TextField(controller: cardName, decoration: const InputDecoration(labelText: 'اسم صاحب الكارت')),
          const SizedBox(height: 10),
          BigButton(
            label: cardLearn ? '⏳ قرّب الكارت دلوقتي...' : '📡 قرّب الكارت من القارئ (30 ثانية)',
            onPressed: () async {
              final r = await run(context, () => Api.I.post('/api/cards/learn', {'name': cardName.text}), done: 'قرّب الكارت دلوقتي');
              if (r != null) {
                cardName.clear();
                setState(() => cardLearn = true);
                startPolling();
              }
            },
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: TextField(controller: cardUid, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'أو رقم الكارت (UID)'))),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () async {
                final r = await run(context, () => Api.I.post('/api/cards/add', {'uid': cardUid.text, 'name': cardName.text}), done: 'اتضاف');
                if (r != null) {
                  cardUid.clear();
                  cardName.clear();
                  loadAll();
                }
              },
              child: const Text('إضافة'),
            ),
          ]),
          if (lastUid.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('آخر كارت اتقرا: $lastUid', style: muteStyle)),
        ]),
        Section(title: 'الكروت المسجلة (${cards.length})', children: [
          if (cards.isEmpty) const Text('مفيش كروت لسه', style: muteStyle),
          for (final c in cards)
            ItemRow(title: '${c['name']}${c['en'] == true ? '' : ' (موقوف)'}', sub: '${c['uid']}', actions: [
              smallBtn(c['en'] == true ? 'إيقاف' : 'تشغيل', () => upd('/api/cards/update', {'uid': c['uid'], 'en': c['en'] != true})),
              smallBtn('مسح', () async {
                if (await confirm(context, 'مسح الكارت ${c['name']}؟')) upd('/api/cards/update', {'uid': c['uid'], 'del': true});
              }, red: true),
            ]),
        ]),
        // ----- الموبايلات -----
        Section(title: '📱 موبايلات NFC (${phones.length})', children: [
          const Text('موبايلات عليها الأبلكيشن ده: بتفتح لما تتقرّب من القارئ.', style: muteStyle),
          const SizedBox(height: 10),
          BigButton(
            label: '📱 سجّل الموبايل ده',
            color: const Color(0xFF334155),
            onPressed: () async {
              final key = await Native.key();
              if (!context.mounted) return;
              final r = await run(context, () => Api.I.post('/api/phones/self', {'key': key}), done: '✅ الموبايل ده اتسجل');
              if (r != null) loadAll();
            },
          ),
          const SizedBox(height: 12),
          TextField(controller: phoneName, decoration: const InputDecoration(labelText: 'اسم صاحب الموبايل التاني')),
          const SizedBox(height: 8),
          BigButton(
            label: phoneLearn ? '⏳ قرّب الموبايل من القارئ...' : '📡 سجّل موبايل تاني بتقريبه (60 ثانية)',
            color: const Color(0xFF334155),
            onPressed: () async {
              final r = await run(context, () => Api.I.post('/api/phones/learn', {'name': phoneName.text}),
                  done: 'في الموبايل التاني: شغّل وضع التسجيل وقرّبه');
              if (r != null) {
                phoneName.clear();
                setState(() => phoneLearn = true);
                startPolling();
              }
            },
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: phoneKey, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'أو الكود السري يدوي'))),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () async {
                final r = await run(context, () => Api.I.post('/api/phones/add', {'key': phoneKey.text.trim(), 'name': phoneName.text}), done: 'اتضاف');
                if (r != null) {
                  phoneKey.clear();
                  phoneName.clear();
                  loadAll();
                }
              },
              child: const Text('إضافة'),
            ),
          ]),
          const SizedBox(height: 8),
          for (final f in phones)
            ItemRow(title: '${f['name']}${f['en'] == true ? '' : ' (موقوف)'}', sub: 'ID ${f['id']}', actions: [
              smallBtn(f['en'] == true ? 'إيقاف' : 'تشغيل', () => upd('/api/phones/update', {'id': f['id'], 'en': f['en'] != true})),
              smallBtn('مسح', () async {
                if (await confirm(context, 'مسح ${f['name']}؟')) upd('/api/phones/update', {'id': f['id'], 'del': true});
              }, red: true),
            ]),
        ]),
        // ----- الأكواد -----
        Section(title: '🔢 أكواد الأرقام (${codes.length})', children: [
          const Text('الكود بيفتح من صفحة الدخول أو لو اتبعت لبوت تليجرام.', style: muteStyle),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: TextField(controller: codeNum, keyboardType: TextInputType.number, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'الكود (4-8 أرقام)'))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: codeName, decoration: const InputDecoration(labelText: 'الاسم'))),
          ]),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () async {
              final r = await run(context, () => Api.I.post('/api/codes/add', {'code': codeNum.text.trim(), 'name': codeName.text}), done: 'اتضاف');
              if (r != null) {
                codeNum.clear();
                codeName.clear();
                loadAll();
              }
            },
            child: const Text('إضافة كود'),
          ),
          for (final k in codes)
            ItemRow(title: '${k['name']}${k['en'] == true ? '' : ' (موقوف)'}', sub: '${k['code']}', actions: [
              smallBtn(k['en'] == true ? 'إيقاف' : 'تشغيل', () => upd('/api/codes/update', {'code': k['code'], 'en': k['en'] != true})),
              smallBtn('مسح', () async {
                if (await confirm(context, 'مسح الكود ${k['name']}؟')) upd('/api/codes/update', {'code': k['code'], 'del': true});
              }, red: true),
            ]),
        ]),
      ]),
    );
  }

  Future<void> upd(String path, Map<String, dynamic> body) async {
    final r = await run(context, () => Api.I.post(path, body));
    if (r != null) loadAll();
  }
}

// =====================================================================
// المستخدمين (أدمن) + بياناتي
// =====================================================================
class MeSection extends StatefulWidget {
  const MeSection({super.key});
  @override
  State<MeSection> createState() => _MeSectionState();
}

class _MeSectionState extends State<MeSection> {
  final old = TextEditingController(), nu = TextEditingController(), np = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return Section(title: '👤 بياناتي', children: [
      TextField(controller: old, obscureText: true, decoration: const InputDecoration(labelText: 'الباسورد الحالي')),
      const SizedBox(height: 8),
      TextField(controller: nu, decoration: const InputDecoration(labelText: 'اسم مستخدم جديد (اختياري)')),
      const SizedBox(height: 8),
      TextField(controller: np, obscureText: true, decoration: const InputDecoration(labelText: 'باسورد جديد (اختياري)')),
      const SizedBox(height: 10),
      FilledButton(
        onPressed: () async {
          final r = await run(context, () => Api.I.post('/api/me', {'old': old.text, 'newUser': nu.text.trim(), 'newPass': np.text}), done: 'اتحفظ');
          if (r != null) {
            if (nu.text.trim().isNotEmpty) {
              Api.I.user = nu.text.trim();
              await Api.I.save();
            }
            old.clear();
            nu.clear();
            np.clear();
          }
        },
        child: const Text('حفظ'),
      ),
    ]);
  }
}

class UsersTab extends StatefulWidget {
  const UsersTab({super.key});
  @override
  State<UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<UsersTab> {
  List<dynamic> users = [];
  final u = TextEditingController(), p = TextEditingController();
  bool newAdmin = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final j = await run(context, () => Api.I.get('/api/users'));
    if (j is List && mounted) setState(() => users = j);
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(padding: const EdgeInsets.only(top: 12, bottom: 24), children: [
        const MeSection(),
        const ShortcutKeySection(),
        Section(title: '➕ إضافة مستخدم', children: [
          TextField(controller: u, decoration: const InputDecoration(labelText: 'اسم المستخدم')),
          const SizedBox(height: 8),
          TextField(controller: p, obscureText: true, decoration: const InputDecoration(labelText: 'الباسورد (6 على الأقل)')),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: newAdmin,
            onChanged: (v) => setState(() => newAdmin = v ?? false),
            title: const Text('أدمن (يقدر يعدّل كل حاجة)'),
            subtitle: const Text('لو مش أدمن: يفتح الباب ويغيّر باسورده بس', style: muteStyle),
          ),
          FilledButton(
            onPressed: () async {
              final r = await run(context, () => Api.I.post('/api/users/add', {'u': u.text.trim(), 'p': p.text, 'admin': newAdmin}), done: 'اتضاف');
              if (r != null) {
                u.clear();
                p.clear();
                setState(() => newAdmin = false);
                load();
              }
            },
            child: const Text('إضافة'),
          ),
        ]),
        Section(title: 'المستخدمين (${users.length})', children: [
          for (final x in users)
            ItemRow(title: '${x['name']}', sub: x['admin'] == true ? 'admin' : 'user', actions: [
              smallBtn('مسح', () async {
                if (await confirm(context, 'مسح ${x['name']}؟')) {
                  final r = await run(context, () => Api.I.post('/api/users/del', {'u': x['name']}));
                  if (r != null) load();
                }
              }, red: true),
            ]),
        ]),
      ]),
    );
  }
}

// =====================================================================
// الإعدادات (أدمن): واي فاي، الريلاي، نقطة البوردة، تليجرام، إعادة تشغيل
// =====================================================================
class SettingsTab extends StatefulWidget {
  const SettingsTab({super.key});
  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  final ssid = TextEditingController(), wpass = TextEditingController();
  final pulse = TextEditingController(), r2label = TextEditingController(), apPass = TextEditingController();
  final tgToken = TextEditingController();
  bool r2 = false;
  List<String> nets = [];
  Map<String, dynamic>? tg;
  bool tgEnabled = false, tgNotify = true, tgGuest = true, linkAdmin = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final s = await Api.I.get('/api/settings');
      final t = await Api.I.get('/api/tg');
      if (!mounted) return;
      setState(() {
        ssid.text = (s['ssid'] ?? '').toString();
        pulse.text = (s['pulse'] ?? 1000).toString();
        r2 = s['r2'] == true;
        r2label.text = (s['r2label'] ?? '').toString();
        tg = Map<String, dynamic>.from(t as Map);
        tgEnabled = t['enabled'] == true;
        tgNotify = t['notify'] == true;
        tgGuest = t['guest'] == true;
      });
    } catch (e) {
      if (mounted) showErr(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = tg;
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(padding: const EdgeInsets.only(top: 12, bottom: 24), children: [
        Section(title: '📶 واي فاي البيت', children: [
          Row(children: [
            Expanded(child: TextField(controller: ssid, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'اسم الشبكة'))),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: () async {
                toast(context, 'بيدوّر على الشبكات...');
                final j = await run(context, () => Api.I.get('/api/scan'));
                if (j is List && mounted) {
                  final l = j.map((e) => e['ssid'].toString()).where((e) => e.isNotEmpty).toSet().toList();
                  setState(() => nets = l);
                }
              },
              child: const Text('بحث'),
            ),
          ]),
          if (nets.isNotEmpty)
            Wrap(spacing: 6, children: [for (final n in nets) ActionChip(label: Text(n), onPressed: () => setState(() => ssid.text = n))]),
          const SizedBox(height: 8),
          TextField(controller: wpass, obscureText: true, decoration: const InputDecoration(labelText: 'باسورد الشبكة (سيبه فاضي لو مش هتغيره)')),
          const SizedBox(height: 6),
          const Text('بعد الحفظ البوردة هتعيد التشغيل وتدخل على الشبكة.', style: muteStyle),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () => run(context, () => Api.I.post('/api/settings', {'ssid': ssid.text.trim(), 'wpass': wpass.text}),
                done: 'البوردة بتعيد التشغيل... ادخل تاني بعد دقيقة'),
            child: const Text('حفظ واتصال'),
          ),
        ]),
        Section(title: '🚪 الباب والريلاي', children: [
          TextField(controller: pulse, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'مدة الفتح (ملي ثانية)')),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: r2, onChanged: (v) => setState(() => r2 = v), title: const Text('تشغيل الريلاي التاني (D2)')),
          TextField(controller: r2label, decoration: const InputDecoration(labelText: 'اسم زرار الريلاي التاني')),
          const SizedBox(height: 8),
          TextField(controller: apPass, obscureText: true, decoration: const InputDecoration(labelText: 'باسورد نقطة واي فاي البوردة (8 على الأقل، سيبه فاضي لو مش هتغيره)')),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () {
              final body = <String, dynamic>{'pulse': int.tryParse(pulse.text) ?? 1000, 'r2': r2, 'r2label': r2label.text};
              if (apPass.text.isNotEmpty) body['apPass'] = apPass.text;
              run(context, () => Api.I.post('/api/settings', body), done: 'اتحفظ').then((r) {
                if (r != null) apPass.clear();
              });
            },
            child: const Text('حفظ'),
          ),
        ]),
        Section(title: '🤖 بوت تليجرام', children: [
          if (t != null)
            Text(
              t['hasToken'] != true
                  ? 'مفيش بوت. اعمل بوت من @BotFather وحط التوكن هنا.'
                  : '${t['enabled'] == true ? (t['online'] == true ? '🟢 شغال' : '🟡 بيحاول يتصل (محتاج واي فاي البيت)') : '⚪ متوقف'}${(t['bot'] ?? '').toString().isNotEmpty ? ' — @${t['bot']}' : ''}',
              style: muteStyle,
            ),
          const SizedBox(height: 8),
          TextField(controller: tgToken, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'توكن البوت', hintText: '123456789:AA...')),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: tgEnabled, onChanged: (v) => setState(() => tgEnabled = v), title: const Text('تشغيل البوت')),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: tgNotify, onChanged: (v) => setState(() => tgNotify = v), title: const Text('إشعار للأدمنز لما الباب يتفتح أو كارت غريب')),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: tgGuest, onChanged: (v) => setState(() => tgGuest = v), title: const Text('أي حد يبعت كود صح للبوت يفتح')),
          FilledButton(
            onPressed: () async {
              final body = <String, dynamic>{'enabled': tgEnabled, 'notify': tgNotify, 'guest': tgGuest};
              if (tgToken.text.trim().isNotEmpty) body['token'] = tgToken.text.trim();
              toast(context, 'بيختبر البوت...');
              final r = await run(context, () => Api.I.post('/api/tg', body));
              if (r != null && mounted) {
                tgToken.clear();
                toast(context, r['warn']?.toString() ?? ((r['bot'] ?? '').toString().isNotEmpty ? '✅ البوت شغال: @${r['bot']}' : 'اتحفظ'));
                load();
              }
            },
            child: const Text('حفظ واختبار'),
          ),
          const Divider(height: 28),
          const Text('ربط موبايل بالبوت', style: TextStyle(fontWeight: FontWeight.w700)),
          CheckboxListTile(contentPadding: EdgeInsets.zero, value: linkAdmin, onChanged: (v) => setState(() => linkAdmin = v ?? false), title: const Text('الموبايل ده أدمن في البوت')),
          OutlinedButton(
            onPressed: () async {
              final r = await run(context, () => Api.I.post('/api/tg/link', {'admin': linkAdmin}));
              if (r != null) load();
            },
            child: const Text('اعمل كود ربط'),
          ),
          if (t != null && (t['link'] ?? '').toString().isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
              child: Column(children: [
                const Text('ابعت للبوت من الموبايل الجديد:'),
                SelectableText('/link ${t['link']}', textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                Text('الكود شغال ${((t['linkLeft'] ?? 0) as num) ~/ 60 + 1} دقايق', style: muteStyle),
              ]),
            ),
          const SizedBox(height: 8),
          if (t != null)
            for (final x in (t['users'] ?? []) as List)
              ItemRow(title: '${x['name']}', sub: '${x['admin'] == true ? 'admin' : 'user'} • ${x['id']}', actions: [
                smallBtn('شيل', () async {
                  if (await confirm(context, 'شيل ${x['name']} من البوت؟')) {
                    final r = await run(context, () => Api.I.post('/api/tg/del', {'id': x['id']}));
                    if (r != null) load();
                  }
                }, red: true),
              ]),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () async {
              if (await confirm(context, 'هيتمسح التوكن وكل الموبايلات المربوطة. متأكد؟')) {
                final r = await run(context, () => Api.I.post('/api/tg', {'removeToken': true}), done: 'اتشال');
                if (r != null) load();
              }
            },
            child: const Text('شيل البوت من الجهاز ده', style: TextStyle(color: Colors.redAccent)),
          ),
        ]),
        const GateExtras(),
        Section(title: '⚙️ البوردة', children: [
          OutlinedButton(
            onPressed: () async {
              if (await confirm(context, 'إعادة تشغيل البوردة؟')) {
                if (!context.mounted) return;
                run(context, () => Api.I.post('/api/reboot'), done: 'بتعيد التشغيل');
              }
            },
            child: const Text('إعادة تشغيل البوردة'),
          ),
        ]),
      ]),
    );
  }
}

// =====================================================================
// مفتاح NFC (للكل)
// =====================================================================
class KeyTab extends StatefulWidget {
  const KeyTab({super.key});
  @override
  State<KeyTab> createState() => _KeyTabState();
}

class _KeyTabState extends State<KeyTab> {
  String key = '', id = '', nfc = 'on';
  bool show = false;
  int pairLeft = 0;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    refresh();
    timer = Timer.periodic(const Duration(seconds: 1), (_) => refresh());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    final k = await Native.key(), i = await Native.id(), n = await Native.nfcState(), p = await Native.pairingLeft();
    if (!mounted) return;
    setState(() {
      key = k;
      id = i;
      nfc = n;
      pairLeft = p;
    });
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = Api.I.token.isNotEmpty;
    return ListView(padding: const EdgeInsets.only(top: 12, bottom: 24), children: [
      Section(title: '📡 الموبايل كمفتاح', children: [
        Text(
          nfc == 'none'
              ? '❌ الموبايل ده مفيهوش NFC يقدر يشتغل كارت. استخدم زرار "افتح الباب" أو تليجرام.'
              : nfc == 'off'
                  ? '⚠️ الـNFC مقفول. شغّله من الإعدادات.'
                  : '🟢 جاهز. افتح قفل الموبايل وقرّب ضهره من القارئ، حتى لو الأبلكيشن مقفول.',
        ),
        if (nfc == 'off') ...[
          const SizedBox(height: 8),
          OutlinedButton(onPressed: Native.openNfcSettings, child: const Text('افتح إعدادات NFC')),
        ],
      ]),
      Section(title: 'رقم الموبايل والكود', children: [
        const Text('رقم الموبايل (ID)', style: muteStyle),
        SelectableText(id, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, fontFamily: 'monospace')),
        const SizedBox(height: 8),
        const Text('الكود السري', style: muteStyle),
        Text(show ? key : '••••••••••••••••', textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 18, fontFamily: 'monospace')),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton(onPressed: () => setState(() => show = !show), child: Text(show ? 'إخفاء' : 'إظهار')),
          OutlinedButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: key));
              toast(context, 'اتنسخ. متبعتهوش لحد.');
            },
            child: const Text('نسخ'),
          ),
        ]),
      ]),
      Section(title: 'تسجيل الموبايل ده في البوردة', children: [
        if (loggedIn) ...[
          const Text('الأسهل: سجّله على طول من هنا (لازم تكون متصل بالبوردة).', style: muteStyle),
          const SizedBox(height: 8),
          BigButton(
            label: '📱 سجّل الموبايل ده',
            onPressed: () => run(context, () => Api.I.post('/api/phones/self', {'key': key}), done: '✅ الموبايل اتسجل. قرّبه من القارئ وجرّب'),
          ),
          const SizedBox(height: 14),
        ],
        const Text('أو بالتقريب: الأدمن يضغط "سجّل موبايل تاني بتقريبه"، وإنت تشغّل وضع التسجيل هنا وتقرّب الموبايل من القارئ.', style: muteStyle),
        const SizedBox(height: 8),
        if (pairLeft > 0) Text('📡 وضع التسجيل شغال: ${pairLeft ~/ 1000 + 1} ثانية', style: const TextStyle(color: green)),
        OutlinedButton(
          onPressed: () async {
            if (pairLeft > 0) {
              await Native.stopPairing();
            } else {
              await Native.startPairing();
            }
            refresh();
          },
          child: Text(pairLeft > 0 ? 'إلغاء وضع التسجيل' : 'شغّل وضع التسجيل (60 ثانية)'),
        ),
      ]),
      Section(title: 'تغيير الكود', children: [
        const Text('لو غيّرت الكود، الموبايل لازم يتمسح من البوردة ويتسجل تاني.', style: muteStyle),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton(
            onPressed: () async {
              if (await confirm(context, 'كود جديد؟ الكود القديم مش هيفتح تاني.')) {
                await Native.newKey();
                refresh();
              }
            },
            child: const Text('كود جديد عشوائي'),
          ),
          OutlinedButton(
            onPressed: () async {
              final k = await askText(context, 'اكتب الكود (8 لـ 32 حرف إنجليزي أو رقم)', ltr: true);
              if (k == null || k.isEmpty) return;
              final good = await Native.setKey(k);
              if (context.mounted) toast(context, good ? 'اتحفظ' : 'الكود لازم 8 لـ 32 حرف إنجليزي أو رقم');
              refresh();
            },
            child: const Text('اكتب كود بنفسك'),
          ),
        ]),
      ]),
    ]);
  }
}

// =====================================================================
// حسابي (لليوزر العادي)
// =====================================================================
class AccountTab extends StatelessWidget {
  const AccountTab({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.only(top: 12, bottom: 24), children: const [
      Section(title: 'صلاحياتك', children: [
        Text('تقدر تفتح الباب من الرئيسية، أو بمفتاح NFC بتاع الموبايل، وتغيّر باسوردك. أي تعديل تاني محتاج أدمن.', style: muteStyle),
      ]),
      MeSection(),
      ShortcutKeySection(),
      LogSection(),
    ]);
  }
}


/// القارئ البعيد (D1 mini) و MQTT لأبلكيشن بيتي: إضافات SmartNode Gate
class GateExtras extends StatefulWidget {
  const GateExtras({super.key});
  @override
  State<GateExtras> createState() => _GateExtrasState();
}

class _GateExtrasState extends State<GateExtras> {
  Map<String, dynamic>? rd, mq;
  final rdName = TextEditingController();
  final host = TextEditingController(), port = TextEditingController(text: '8883'), user = TextEditingController(), pass = TextEditingController(), prefix = TextEditingController(text: 'smarthome');
  bool on = false, tls = true;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final r = await Api.I.get('/api/readers');
      final m = await Api.I.get('/api/mqtt');
      if (!mounted) return;
      setState(() {
        rd = Map<String, dynamic>.from(r as Map);
        mq = Map<String, dynamic>.from(m as Map);
        on = m['on'] == true;
        tls = m['tls'] != false;
        host.text = '${m['host'] ?? ''}';
        port.text = '${m['port'] ?? 8883}';
        user.text = '${m['user'] ?? ''}';
        prefix.text = '${m['prefix'] ?? 'smarthome'}';
      });
    } catch (_) {
      // بوردة DoorKit قديمة من غير الإضافات دي: القسم ده بيستخبى
      if (mounted) setState(() => rd = null);
    }
  }

  Future<void> _pair() async {
    await run(context, () => Api.I.post('/api/readers/pair', {'name': rdName.text}), done: 'شغّل بوردة القارئ دلوقتي');
    rdName.clear();
    var n = 0;
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 2), (t) async {
      await load();
      if (++n > 31 || rd?['pairing'] != true) t.cancel();
    });
  }

  Future<void> _saveMq() async {
    final o = <String, dynamic>{'on': on, 'host': host.text.trim(), 'port': int.tryParse(port.text) ?? 8883, 'tls': tls, 'user': user.text.trim(), 'prefix': prefix.text.trim()};
    if (pass.text.isNotEmpty) o['pass'] = pass.text;
    await run(context, () => Api.I.post('/api/mqtt', o), done: 'اتحفظ');
    pass.clear();
    Future.delayed(const Duration(seconds: 4), load);
  }

  @override
  Widget build(BuildContext context) {
    final r = rd, m = mq;
    if (r == null || m == null) return const SizedBox.shrink();
    final list = (r['list'] as List? ?? []);
    return Column(children: [
      Section(title: '📡 القارئ البعيد (D1 mini)', children: [
        const Text('لو القارئ بعيد عن البوردة: بوردة D1 mini جنب الباب بتكلم البوردة دي من غير سلك.', style: TextStyle(color: muted, height: 1.5)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: TextField(controller: rdName, decoration: const InputDecoration(labelText: 'اسم القارئ'))),
          const SizedBox(width: 8),
          FilledButton(onPressed: _pair, child: const Text('اربط')),
        ]),
        if (r['pairing'] == true) const Padding(padding: EdgeInsets.only(top: 8), child: Text('⏳ مستني القارئ... شغّل بوردة القارئ دلوقتي')),
        for (final x in list)
          ItemRow(
            title: '${x['name']}${x['online'] == true ? '  🟢 متصل' : '  ⚪ مش متصل'}',
            sub: '${x['id']}',
            actions: [
              smallBtn('شيل', () async {
                if (!await confirm(context, 'شيل القارئ ده؟')) return;
                if (!context.mounted) return;
                await run(context, () => Api.I.post('/api/readers/del', {'id': x['id']}));
                load();
              }, red: true),
            ],
          ),
      ]),
      Section(title: '🏠 أبلكيشن بيتي (MQTT)', children: [
        Text(on ? (m['connected'] == true ? '🟢 متصل. البوابة ظاهرة في الأجهزة باسم ${m['id']}' : '🟡 بيحاول يتصل (محتاج واي فاي البيت)') : '⚪ مقفول: البوابة مش ظاهرة في الأجهزة ومش بتتفتح من بره البيت.',
            style: const TextStyle(color: muted, height: 1.5)),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('شغّل MQTT'), value: on, onChanged: (v) => setState(() => on = v)),
        TextField(controller: host, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'السيرفر', hintText: 'xxxx.s1.eu.hivemq.cloud')),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: TextField(controller: port, keyboardType: TextInputType.number, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'البورت'))),
          const SizedBox(width: 8),
          Expanded(child: SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('TLS'), value: tls, onChanged: (v) => setState(() => tls = v))),
        ]),
        TextField(controller: user, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'اليوزر')),
        const SizedBox(height: 8),
        TextField(controller: pass, obscureText: true, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'الباسورد', hintText: 'سيبه فاضي لو مش هتغيّره')),
        const SizedBox(height: 8),
        TextField(controller: prefix, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'Prefix')),
        const SizedBox(height: 10),
        BigButton(label: 'حفظ', onPressed: _saveMq),
      ]),
    ]);
  }
}


/// مفتاح الاختصارات: يفتح الباب بخطوة واحدة من آيفون أو ستيكر NFC أو ويدجت (من غير تسجيل دخول)
class ShortcutKeySection extends StatefulWidget {
  const ShortcutKeySection({super.key});
  @override
  State<ShortcutKeySection> createState() => _ShortcutKeySectionState();
}

class _ShortcutKeySectionState extends State<ShortcutKeySection> {
  String? _key, _url;
  bool _old = false;

  Future<void> _load(bool fresh) async {
    if (fresh) {
      final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
                title: const Text('مفتاح جديد؟'),
                content: const Text('المفتاح القديم هيبطل على طول، وأي اختصار أو ستيكر عليه هيحتاج المفتاح الجديد.'),
                actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لأ')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('أيوه'))],
              ));
      if (ok != true) return;
    }
    try {
      final r = await Api.I.post('/api/skey', {'new': fresh});
      if (!mounted) return;
      setState(() {
        _key = '${r['key']}';
        _url = '${r['url']}';
      });
      if (fresh) toast(context, 'اتعمل مفتاح جديد');
    } catch (e) {
      if (!mounted) return;
      // بوردة بسوفت قديم من غير مفتاح الاختصارات
      setState(() => _old = true);
    }
  }

  Widget _copyRow(String label, String v) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(children: [
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: muteStyle),
            SelectableText(v, textDirection: TextDirection.ltr, style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5)),
          ])),
          IconButton(
              tooltip: 'نسخ',
              onPressed: () {
                Clipboard.setData(ClipboardData(text: v));
                toast(context, 'اتنسخ');
              },
              icon: const Icon(Icons.copy, size: 20)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return Section(title: '🔑 مفتاح الاختصارات', children: [
      const Text('يفتح الباب بخطوة واحدة من اختصار آيفون (سيري، خبطتين على ضهر الموبايل، زرار Action) أو ستيكر NFC أو ويدجت. اعمل يوزر لكل جهاز، فلو حاجة ضاعت تمسح يوزرها بس.',
          style: muteStyle),
      if (_old)
        const Padding(padding: EdgeInsets.only(top: 8), child: Text('البوردة محتاجة آخر سوفت للبوابة عشان الميزة دي.', style: TextStyle(color: Colors.amber))),
      if (_key != null) ...[
        _copyRow('المفتاح (Header اسمه X-Key على /api/open)', _key!),
        _copyRow('لينك الفتح', _url!),
      ],
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        OutlinedButton.icon(onPressed: () => _load(false), icon: const Icon(Icons.key), label: const Text('اعرض المفتاح')),
        OutlinedButton.icon(onPressed: () => _load(true), icon: const Icon(Icons.autorenew), label: const Text('مفتاح جديد')),
      ]),
    ]);
  }
}
