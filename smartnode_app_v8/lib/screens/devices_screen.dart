import 'package:flutter/material.dart';

import '../app_state.dart';
import '../main.dart';
import '../widgets/comp_tile.dart';
import '../voice.dart';
import '../widgets/share_ui.dart';
import '../widgets/rooms.dart';
import 'device_screen.dart';
import 'home_shell.dart';
import 'hub_screen.dart';

class DevicesScreen extends StatelessWidget {
  const DevicesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        if (app.settings.host.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('🏠', style: TextStyle(fontSize: 52)),
                const SizedBox(height: 8),
                Text('أهلاً بيك', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                const Text('حد في البيت عنده الأبلكيشن متظبط؟ امسح "كود البيت" من موبايله وخلاص.\nأو اكتب بيانات سيرفر MQTT بنفسك.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white60, height: 1.6)),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () async {
                    final v = await scanCode(context, title: 'امسح كود البيت');
                    if (v != null && context.mounted) await importShared(context, v);
                  },
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('امسح كود البيت'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(onPressed: () => openSettings(context), child: const Text('اكتب البيانات بنفسي')),
              ]),
            ),
          );
        }
        final list = app.sortedDevices;
        if (list.isEmpty) {
          return _empty(context, '📡', 'لسه مفيش أجهزة',
              'أجهزة SmartNode و Tasmota بتظهر هنا لوحدها، طالما متوصلة بنفس السيرفر. أجهزة S.Garage بتضيفها من الإعدادات.\nمعندكش جهاز لسه؟ ابدأ من مصمم المشاريع.',
              'افتح المصمم', 3);
        }
        final sel = app.rooms.contains(app.devicesRoom) ? app.devicesRoom : '';
        final shown = sel.isEmpty ? list : list.where((d) => d.room == sel).toList();
        final children = <Widget>[];
        if (sel.isEmpty && app.rooms.isNotEmpty) {
          // الكل: مقسّمين على الغرف
          for (final r in roomOrder()) {
            final ds = list.where((d) => d.room == r).toList();
            if (ds.isEmpty) continue;
            children.add(_RoomHeader(title: roomTitle(r), n: ds.length));
            children.addAll(ds.map((d) => DeviceCard(device: d)));
          }
        } else {
          children.addAll(shown.map((d) => DeviceCard(device: d)));
        }
        if (sel.isNotEmpty && shown.isEmpty) {
          children.add(Padding(
            padding: const EdgeInsets.all(28),
            child: Text('مفيش أجهزة في "$sel" لسه.\nدوس على 🚪 في كارت أي جهاز واختار "$sel".', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60, height: 1.6)),
          ));
        }
        if (app.rooms.isEmpty && list.length > 1) {
          children.insert(
              0,
              const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: Text('💡 عندك أكتر من جهاز؟ قسّمهم على الغرف من الزرار اللي فوق، ودوس على 🚪 في كارت الجهاز.', style: TextStyle(fontSize: 12, color: Colors.white54)),
              ));
        }
        return Stack(children: [
          Column(children: [
            RoomBar(
              selected: sel,
              onSelect: (r) => app.selectRoom(devices: r),
              count: (r) => r.isEmpty ? list.length : list.where((d) => d.room == r).length,
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => app.connect(),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 90),
                  children: children,
                ),
              ),
            ),
          ]),
          const PositionedDirectional(end: 16, bottom: 16, child: VoiceButton()),
        ]);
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
              IconButton(
                tooltip: 'الغرفة',
                visualDensity: VisualDensity.compact,
                icon: Icon(d.room.isEmpty ? Icons.meeting_room_outlined : Icons.meeting_room, size: 20, color: d.room.isEmpty ? Colors.white38 : kGreen),
                onPressed: () async {
                  final r = await pickRoom(context, d.room);
                  if (r != null) app.setDeviceRoom(d, r);
                },
              ),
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

class _RoomHeader extends StatelessWidget {
  final String title;
  final int n;
  const _RoomHeader({required this.title, required this.n});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
        child: Row(children: [
          const Icon(Icons.meeting_room_outlined, size: 18, color: kGreen),
          const SizedBox(width: 6),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(width: 6),
          Text('$n', style: const TextStyle(color: Colors.white38)),
        ]),
      );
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
