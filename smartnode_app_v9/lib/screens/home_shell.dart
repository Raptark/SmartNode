import 'package:flutter/material.dart';

import '../app_state.dart';
import '../main.dart';
import '../smart.dart';
import 'designer_screen.dart';
import 'devices_screen.dart';
import 'hub_screen.dart';
import 'panel_screen.dart';
import 'server_screen.dart';

/// الشاشة الرئيسية: كل التبويبات القديمة بأرقامها (0-4)، ومعاها المزيد (5) واسأل بيتك (6)
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  /// عشان أي شاشة تقدر تنقل للتبويب التاني: HomeShell.shellKey.currentState?.goTo(1)
  static final GlobalKey<HomeShellState> shellKey = GlobalKey<HomeShellState>();
  static HomeShellState? of(BuildContext context) => shellKey.currentState;

  @override
  State<HomeShell> createState() => HomeShellState();
}

class HomeShellState extends State<HomeShell> {
  int index = 0;
  (String, DateTime)? _lastSos;

  void goTo(int i) {
    houseOn.value = i == 0;
    if (i != 0) houseReplay.value = null;
    setState(() => index = i);
  }

  @override
  void initState() {
    super.initState();
    app.onToast = (m) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
    };
    // إنذار من حساس: الطوارئ بتفتح لوحدها على الغرفة نفسها (مرة كل دقيقتين لنفس الحالة)
    app.onAlarm = (d, c, type, ev) {
      final kind = switch (type) { 'gas' => 'gas', 'water' => 'water', 'flame' || 'smoke' => 'fire', _ => null };
      if (!mounted || kind == null || smart.mode == 'kids') return;
      final now = DateTime.now();
      if (_lastSos != null && _lastSos!.$1 == kind && now.difference(_lastSos!.$2).inSeconds < 120) return;
      _lastSos = (kind, now);
      openSos(context, kind: kind, room: app.roomOf(d).isEmpty ? null : app.roomOf(d));
    };
  }

  @override
  Widget build(BuildContext context) {
    const titles = ['بيتي', 'أجهزتي', 'لوحتي', 'مصمم المشاريع', 'سيرفري', 'المزيد', 'اسأل بيتك'];
    return ListenableBuilder(
      listenable: smart,
      builder: (context, _) => switch (smart.mode) { 'kids' => const KidsHome(), 'elder' => const ElderHome(), _ => _full(context, titles) },
    );
  }

  Widget _full(BuildContext context, List<String> titles) {
    return Scaffold(
      appBar: AppBar(
        title: Text(titles[index]),
        actions: [
          IconButton(tooltip: 'الأحداث', onPressed: () => openEvents(context), icon: const Icon(Icons.notifications_outlined)),
          IconButton(tooltip: 'الإعدادات', onPressed: () => openSettings(context), icon: const Icon(Icons.settings_outlined)),
          const Padding(padding: EdgeInsetsDirectional.only(end: 12), child: ConnBadge()),
        ],
      ),
      body: IndexedStack(
        index: index,
        children: const [HubScreen(), DevicesScreen(), PanelScreen(), DesignerScreen(), ServerScreen(), MoreScreen(), AskScreen()],
      ),
      bottomNavigationBar: GlossDock(index: index, onTap: goTo),
    );
  }
}

/// نقطة حالة الاتصال بالسيرفر
class ConnBadge extends StatelessWidget {
  const ConnBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final (color, text) = switch (app.conn) {
          ConnState.on => (kGreen, 'متصل'),
          ConnState.connecting => (Colors.amber, 'بيتصل...'),
          ConnState.off => (kRed, 'مش متصل'),
        };
        return Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 9, height: 9, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(text, style: const TextStyle(fontSize: 13, color: Colors.white70)),
        ]);
      },
    );
  }
}
