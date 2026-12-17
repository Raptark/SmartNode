import 'package:flutter/material.dart';

import 'api.dart';
import 'native.dart';
import 'tabs.dart';
import 'ui.dart';

/// البوابات (SmartNode Gate / DoorKit) جوه أبلكيشن بيتي:
/// فتح الباب، والكروت، والأكواد، والموبايلات، والمستخدمين، وتليجرام، ومفتاح NFC.
/// الكلام مع البوردة نفسها بالـ API بتاعها (على واي فاي البيت أو نقطة البوردة 192.168.4.1).

/// أي خطأ: رسالة تحت، ولو الجلسة خلصت يرجع لصفحة الدخول.
void showErr(BuildContext context, Object e) {
  toast(context, e.toString());
  if (e is ApiError && e.code == 401) {
    Api.I.token = '';
    Api.I.save();
    final g = Api.I.gate;
    if (g != null) {
      Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => GateLoginScreen(gate: g)), (r) => r.isFirst);
    }
  }
}

/// يفتح بوابة: لو متسجل دخول يروح على طول للتحكم، وإلا صفحة الدخول
Future<void> openGate(BuildContext context, Gate g) async {
  Api.I.use(g);
  if (g.base.contains('192.168.4.1')) await Native.bindWifi();   // نقطة البوردة مفيهاش نت
  if (!context.mounted) return;
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => g.token.isEmpty ? GateLoginScreen(gate: g) : const GateShell()));
  await Native.unbindWifi();
}

// ---------------- لستة البوابات ----------------
class GatesScreen extends StatefulWidget {
  const GatesScreen({super.key});
  @override
  State<GatesScreen> createState() => _GatesScreenState();
}

class _GatesScreenState extends State<GatesScreen> {
  @override
  void initState() {
    super.initState();
    Gates.load().then((_) => mounted ? setState(() {}) : null);
  }

  Future<void> _add() async {
    final a = await askText(context, 'عنوان البوابة', hint: 'doorkit.local أو 192.168.1.50', ltr: true);
    if (a == null || a.trim().isEmpty) return;
    final g = await Gates.byBase(a);
    if (mounted) setState(() {});
    if (mounted) await openGate(context, g);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('🔐 البوابات')),
      floatingActionButton: FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.add), label: const Text('بوابة')),
      body: ListView(padding: const EdgeInsets.only(bottom: 90), children: [
        Section(title: 'بواباتك', children: [
          if (Gates.list.isEmpty)
            const Text('مفيش بوابات لسه. دوس "+ بوابة" واكتب عنوانها، أو افتحها من الأجهزة لو MQTT شغال فيها.', style: TextStyle(color: muted, height: 1.6)),
          for (final g in Gates.list)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(child: Text('🚪')),
              title: Text(g.name),
              subtitle: Text('${g.base.replaceFirst('http://', '')}${g.user.isNotEmpty ? ' • ${g.user}${g.admin ? ' (أدمن)' : ''}' : ''}', textDirection: TextDirection.ltr, textAlign: TextAlign.right),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  if (!await confirm(context, 'تشيل ${g.name} من الأبلكيشن؟ (البوردة نفسها مش هتتغير)')) return;
                  Gates.list.remove(g);
                  await Gates.save();
                  if (mounted) setState(() {});
                },
              ),
              onTap: () async {
                await openGate(context, g);
                if (mounted) setState(() {});
              },
            ),
        ]),
        Section(title: '🔑 مفتاح NFC', children: [
          const Text('الموبايل ده نفسه يبقى مفتاح: بتقرّبه من القارئ والباب يفتح، حتى والأبلكيشن مقفول.', style: TextStyle(color: muted, height: 1.6)),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.nfc),
            label: const Text('مفتاح NFC بتاع الموبايل ده'),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => Scaffold(appBar: AppBar(title: const Text('مفتاح NFC')), body: const KeyTab()))),
          ),
        ]),
      ]),
    );
  }
}

// ---------------- الدخول ----------------
class GateLoginScreen extends StatefulWidget {
  final Gate gate;
  const GateLoginScreen({super.key, required this.gate});
  @override
  State<GateLoginScreen> createState() => _GateLoginScreenState();
}

