import 'dart:convert';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../main.dart';
import '../widgets/comp_tile.dart';
import '../gate/api.dart';
import '../gate/gate_main.dart';
import '../widgets/readings.dart';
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
            ]),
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
