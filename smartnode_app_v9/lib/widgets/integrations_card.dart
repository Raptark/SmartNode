import 'dart:math';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../main.dart';

/// الإعدادات: أجهزة من مشاريع مفتوحة تانية + إشعارات ntfy + Home Assistant
class IntegrationsCards extends StatefulWidget {
  const IntegrationsCards({super.key});
  @override
  State<IntegrationsCards> createState() => _IntegrationsCardsState();
}

class _IntegrationsCardsState extends State<IntegrationsCards> {
  late final z2m = TextEditingController(text: app.settings.z2mBase);
  late final ntfy = TextEditingController(text: app.settings.ntfyTopic);

  Widget _card(String title, List<Widget> children) => Card(
        color: kCard,
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: kLine)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 8),
            ...children,
          ]),
        ),
      );

  static const _muted = TextStyle(color: Colors.white60, fontSize: 13, height: 1.5);

  Future<void> _add(String kind) async {
    final t = TextEditingController(text: kind == 'wled' ? 'wled/' : 'obk');
    final n = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(kind == 'wled' ? 'إضافة WLED' : 'إضافة جهاز OpenBeken'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(
              kind == 'wled'
                  ? 'من صفحة WLED: Config ← Sync Interfaces ← MQTT. فعّل MQTT واكتب نفس السيرفر، وانسخ "Device Topic" هنا.'
                  : 'من صفحة OpenBeken: Config ← MQTT. اكتب نفس السيرفر، وانسخ "Client Topic" هنا.',
              style: _muted),
          const SizedBox(height: 10),
          TextField(controller: t, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'التوبيك')),
          const SizedBox(height: 8),
          TextField(controller: n, decoration: const InputDecoration(labelText: 'الاسم (اختياري)')),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('ضيف'))],
      ),
    );
    if (ok == true) {
      app.addExtra(kind, t.text, n.text);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اتضاف. هيظهر في الأجهزة أول ما يبعت حالته')));
    }
  }

  Future<void> _saveSettings() async {
    final s = app.settings;
    s.z2mBase = z2m.text.trim().replaceAll(RegExp(r'/+$'), '');
    s.ntfyTopic = ntfy.text.trim();
    await app.saveSettings(s);
  }

  /// يبعت توبيك ntfy لكل أجهزة SmartNode والبوابات عشان تبعت الإنذارات عليه
  void _pushNtfy() {
    var n = 0;
    for (final d in app.devices.values) {
      if (d.kind != DeviceKind.smartnode) continue;
      app.publish('${app.settings.prefix}/${d.topic}/cmd', 'NTFY ${ntfy.text.trim().isEmpty ? 'OFF' : ntfy.text.trim()}');
      n++;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(n == 0 ? 'مفيش أجهزة SmartNode متصلة دلوقتي' : 'اتبعت لـ $n جهاز')));
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _card('🔌 أجهزة من مشاريع تانية', [
        const Text('أي جهاز من دول على نفس سيرفر MQTT بيظهر في "الأجهزة" وتتحكم فيه زي أجهزتنا:', style: _muted),
        const SizedBox(height: 6),
        const Text('• WLED: شرايط الليد بالتأثيرات (بيظهر لوحده لو التوبيك بيبدأ بـ wled/)\n• OpenBeken: أجهزة Tuya الرخيصة بعد تغيير السوفت (بيظهر لوحده لو الاسم بيبدأ بـ obk)\n• Zigbee2MQTT: حساسات ومفاتيح ولمبات Zigbee (بتظهر كلها لوحدها)\n• Tasmota: بيظهر لوحده من قبل كده', style: TextStyle(height: 1.7, fontSize: 13)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: () => _add('wled'), child: const Text('+ WLED'))),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton(onPressed: () => _add('obk'), child: const Text('+ OpenBeken'))),
        ]),
        const SizedBox(height: 10),
        TextField(controller: z2m, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'توبيك Zigbee2MQTT (فاضي = مقفول)', hintText: 'zigbee2mqtt')),
        const SizedBox(height: 8),
        FilledButton(onPressed: _saveSettings, child: const Text('حفظ')),
      ]),
      _card('🔔 إشعارات وهو مقفول (ntfy)', [
        const Text('الأجهزة بتبعت الإنذارات (غاز، تسريب، دخان، كارت مرفوض...) لتطبيق ntfy المجاني، فتوصلك حتى لو أبلكيشن بيتي مقفول والموبايل نايم.', style: _muted),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: TextField(controller: ntfy, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'اسم القناة (Topic)'))),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'اسم عشوائي',
            icon: const Icon(Icons.casino),
            onPressed: () => setState(() => ntfy.text = 'sn-${List.generate(10, (_) => 'abcdefghjkmnpqrstuvwxyz23456789'[Random.secure().nextInt(31)]).join()}'),
          ),
        ]),
        const SizedBox(height: 6),
        const Text('اختار اسم صعب محدش يخمّنه، لأن أي حد يعرف الاسم يقدر يشوف الإشعارات.', style: TextStyle(color: Colors.amber, fontSize: 12)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton.icon(
            onPressed: () async {
              await _saveSettings();
              _pushNtfy();
            },
            icon: const Icon(Icons.send),
            label: const Text('ابعته لكل الأجهزة'),
          ),
          OutlinedButton.icon(
            onPressed: ntfy.text.trim().isEmpty ? null : () => launchUrl(Uri.parse('https://ntfy.sh/${ntfy.text.trim()}'), mode: LaunchMode.externalApplication),
            icon: const Icon(Icons.notifications_active),
            label: const Text('اشترك من تطبيق ntfy'),
          ),
          TextButton(
            onPressed: () => launchUrl(Uri.parse('https://play.google.com/store/apps/details?id=io.heckel.ntfy'), mode: LaunchMode.externalApplication),
            child: const Text('نزّل تطبيق ntfy'),
          ),
        ]),
      ]),
      _card('🏠 Home Assistant', [
        const Text('كل أجهزة SmartNode والبوابات بتظهر في Home Assistant لوحدها (MQTT Discovery):', style: _muted),
        const SizedBox(height: 6),
        const Text('1) في Home Assistant: الإعدادات ← الأجهزة والخدمات ← أضف MQTT، واكتب نفس السيرفر واليوزر والباسورد.\n2) الأجهزة هتظهر باسمها: الريلايهات مفاتيح، والحساسات قراءات، والليد أنوار، والبوابة زرار "افتح الباب".\n3) لو جهاز ماظهرش، دوس الزرار اللي تحت.', style: TextStyle(height: 1.7, fontSize: 13)),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () {
            var n = 0;
            for (final d in app.devices.values) {
              if (d.kind == DeviceKind.smartnode) {
                app.publish('${app.settings.prefix}/${d.topic}/cmd', 'HA');
                n++;
              }
            }
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(n == 0 ? 'مفيش أجهزة SmartNode متصلة' : 'اتبعت لـ $n جهاز')));
          },
          icon: const Icon(Icons.refresh),
          label: const Text('خلّي كل الأجهزة تعلن نفسها تاني'),
        ),
      ]),
    ]);
  }
}
