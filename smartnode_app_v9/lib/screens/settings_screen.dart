import 'dart:math';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../main.dart';
import '../gate/gate_main.dart';
import '../share_code.dart';
import '../widgets/integrations_card.dart';
import '../widgets/share_ui.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController host, port, user, pass, prefix, flash;
  bool tls = true, notify = true, showPass = false;

  @override
  void initState() {
    super.initState();
    final s = app.settings;
    host = TextEditingController(text: s.host);
    port = TextEditingController(text: '${s.port}');
    user = TextEditingController(text: s.user);
    pass = TextEditingController(text: s.pass);
    prefix = TextEditingController(text: s.prefix);
    flash = TextEditingController(text: s.flashUrl);
    tls = s.tls;
    notify = s.notify;
  }

  void _reload() {
    final s = app.settings;
    setState(() {
      host.text = s.host;
      port.text = '${s.port}';
      user.text = s.user;
      pass.text = s.pass;
      prefix.text = s.prefix;
      tls = s.tls;
    });
  }

  Future<void> _save() async {
    final s = Settings()
      ..host = host.text.trim().replaceAll(RegExp(r'^(mqtts?|wss?|https?)://'), '').replaceAll(RegExp(r'[:/].*$'), '')
      ..port = int.tryParse(port.text.trim()) ?? (tls ? 8883 : 1883)
      ..tls = tls
      ..user = user.text.trim()
      ..pass = pass.text
      ..prefix = prefix.text.trim().isEmpty ? 'smarthome' : prefix.text.trim()
      ..flashUrl = flash.text.trim()
      ..notify = notify
      ..z2mBase = app.settings.z2mBase
      ..ntfyTopic = app.settings.ntfyTopic;
    host.text = s.host;
    await app.saveSettings(s);
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اتحفظ. بيتصل...')));
  }

  /// سيرفرات جاهزة: بيملا الخانات بدل ما اليوزر يدوّر
  void _preset(String k) {
    setState(() {
      switch (k) {
        case 'hq':
          host.text = '';
          port.text = '8883';
          tls = true;
        case 'pub':
          host.text = 'broker.hivemq.com';
          port.text = '1883';
          tls = false;
          user.text = '';
          pass.text = '';
        case 'emqx':
          host.text = 'broker.emqx.io';
          port.text = '1883';
          tls = false;
          user.text = '';
          pass.text = '';
        case 'home':
          host.text = '';
          port.text = '1883';
          tls = false;
      }
    });
    if ((k == 'pub' || k == 'emqx') && (prefix.text.trim().isEmpty || prefix.text.trim() == 'smarthome')) _rndPrefix();
    if (k == 'hq') {
      _info('HiveMQ Cloud (مجاني وخاص)', '1. افتح console.hivemq.cloud واعمل حساب (مجاني).\n2. Create Cluster ← اختار Serverless (Free).\n3. انسخ الـ Cluster URL (زي xxxx.s1.eu.hivemq.cloud) وحطه في خانة السيرفر.\n4. Access Management ← اعمل Username و Password وحطهم هنا.\n5. البورت 8883 و TLS شغال (اتظبطوا لوحدهم).\n6. اكتب نفس البيانات دي في صفحة كل جهاز (MQTT) وعلّم على TLS.', link: 'https://console.hivemq.cloud');
    } else if (k == 'home') {
      _info('سيرفر البيت', 'لو عندك Home Assistant أو Mosquitto على Raspberry أو كمبيوتر قديم:\n• السيرفر = IP الجهاز ده (زي 192.168.1.10) أو homeassistant.local\n• البورت 1883 من غير TLS\n• اليوزر والباسورد اللي عملتهم في Mosquitto\n\nملحوظة: ده بيشتغل وإنت في البيت بس، إلا لو عملت Tailscale أو Cloudflare Tunnel (شرحهم في صفحة السيرفر).');
    }
  }

  void _rndPrefix() {
    const a = 'abcdefghjkmnpqrstuvwxyz23456789';
    final r = Random.secure();
    final v = 'home-${List.generate(6, (_) => a[r.nextInt(a.length)]).join()}';
    setState(() => prefix.text = v);
    _info('الـ Prefix الجديد: $v', 'اكتب نفس الكلمة دي بالظبط في صفحة كل جهاز (الإعدادات ← MQTT ← Prefix)، وإلا الأبلكيشن مش هيشوفه.\n\nعلى السيرفر العام: أي حد يعرف الكلمة دي يقدر يتحكم في أجهزتك، فمتنشرهاش.');
  }

  void _info(String title, String text, {String? link}) {
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(text, style: const TextStyle(height: 1.6))),
        actions: [
          if (link != null) TextButton(onPressed: () => launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication), child: const Text('افتح الموقع')),
          FilledButton(onPressed: () => Navigator.pop(c), child: const Text('تمام')),
        ],
      ),
    );
  }

  Widget _help(String title, String text) => IconButton(
        icon: const Icon(Icons.help_outline, size: 20, color: Colors.white54),
        onPressed: () => _info(title, text),
      );

  Widget _serverGuide() => ExpansionTile(
        initiallyExpanded: app.settings.host.isEmpty,
        tilePadding: EdgeInsets.zero,
        leading: const Icon(Icons.lightbulb_outline, color: Colors.amber),
        title: const Text('مش عارف تختار سيرفر؟'),
        subtitle: const Text('اختار واحد وهو يملا الخانات', style: TextStyle(fontSize: 12)),
        children: [
          _choice('hq', '⭐ HiveMQ Cloud', 'مجاني وخاص بيك: بيوزر وباسورد ومشفّر. أنصح بيه للبيت.', 'الأحسن'),
          _choice('pub', 'HiveMQ العام (broker.hivemq.com)', 'شغال على طول من غير حساب. للتجربة: أي حد يعرف الـ Prefix بتاعك يقدر يتحكم. ده اللي في فيديوهات S.Garage.', 'للتجربة'),
          _choice('emqx', 'EMQX العام (broker.emqx.io)', 'زي اللي فوقه بالظبط، لو الأول واقع.', 'للتجربة'),
          _choice('home', 'سيرفر البيت', 'Home Assistant أو Mosquitto على Raspberry أو كمبيوتر قديم. أسرع وكله عندك.', 'متقدم'),
          const SizedBox(height: 8),
        ],
      );

  Widget _choice(String k, String title, String sub, String tag) => Card(
        color: kCard2,
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 6),
        child: ListTile(
          onTap: () => _preset(k),
          title: Row(children: [
            Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), color: k == 'hq' ? kGreen.withValues(alpha: 0.25) : Colors.white10),
              child: Text(tag, style: const TextStyle(fontSize: 11)),
            ),
          ]),
          subtitle: Text(sub, style: const TextStyle(fontSize: 12, height: 1.5)),
        ),
      );

  Future<void> _addSabry() async {
    final p = TextEditingController(), n = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('إضافة S.Garage'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('اكتب الـ Prefix بالظبط زي ما هو مكتوب في صفحة "MQTT Settings" بتاعة الجهاز. والجهاز لازم يكون متوصل بنفس السيرفر.', style: TextStyle(fontSize: 13, color: Colors.white60)),
          const SizedBox(height: 12),
          TextField(controller: p, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'Prefix', hintText: 'garage1')),
          const SizedBox(height: 10),
          TextField(controller: n, decoration: const InputDecoration(labelText: 'اسم الجهاز', hintText: 'الجراج')),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('إضافة'))],
      ),
    );
    if (ok == true) app.addSabry(p.text, n.text);
  }

  Widget _card(String title, List<Widget> children) => Card(
        color: kCard,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: kLine)),
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 10),
            ...children,
          ]),
        ),
      );

  Widget _field(TextEditingController c, String label, {String? hint, bool ltr = true, bool obscure = false, TextInputType? type, Widget? suffix}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          obscureText: obscure,
          keyboardType: type,
          textDirection: ltr ? TextDirection.ltr : null,
          decoration: InputDecoration(labelText: label, hintText: hint, suffixIcon: suffix),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => ListView(padding: const EdgeInsets.all(12), children: [
        _card('سيرفر MQTT', [
          const Text('لازم يبقى نفس السيرفر ونفس الـ Prefix اللي في صفحة البوردات.', style: TextStyle(color: Colors.white60, fontSize: 13)),
          _serverGuide(),
          const SizedBox(height: 6),
          _field(host, 'السيرفر (Broker address)', hint: 'xxxx.s1.eu.hivemq.cloud',
              suffix: _help('السيرفر', 'العنوان اللي كل الأجهزة والموبايلات بتتقابل عنده. الجهاز يبعت حالته، والموبايل يبعت الأوامر.\n\nثابت: بيتغير بس لو غيرت السيرفر كله، ولازم يبقى نفسه في الأبلكيشن وفي كل الأجهزة.')),
          Row(children: [
            Expanded(
                child: _field(port, 'Port', type: TextInputType.number,
                    suffix: _help('البورت', '1883 = عادي من غير تشفير (السيرفرات العامة وسيرفر البيت).\n8883 = مشفّر TLS (HiveMQ Cloud).\n\nثابت مع السيرفر، مش بتغيره لوحده.'))),
            const SizedBox(width: 10),
            Expanded(
                child: _field(prefix, 'Prefix', hint: 'smarthome',
                    suffix: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(icon: const Text('🎲'), tooltip: 'اسم عشوائي', onPressed: _rndPrefix),
                    ]))),
          ]),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              icon: const Icon(Icons.help_outline, size: 16),
              label: const Text('يعني إيه Prefix؟ وأغيره إمتى؟', style: TextStyle(fontSize: 12)),
              onPressed: () => _info('الـ Prefix', 'أول كلمة في كل أوامر أجهزتك، زي اسم البيت. الافتراضي smarthome.\n\n• لازم يبقى نفسه في الأبلكيشن وفي كل الأجهزة.\n• على السيرفر العام: غيره لكلمة محدش يخمنها (زرار 🎲)، لأن أي حد يعرفها يقدر يتحكم.\n• على HiveMQ Cloud أو سيرفر البيت: سيبه smarthome عادي، اليوزر والباسورد هما الحماية.\n• عندك بيتين أو محلين على نفس السيرفر؟ ادّي كل واحد Prefix مختلف.\n\n(ده نفس اللي S.Garage كاتب فيه اسمه في صفحة MQTT Settings.)'),
            ),
          ),
          _field(user, 'User', suffix: _help('اليوزر والباسورد', 'السيرفرات العامة: فاضيين.\nHiveMQ Cloud أو سيرفر البيت: اللي إنت عملتهم هناك، ونفسهم في صفحة كل جهاز.')),
          _field(pass, 'Password', obscure: !showPass, suffix: IconButton(icon: Icon(showPass ? Icons.visibility_off : Icons.visibility), onPressed: () => setState(() => showPass = !showPass))),
          const Text('💡 الـ Client ID بيتعمل لوحده ومختلف في كل موبايل، فمش محتاج تكتبه.', style: TextStyle(fontSize: 12, color: Colors.white54)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('اتصال مشفّر TLS'),
            value: tls,
            onChanged: (v) => setState(() {
              tls = v;
              if (port.text == '1883' && v) port.text = '8883';
              if (port.text == '8883' && !v) port.text = '1883';
            }),
          ),
          if (app.connected)
            const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('✅ متصل بالسيرفر', style: TextStyle(color: kGreen, fontSize: 13))),
          if (app.connMsg.isNotEmpty && !app.connected) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(app.connMsg, style: const TextStyle(color: kRed, fontSize: 13))),
          FilledButton(onPressed: _save, child: const Text('حفظ واتصال')),
        ]),
        const IntegrationsCards(),
        _card('🔐 البوابات (كروت وأكواد وموبايلات NFC)', [
          const Text('إدارة بوابة الباب: فتح الباب، والكروت، والأكواد، والموبايلات، والمستخدمين، وتليجرام، ومفتاح NFC للموبايل ده.', style: TextStyle(color: Colors.white60, fontSize: 13, height: 1.5)),
          const SizedBox(height: 10),
          FilledButton.icon(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GatesScreen())), icon: const Icon(Icons.door_front_door), label: const Text('البوابات')),
        ]),
        _card('شارك البيت مع أهلك', [
          const Text('بدل ما كل واحد يكتب بيانات السيرفر بإيده: اعرض الكود ده، وهو يمسحه من أبلكيشنه، أو يفتحه بكاميرا موبايله فيفتح أبلكيشن الويب متظبط.', style: TextStyle(color: Colors.white60, fontSize: 13, height: 1.5)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: app.settings.host.isEmpty
                    ? null
                    : () => showQrDialog(context,
                        title: 'كود البيت',
                        data: homeShareLink(app),
                        hint: 'من أبلكيشن الأندرويد: الإعدادات ← امسح كود. ومن أي موبايل: افتح الكاميرا ووجّهها على الكود.',
                        warning: '⚠️ الكود فيه باسورد السيرفر. ورّيه لأهل البيت بس.'),
                icon: const Icon(Icons.qr_code_2),
                label: const Text('اعرض الكود'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () async {
                  final v = await scanCode(context, title: 'امسح كود البيت');
                  if (v != null && context.mounted) {
                    await importShared(context, v);
                    _reload();
                  }
                },
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('امسح كود'),
              ),
            ),
          ]),
        ]),
        _card('الإشعارات', [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('نبّهني في الإنذارات'),
            subtitle: const Text('غاز، مياه، دخان، نار، أو كارت مرفوض'),
            value: notify,
            onChanged: (v) async {
              if (v) await app.notifier.requestPermission();
              setState(() => notify = v);
              await _save();
            },
          ),
          const Text('التنبيهات بتوصل طول ما الأبلكيشن مفتوح أو في الخلفية.', style: TextStyle(color: Colors.white54, fontSize: 12)),
        ]),
        _card('الأجهزة', [
          const Text('• SmartNode: بيظهر لوحده.\n• Tasmota: بيظهر لوحده، بشرط تكتب نفس السيرفر في Configuration ← MQTT في صفحة Tasmota.\n• S.Garage: ضيفه بإيدك من الزرار ده.', style: TextStyle(color: Colors.white70, height: 1.7)),
          const SizedBox(height: 10),
          OutlinedButton.icon(onPressed: _addSabry, icon: const Icon(Icons.add), label: const Text('إضافة جهاز S.Garage')),
        ]),
        _card('المصمم', [
          _field(flash, 'لينك صفحة الحرق', hint: 'https://username.github.io/smartnode/flash/'),
          const Text('اللينك ده بيظهر في المصمم عشان تحرق SmartNode من Chrome على الكمبيوتر.', style: TextStyle(color: Colors.white54, fontSize: 12)),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _save, child: const Text('حفظ')),
        ]),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: kRed),
          onPressed: app.clearEvents,
          icon: const Icon(Icons.delete_sweep_outlined),
          label: const Text('مسح سجل الأحداث'),
        ),
        const SizedBox(height: 24),
      ]),
    );
  }
}
