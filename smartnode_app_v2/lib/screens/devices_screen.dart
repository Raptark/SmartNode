import 'package:flutter/material.dart';

import '../app_state.dart';
import '../main.dart';
import '../widgets/comp_tile.dart';
import 'device_screen.dart';
import 'home_shell.dart';

class DevicesScreen extends StatelessWidget {
  const DevicesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        if (app.settings.host.isEmpty) {
          return _empty(context, '🏠', 'أهلاً بيك', 'أول خطوة: اكتب بيانات سيرفر MQTT في الإعدادات.', 'الإعدادات', 4);
        }
        final list = app.sortedDevices;
        if (list.isEmpty) {
          return _empty(context, '📡', 'لسه مفيش أجهزة',
              'أجهزة SmartNode و Tasmota بتظهر هنا لوحدها، طالما متوصلة بنفس السيرفر. أجهزة Sabry Garage بتضيفها من الإعدادات.\nمعندكش جهاز لسه؟ ابدأ من مصمم المشاريع.',
              'افتح المصمم', 2);
        }
        return RefreshIndicator(
          onRefresh: () => app.connect(),
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [for (final d in list) DeviceCard(device: d)],
          ),
        );
      },
    );
  }

  Widget _empty(BuildContext context, String icon, String title, String text, String btn, int tab) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(icon, style: const TextStyle(fontSize: 52)),
            const SizedBox(height: 8),
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60)),
            const SizedBox(height: 16),
            FilledButton(onPressed: () => HomeShell.of(context)?.goTo(tab), child: Text(btn)),
          ]),
        ),
      );
}

class DeviceCard extends StatelessWidget {
  final Device device;
  const DeviceCard({super.key, required this.device});

  @override
  Widget build(BuildContext context) {
    final d = device;
    return Card(
      color: kCard,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: kLine)),
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DeviceScreen(deviceId: d.id))),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Row(children: [
              Expanded(child: Text(d.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis)),
              OnlineDot(online: d.online),
              const SizedBox(width: 8),
              Chip(label: Text(d.kindLabel, style: const TextStyle(fontSize: 11)), visualDensity: VisualDensity.compact, padding: EdgeInsets.zero),
              const Icon(Icons.chevron_left, color: Colors.white38),
            ]),
          ),
        ),
        CompGrid(device: d),
      ]),
    );
  }
}

class OnlineDot extends StatelessWidget {
  final bool? online;
  const OnlineDot({super.key, required this.online});

  @override
  Widget build(BuildContext context) {
    final (c, t) = online == null ? (Colors.grey, 'مش معروف') : online! ? (kGreen, 'متصل') : (kRed, 'مش متصل');
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
      const SizedBox(width: 4),
      Text(t, style: const TextStyle(fontSize: 12, color: Colors.white60)),
    ]);
  }
}
