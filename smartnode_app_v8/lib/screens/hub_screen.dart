import 'package:flutter/material.dart';

import '../app_state.dart';
import '../gate/gate_main.dart';
import '../hub/catalog.dart';
import '../hub/hub_state.dart';
import '../main.dart';
import '../voice.dart';
import 'designer_screen.dart';
import 'events_screen.dart';
import 'flash_screen.dart';
import 'home_shell.dart';
import 'server_screen.dart';
import 'web_app_screen.dart';
import 'settings_screen.dart';

/// صفحة كاملة لشاشة كانت تبويب (الأحداث، الإعدادات)
Future<void> pushPage(BuildContext context, String title, Widget body) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => Scaffold(appBar: AppBar(title: Text(title)), body: body)));

void openSettings(BuildContext context) => pushPage(context, 'الإعدادات', const SettingsScreen());
void openEvents(BuildContext context) => pushPage(context, 'الأحداث', const EventsScreen());

/// الرئيسية: البيت كله في صفحة، والأبلكيشن بيشغّلك اللي محتاجه حسب مشاريعك
class HubScreen extends StatelessWidget {
  const HubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([app, hub]),
      builder: (context, _) {
        final devs = app.sortedDevices;
        final online = devs.where((d) => d.online == true).length;
        final today = DateTime.now();
        final alarms = app.events.where((e) => e.alarm && e.t.year == today.year && e.t.month == today.month && e.t.day == today.day).length;
        final active = hub.activeModules;
        final mods = kModules.where((m) => active.contains(m.id)).toList();
        return ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 30), children: [
          _hero(context, devs.length, online, alarms),
          if (devs.isEmpty && hub.projects.isEmpty) _startCard(context),
          _sectionTitle(context, 'اللي بتستخدمه', action: TextButton.icon(onPressed: () => _customize(context), icon: const Icon(Icons.tune, size: 18), label: const Text('خصّص'))),
          GridView.count(
            crossAxisCount: MediaQuery.of(context).size.width > 600 ? 4 : 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: .95,
            children: [for (final m in mods) _moduleTile(context, m)],
          ),
          _sectionTitle(context, 'مشاريعي', action: TextButton.icon(onPressed: () => HomeShell.of(context)?.goTo(3), icon: const Icon(Icons.add, size: 18), label: const Text('مشروع جديد'))),
          if (hub.projects.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('أي مشروع تعمله في المصمم هيظهر هنا، والأبلكيشن هيشغّلك الحاجات اللي محتاجها (البوابات، الإنذارات، شرايط الليد، السيرفر...).',
                    style: TextStyle(color: Colors.white70)),
              ),
            )
          else
            for (final p in hub.projects.take(8)) _projectTile(context, p),
          if (hub.serverHost.isNotEmpty && hub.svcUp.values.any((v) => v)) ...[
            _sectionTitle(context, 'على السيرفر', action: TextButton(onPressed: () => HomeShell.of(context)?.goTo(4), child: const Text('الكل'))),
            SizedBox(
              height: 92,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final a in kServerApps.where((a) => hub.svcUp[a.id] == true).take(10))
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: Material(
                      color: kCard,
                      borderRadius: BorderRadius.circular(18),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => openServerApp(context, a),
                        child: Container(
                          width: 96,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: kLine)),
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Text(a.emoji, style: const TextStyle(fontSize: 26)),
                            const SizedBox(height: 4),
                            Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                          ]),
                        ),
                      ),
                    ),
                  ),
              ]),
            ),
          ],
        ]);
      },
    );
  }

  Widget _hero(BuildContext context, int total, int online, int alarms) {
    final h = DateTime.now().hour;
    final hello = h < 12 ? 'صباح الخير ☀️' : (h < 18 ? 'أهلاً بيك 👋' : 'مساء الخير 🌙');
    Widget chip(IconData i, String t, Color c, VoidCallback onTap) => InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: c.withValues(alpha: .14), borderRadius: BorderRadius.circular(999), border: Border.all(color: c.withValues(alpha: .4))),
            child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(i, size: 15, color: c), const SizedBox(width: 5), Text(t, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700))]),
          ),
        );
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(colors: [kGreen.withValues(alpha: .22), kBlue.withValues(alpha: .22)], begin: Alignment.topRight, end: Alignment.bottomLeft),
        border: Border.all(color: kLine),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(hello, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(alarms > 0 ? 'في $alarms إنذار النهارده، شوفهم.' : (total == 0 ? 'يلا نبدأ أول مشروع.' : 'البيت تمام.'), style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          chip(Icons.memory, '$online من $total جهاز شغال', online == total && total > 0 ? kGreen : Colors.amber, () => HomeShell.of(context)?.goTo(1)),
          chip(Icons.warning_amber, alarms == 0 ? 'مفيش إنذارات' : '$alarms إنذار', alarms == 0 ? kGreen : kRed, () => openEvents(context)),
          chip(Icons.dns, hub.serverHost.isEmpty ? 'من غير سيرفر' : '${hub.svcUp.values.where((v) => v).length} أبلكيشن على السيرفر', kBlue,
              () => HomeShell.of(context)?.goTo(4)),
          chip(app.conn == ConnState.on ? Icons.cloud_done : Icons.cloud_off, app.conn == ConnState.on ? 'متصل' : 'مش متصل',
              app.conn == ConnState.on ? kGreen : kRed, () => openSettings(context)),
        ]),
      ]),
    );
  }

  Widget _startCard(BuildContext context) {
    const steps = [
      ('🧩', 'اختار مشروع', 'من المصمم: بوابة، إنذار غاز، نور، زرع...'),
      ('🛒', 'اشتري القطع', 'قايمة بالصور والأسماء اللي تدوّر بيها'),
      ('🔌', 'وصّل', 'رسمة خطوة بخطوة لكل سلك'),
      ('⚡', 'احرق', 'من الموبايل بكابل OTG، أو من الكمبيوتر'),
      ('📱', 'اتحكم', 'الجهاز يظهر هنا لوحده'),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('أول مرة؟ 5 خطوات وبيتك يبقى ذكي', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          for (final (i, s) in steps.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                CircleAvatar(radius: 15, backgroundColor: kGreen.withValues(alpha: .25), child: Text('${i + 1}', style: const TextStyle(fontWeight: FontWeight.w800))),
                const SizedBox(width: 10),
                Text(s.$1, style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 8),
                Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.$2, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(s.$3, style: const TextStyle(fontSize: 12.5, color: Colors.white60)),
                ])),
              ]),
            ),
          const SizedBox(height: 8),
          FilledButton.icon(onPressed: () => HomeShell.of(context)?.goTo(3), icon: const Icon(Icons.rocket_launch), label: const Text('ابدأ من المصمم')),
          const SizedBox(height: 6),
          OutlinedButton(onPressed: () => openSettings(context), child: const Text('عندي أجهزة شغالة: اربطني بالسيرفر')),
          const SizedBox(height: 6),
          TextButton.icon(onPressed: () => _openModule(context, 'help'), icon: const Icon(Icons.ondemand_video), label: const Text('شوف فيديوهات الشرح الأول')),
        ]),
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String t, {Widget? action}) => Padding(
        padding: const EdgeInsets.fromLTRB(6, 14, 0, 6),
        child: Row(children: [Expanded(child: Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))), if (action != null) action]),
      );

  Widget _moduleTile(BuildContext context, AppModule m) => Material(
        color: kCard,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _openModule(context, m.id),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: kLine)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: m.color.withValues(alpha: .18), borderRadius: BorderRadius.circular(14)),
                child: Icon(m.icon, color: m.color),
              ),
              const SizedBox(height: 8),
              Text(m.name, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
            ]),
          ),
        ),
      );

  static void _openModule(BuildContext context, String id) {
    final shell = HomeShell.of(context);
    switch (id) {
      case 'devices' || 'wled' || 'zigbee' || 'tuya':
        shell?.goTo(1);
      case 'panel':
        shell?.goTo(2);
      case 'designer':
        shell?.goTo(3);
      case 'server':
        shell?.goTo(4);
      case 'flash':
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FlashScreen()));
      case 'gates':
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GatesScreen()));
      case 'notify':
        openEvents(context);
      case 'voice':
        openVoice(context);
      case 'share':
        openSettings(context);
      case 'help':
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WebAppScreen(title: 'الشرح والفيديوهات', url: 'https://raptark.github.io/SmartNode/videos/')));
      case 'ha' || 'cameras':
        final a = serverApp(id == 'ha' ? 'ha' : 'frigate')!;
        if (hub.serverHost.isEmpty) {
          shell?.goTo(4);
        } else {
          openServerApp(context, a);
        }
    }
  }

  Widget _projectTile(BuildContext context, MyProject p) => Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: ListTile(
          leading: Text(p.icon, style: const TextStyle(fontSize: 28)),
          title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text(p.boardName.isEmpty ? (p.ext ? 'سوفت جاهز' : '') : p.boardName),
          trailing: const Icon(Icons.chevron_left),
          onTap: () => _projectSheet(context, p),
        ),
      );

  void _projectSheet(BuildContext context, MyProject p) {
    final mods = modulesForProject(p.id).map(moduleOf).whereType<AppModule>().toList();
    showModalBottomSheet(
      context: context,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${p.icon}  ${p.name}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            if (p.boardName.isNotEmpty) Text(p.boardName, style: const TextStyle(color: Colors.white60)),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(c);
                HomeShell.of(context)?.goTo(3);
                DesignerScreen.openProject(p.id, p.board);
              },
              icon: const Icon(Icons.design_services),
              label: const Text('افتح المشروع (القطع والتوصيل والحرق)'),
            ),
            if (!p.ext) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(c);
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FlashScreen()));
                },
                icon: const Icon(Icons.usb),
                label: const Text('احرق البوردة من الموبايل'),
              ),
            ],
            const SizedBox(height: 12),
            const Text('بيشغّلك في الأبلكيشن:', style: TextStyle(color: Colors.white70)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final m in mods)
                ActionChip(
                  avatar: Icon(m.icon, size: 18, color: m.color),
                  label: Text(m.name),
                  onPressed: () {
                    Navigator.pop(c);
                    _openModule(context, m.id);
                  },
                ),
            ]),
            const SizedBox(height: 8),
            TextButton(
                onPressed: () {
                  hub.removeProject(p);
                  Navigator.pop(c);
                },
                child: const Text('شيله من مشاريعي', style: TextStyle(color: kRed))),
          ]),
        ),
      ),
    );
  }

  void _customize(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (c) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .75,
        builder: (c, sc) => ListenableBuilder(
          listenable: hub,
          builder: (c, _) {
            final auto = hub.autoModules;
            return ListView(controller: sc, padding: const EdgeInsets.all(12), children: [
              const Padding(
                padding: EdgeInsets.all(8),
                child: Text('شغّل اللي إنت محتاجه. الحاجات اللي عليها "لوحده" اتشغلت عشان الأجهزة أو السيرفر موجودين.', style: TextStyle(color: Colors.white70)),
              ),
              for (final m in kModules)
                SwitchListTile(
                  secondary: Icon(m.icon, color: m.color),
                  title: Text(m.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(auto.contains(m.id) ? '${m.desc} · لوحده' : m.desc),
                  value: hub.activeModules.contains(m.id),
                  onChanged: auto.contains(m.id) ? null : (v) => hub.toggleModule(m.id, v),
                ),
            ]);
          },
        ),
      ),
    );
  }
}
