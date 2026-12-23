import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../main.dart';
import '../widgets/comp_tile.dart';
import '../gate/api.dart';
import '../gate/gate_main.dart';
import '../widgets/readings.dart';
import '../widgets/rooms.dart';
import '../panel.dart';
import '../labels.dart';
import 'devices_screen.dart';
import 'home_shell.dart';

class DeviceScreen extends StatelessWidget {
  final String deviceId;
  const DeviceScreen({super.key, required this.deviceId});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final d = app.devices[deviceId];
        if (d == null) {
          return Scaffold(appBar: AppBar(), body: const Center(child: Text('الجهاز اتشال')));
        }
        final relays = d.relays.where((c) => c.ctrl).length;
        return Scaffold(
          appBar: AppBar(title: Text(d.name), actions: [Padding(padding: const EdgeInsetsDirectional.only(end: 14), child: OnlineDot(online: d.online))]),
          body: ListView(padding: const EdgeInsets.symmetric(vertical: 12), children: [
            CompGrid(device: d),
            if (relays >= 2)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(children: [
                  Expanded(child: FilledButton.icon(onPressed: () => app.allRelays(d, true), icon: const Icon(Icons.power), label: const Text('تشغيل الكل'))),
                  const SizedBox(width: 8),
                  Expanded(child: OutlinedButton.icon(onPressed: () => app.allRelays(d, false), icon: const Icon(Icons.power_off), label: const Text('إطفاء الكل'))),
                ]),
              ),
            if (d.tag == 'gate')
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                child: FilledButton.icon(
                  icon: const Icon(Icons.admin_panel_settings),
                  label: const Text('إدارة البوابة: الكروت والأكواد والموبايلات والمستخدمين'),
                  onPressed: () async {
                    final g = await Gates.byBase(d.ip.isNotEmpty ? d.ip : 'doorkit.local', name: d.name, id: d.topic);
                    if (context.mounted) await openGate(context, g);
                  },
                ),
              ),
            ReadingsCard(device: d),
            _section('معلومات', [
              _info('النوع', d.kindLabel),
              if (d.chip.isNotEmpty) _info('البوردة', d.chip),
              if (d.fw.isNotEmpty) _info('السوفت', d.fw),
              if (d.ip.isNotEmpty) _info('IP', d.ip),
              _info(d.kind == DeviceKind.sabry ? 'Prefix' : 'Topic', d.topic),
              ListTile(
                dense: true,
                leading: const Icon(Icons.meeting_room_outlined),
                title: const Text('الغرفة'),
                trailing: Text(roomTitle(d.room), style: TextStyle(color: d.room.isEmpty ? Colors.white38 : kGreen)),
                onTap: () async {
                  final r = await pickRoom(context, d.room);
                  if (r != null) app.setDeviceRoom(d, r);
                },
              ),
              if (d.ip.isNotEmpty && d.kind != DeviceKind.z2m)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.open_in_browser),
                  title: const Text('افتح صفحة الجهاز'),
                  subtitle: const Text('من نفس واي فاي البيت. عشان الـ IP ميتغيرش لو الكهربا فصلت: الإعدادات ← الواي فاي ← IP ثابت.', style: TextStyle(fontSize: 11)),
                  onTap: () => launchUrl(Uri.parse('http://${d.ip}'), mode: LaunchMode.externalApplication),
                ),
            ]),
            _TopicsSection(device: d),
            if (d.kind == DeviceKind.sabry)
              _section('أسماء الريلايهات', [
                for (var i = 0; i < 4 && i < d.comps.length; i++)
                  ListTile(
                    dense: true,
                    title: Text(d.comps[i].name),
                    subtitle: Text('relay${i + 1}'),
                    trailing: const Icon(Icons.edit, size: 18),
                    onTap: () => _rename(context, d, i),
                  ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Text('الأسماء دي بتتحفظ في الأبلكيشن بس. الجهاز بيبعت حالته لما تتغير، فلو الحالة مش باينة دوس على أي ريلاي مرة.', style: TextStyle(color: Colors.white54, fontSize: 12)),
                ),
              ]),
            if (d.kind == DeviceKind.smartnode)
              _section('إعدادات الجهاز', [
                ListTile(
                  leading: const Icon(Icons.download),
                  title: const Text('اعرض الإعدادات الحالية'),
                  subtitle: const Text('المكونات والأوامر التلقائية اللي على الجهاز'),
                  onTap: () => _showConfig(context, d),
                ),
                ListTile(
                  leading: const Icon(Icons.design_services),
                  title: const Text('غيّر المشروع'),
                  subtitle: const Text('صمم المشروع الجديد في المصمم، ودوس "ابعت للجهاز"'),
                  onTap: () {
                    Navigator.of(context).pop();
                    HomeShell.shellKey.currentState?.goTo(3);
                  },
                ),
              ]),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                if (d.kind != DeviceKind.sabry) OutlinedButton.icon(onPressed: () => app.restart(d), icon: const Icon(Icons.restart_alt), label: const Text('إعادة تشغيل')),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: kRed),
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (c) => AlertDialog(
                        title: const Text('تشيل الجهاز؟'),
                        content: const Text('الجهاز هيتشال من الأبلكيشن. ولو اتصل بالسيرفر تاني، هيظهر لوحده.'),
                        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لأ')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('شيله'))],
                      ),
                    );
                    if (ok == true && context.mounted) {
                      app.removeDevice(d);
                      Navigator.of(context).pop();
                    }
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('شيل الجهاز'),
                ),
              ]),
            ),
          ]),
        );
      },
    );
  }

  Widget _section(String title, List<Widget> children) => Card(
        color: kCard,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: kLine)),
        margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 6), child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700))),
          ...children,
        ]),
      );

  Widget _info(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Row(children: [
          SizedBox(width: 80, child: Text(k, style: const TextStyle(color: Colors.white54))),
          Expanded(child: SelectableText(v, textDirection: TextDirection.ltr, textAlign: TextAlign.right)),
        ]),
      );

  Future<void> _rename(BuildContext context, Device d, int i) async {
    final ctl = TextEditingController(text: d.comps[i].name);
    final v = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('اسم relay${i + 1}'),
        content: TextField(controller: ctl, autofocus: true, maxLength: 30),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(c, ctl.text.trim()), child: const Text('حفظ'))],
      ),
    );
    if (v != null) app.renameSabryRelay(d, i, v);
  }

  void _showConfig(BuildContext context, Device d) {
    d.config = null;
    app.requestConfig(d);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (c) => ListenableBuilder(
        listenable: app,
        builder: (c, _) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(c).size.height * .7,
            child: d.config == null
                ? const Center(child: Text('بيجيب الإعدادات من الجهاز...'))
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: SelectableText(
                      const JsonEncoder.withIndent('  ').convert({'components': d.config!['components'], 'rules': d.config!['rules'], 'system': d.config!['system']}),
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// الأوامر (Topics) للجهاز: لو عايز تستخدم IoT MQTT Panel أو أي أبلكيشن تاني،
/// وزرار يحط مفاتيح الجهاز كلها في "لوحتي" مرة واحدة
class _TopicsSection extends StatelessWidget {
  final Device device;
  const _TopicsSection({required this.device});

  List<(String, String, String, String)> _rows() {
    final d = device, p = app.settings.prefix;
    final out = <(String, String, String, String)>[]; // اسم، pub، sub، id
    for (final c in d.comps) {
      final b = baseType(c.type);
      final ctl = c.ctrl || const ['relay', 'dimmer', 'buzzer', 'servo', 'ws2812', 'ir_tx'].contains(b);
      switch (d.kind) {
        case DeviceKind.smartnode:
          out.add((c.name, ctl ? '$p/${d.topic}/${c.id}/set' : '', '$p/${d.topic}/${c.id}/state', c.id));
        case DeviceKind.sabry:
          out.add((c.name, '${d.topic}/control/${c.id}', '${d.topic}/status/${c.id}', c.id));
        case DeviceKind.tasmota:
          out.add((c.name, ctl ? app.tasTopic(d, 0, c.id) : '', ctl ? app.tasTopic(d, 1, c.id) : app.tasTopic(d, 2, 'SENSOR'), c.id));
        default:
          break;
      }
    }
    if (d.relays.length > 1) {
      if (d.kind == DeviceKind.smartnode) out.add(('الكل', '$p/${d.topic}/all/set', '$p/${d.topic}/all/state', 'all'));
      if (d.kind == DeviceKind.sabry) out.add(('الكل', '${d.topic}/control/all', '${d.topic}/status/all', 'all'));
    }
    return out;
  }

  void _addToPanel(BuildContext context) {
    final d = device;
    final items = <PanelItem>[];
    var n = DateTime.now().millisecondsSinceEpoch;
    for (final r in _rows()) {
      if (r.$2.isEmpty) continue;
      final c = d.comp(r.$4);
      final b = c == null ? 'relay' : baseType(c.type);
      if (r.$4 != 'all' && b != 'relay') continue;
      final exists = app.panel.any((x) => x.pubTopic == r.$2);
      if (exists) continue;
      items.add(PanelItem(
        id: '${n++}',
        kind: 'switch',
        title: r.$1,
        pubTopic: r.$2,
        subTopic: r.$3,
        jsonKey: d.kind == DeviceKind.smartnode && r.$4 != 'all' ? 'state' : '',
        room: d.room,
        icon: r.$4 == 'all' ? 'all' : '',
      ));
    }
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('المفاتيح دي موجودة في لوحتك خلاص')));
      return;
    }
    for (final it in items) {
      app.savePanelItem(it);
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('اتضاف ${items.length} مفتاح في لوحتي${d.room.isEmpty ? '' : ' (${d.room})'}')));
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows();
    if (rows.isEmpty) return const SizedBox.shrink();
    final hasSwitch = rows.any((r) => r.$2.isNotEmpty && (r.$4 == 'all' || baseType(device.comp(r.$4)?.type ?? '') == 'relay'));
    Widget line(String label, String t) => ListTile(
          dense: true,
          title: Text(label, style: const TextStyle(fontSize: 11, color: Colors.white54)),
          subtitle: Text(t, textDirection: TextDirection.ltr, style: const TextStyle(fontFamily: 'monospace', fontSize: 12, color: Colors.white)),
          trailing: IconButton(
            icon: const Icon(Icons.copy, size: 18),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: t));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اتنسخ'), duration: Duration(seconds: 1)));
            },
          ),
        );
    return Card(
      color: kCard,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: kLine)),
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: ExpansionTile(
        shape: const Border(),
        leading: const Icon(Icons.list_alt),
        title: const Text('الأوامر (Topics)'),
        subtitle: const Text('لو عايز تتحكم فيه من IoT MQTT Panel أو أي أبلكيشن MQTT', style: TextStyle(fontSize: 12)),
        children: [
          if (hasSwitch)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: FilledButton.tonalIcon(onPressed: () => _addToPanel(context), icon: const Icon(Icons.dashboard_customize), label: const Text('حط مفاتيحه كلها في "لوحتي"')),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text(
              'السيرفر: ${app.settings.host}  ·  البورت: ${app.settings.port}${app.settings.tls ? ' (TLS)' : ''}\nالـ Client ID: أي اسم، بس مختلف في كل موبايل.'
              '${device.kind == DeviceKind.smartnode ? '\nالحالة بترجع JSON زي {"state":"ON"}: في IoT MQTT Panel علّم "Payload is JSON Data" واكتب \$.state (ما عدا "الكل": بترجع ON أو OFF عادي).' : ''}',
              style: const TextStyle(fontSize: 12, color: Colors.white60, height: 1.6),
            ),
          ),
          for (final r in rows) ...[
            Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), child: Text(r.$1, style: const TextStyle(fontWeight: FontWeight.w700))),
            if (r.$2.isNotEmpty) line('يبعت عليه (Topic) ← ON / OFF', r.$2),
            line('يقرا منه الحالة (Subscribe Topic)', r.$3),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
