import 'package:flutter/material.dart';

import '../app_state.dart';
import '../main.dart';
import 'designer_screen.dart';
import 'devices_screen.dart';
import 'events_screen.dart';
import 'panel_screen.dart';
import 'settings_screen.dart';

/// الشاشة الرئيسية: 4 تبويبات تحت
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

  void goTo(int i) => setState(() => index = i);

  @override
  void initState() {
    super.initState();
    app.onToast = (m) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
    };
  }

  @override
  Widget build(BuildContext context) {
    const titles = ['بيتي', 'لوحتي', 'مصمم المشاريع', 'الأحداث', 'الإعدادات'];
    return Scaffold(
      appBar: AppBar(
        title: Text(titles[index]),
        actions: const [Padding(padding: EdgeInsetsDirectional.only(end: 14), child: ConnBadge())],
      ),
      body: IndexedStack(
        index: index,
        children: const [DevicesScreen(), PanelScreen(), DesignerScreen(), EventsScreen(), SettingsScreen()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: goTo,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'الأجهزة'),
          NavigationDestination(icon: Icon(Icons.dashboard_customize_outlined), selectedIcon: Icon(Icons.dashboard_customize), label: 'لوحتي'),
          NavigationDestination(icon: Icon(Icons.design_services_outlined), selectedIcon: Icon(Icons.design_services), label: 'المصمم'),
          NavigationDestination(icon: Icon(Icons.notifications_outlined), selectedIcon: Icon(Icons.notifications), label: 'الأحداث'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'الإعدادات'),
        ],
      ),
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