class _GateLoginScreenState extends State<GateLoginScreen> {
  late final _base = TextEditingController(text: widget.gate.base.replaceFirst('http://', ''));
  late final _u = TextEditingController(text: widget.gate.user);
  final _p = TextEditingController();
  final _code = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    Api.I.use(widget.gate);
  }

  Future<void> _login() async {
    setState(() => _busy = true);
    Api.I.base = Api.normBase(_base.text);
    try {
      await Api.I.login(_u.text.trim(), _p.text);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const GateShell()));
    } catch (e) {
      if (mounted) showErr(context, e);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _guest() async {
    Api.I.base = Api.normBase(_base.text);
    try {
      await Api.I.post('/api/code', {'code': _code.text.trim()});
      _code.clear();
      await Api.I.save();
      if (mounted) toast(context, '✅ الباب اتفتح');
    } catch (e) {
      if (mounted) showErr(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('🚪 ${widget.gate.name}')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Section(title: 'عنوان البوردة', children: [
            TextField(controller: _base, textDirection: TextDirection.ltr, decoration: const InputDecoration(hintText: '192.168.4.1')),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              for (final s in ['192.168.4.1', 'doorkit.local'])
                ActionChip(label: Text(s), onPressed: () => setState(() => _base.text = s)),
            ]),
            const SizedBox(height: 6),
            const Text('من غير واي فاي البيت: ادخل على شبكة DoorKit-xxxx واستخدم 192.168.4.1', style: TextStyle(color: muted, fontSize: 13)),
          ]),
          Section(title: '🔐 تسجيل الدخول', children: [
            TextField(controller: _u, decoration: const InputDecoration(labelText: 'اسم المستخدم')),
            const SizedBox(height: 10),
            TextField(controller: _p, obscureText: true, decoration: const InputDecoration(labelText: 'كلمة السر'), onSubmitted: (_) => _login()),
            const SizedBox(height: 12),
            BigButton(label: _busy ? 'بيدخل...' : 'دخول', onPressed: _busy ? null : _login),
          ]),
          Section(title: '🔢 معاك كود الباب؟', children: [
            Row(children: [
              Expanded(
                child: TextField(controller: _code, obscureText: true, keyboardType: TextInputType.number, textDirection: TextDirection.ltr, decoration: const InputDecoration(hintText: 'الكود')),
              ),
              const SizedBox(width: 8),
              FilledButton(onPressed: _guest, child: const Text('افتح')),
            ]),
          ]),
        ],
      ),
    );
  }
}

// ---------------- التحكم بالتابات ----------------
class GateShell extends StatefulWidget {
  const GateShell({super.key});
  @override
  State<GateShell> createState() => _GateShellState();
}

class _GateShellState extends State<GateShell> {
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    final admin = Api.I.admin;
    final pages = <(String, IconData, Widget)>[
      ('الباب', Icons.door_front_door, const OpenTab()),
      if (admin) ('الكروت', Icons.badge, const CardsTab()),
      if (admin) ('المستخدمين', Icons.group, const UsersTab()),
      if (admin) ('الإعدادات', Icons.settings, const SettingsTab()),
      ('مفتاح NFC', Icons.nfc, const KeyTab()),
      if (!admin) ('حسابي', Icons.person, const AccountTab()),
    ];
    if (_i >= pages.length) _i = 0;
    return Scaffold(
      appBar: AppBar(
        title: Text('${pages[_i].$1}  •  ${Api.I.user}${admin ? ' (أدمن)' : ''}', style: const TextStyle(fontSize: 17)),
        actions: [
          IconButton(
            tooltip: 'خروج',
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await Api.I.logout();
              final g = Api.I.gate;
              if (!context.mounted || g == null) return;
              Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => GateLoginScreen(gate: g)));
            },
          ),
        ],
      ),
      body: IndexedStack(index: _i, children: [for (final p in pages) p.$3]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _i,
        onDestinationSelected: (v) => setState(() => _i = v),
        destinations: [for (final p in pages) NavigationDestination(icon: Icon(p.$2), label: p.$1)],
      ),
    );
  }
}
