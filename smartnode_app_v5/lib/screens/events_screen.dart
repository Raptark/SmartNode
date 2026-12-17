import 'package:flutter/material.dart';

import '../app_state.dart';
import '../labels.dart';
import '../main.dart';

class EventsScreen extends StatelessWidget {
  const EventsScreen({super.key});

  String _time(DateTime t) {
    final now = DateTime.now();
    final hm = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    if (t.year == now.year && t.month == now.month && t.day == now.day) return hm;
    return '${t.day}/${t.month} · $hm';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        if (app.events.isEmpty) {
          return const Center(child: Text('مفيش أحداث لسه 🔔', style: TextStyle(color: Colors.white54)));
        }
        return ListView.separated(
          padding: const EdgeInsets.all(12),
          itemCount: app.events.length,
          separatorBuilder: (_, __) => const Divider(height: 1, color: kLine),
          itemBuilder: (context, i) {
            final e = app.events[i];
            return ListTile(
              leading: Text(iconFor(e.type), style: const TextStyle(fontSize: 24)),
              title: Text('${e.comp}: ${eventText(e.type, e.ev)}', style: TextStyle(color: e.alarm ? kRed : null, fontWeight: e.alarm ? FontWeight.w700 : null)),
              subtitle: Text('${e.device} · ${_time(e.t)}'),
            );
          },
        );
      },
    );
  }
}
