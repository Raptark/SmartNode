import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../hub/catalog.dart';
import '../hub/hub_state.dart';
import '../main.dart';
import 'web_app_screen.dart';

const kInstallCmd = 'curl -fsSL https://raptark.github.io/SmartNode/downloads/install.sh | sudo bash';
const kServerGuide = 'https://raptark.github.io/SmartNode/server/';

/// فتح أبلكيشن من السيرفر: جوه بيتي، أو في المتصفح لو HTTPS بشهادة محلية
Future<void> openServerApp(BuildContext context, ServerApp a) async {
  final url = hub.urlOf(a);
  if (a.https) {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    return;
  }
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => WebAppScreen(title: a.name, url: url, androidPkg: a.androidPkg)));
}

/// تبويب "سيرفري": يلاقي سيرفر البيت ويعرض كل الأبلكيشنات اللي عليه ويفتحها
class ServerScreen extends StatefulWidget {
  const ServerScreen({super.key});
  @override
  State<ServerScreen> createState() => _ServerScreenState();
}

class _ServerScreenState extends State<ServerScreen> with AutomaticKeepAliveClientMixin {
  final _host = TextEditingController();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _host.text = hub.serverHost;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListenableBuilder(
      listenable: hub,
      builder: (context, _) {
        final has = hub.serverHost.isNotEmpty;
        final upCount = hub.svcUp.values.where((v) => v).length;
        return RefreshIndicator(
          onRefresh: hub.checkServer,
          child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 30), children: [
            _hostCard(context, has),
            if (!has || upCount == 0) _noServerCard(context),
            if (has && upCount > 0) ...[
              if (hub.svcUp['ha'] == true) _haBanner(context),
              for (final g in kServerGroups.entries) _group(context, g.key, g.value),
              _mqttCard(context),
            ],
          ]),
        );
      },
    );
  }

  Widget _hostCard(BuildContext context, bool has) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const Text('🖥️', style: TextStyle(fontSize: 26)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('سيرفر البيت', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  Text(hub.scanMsg.isNotEmpty ? hub.scanMsg : (has ? hub.serverHost : 'لسه مالقيناش سيرفر'),
                      style: const TextStyle(color: Colors.white60, fontSize: 13)),
                ]),
              ),
              if (hub.scanning) const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4)),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _host,
                  textDirection: TextDirection.ltr,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(labelText: 'IP السيرفر', hintText: '192.168.1.10'),
                  onSubmitted: (v) => hub.setServer(v),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(onPressed: () => hub.setServer(_host.text), child: const Text('حفظ')),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(
                onPressed: hub.scanning
                    ? null
                    : () async {
                        final ip = await hub.findServer();
                        if (ip != null) _host.text = ip;
                      },
                icon: const Icon(Icons.radar),
                label: const Text('دوّر لوحدك'),
              ),
              if (has) OutlinedButton.icon(onPressed: hub.checkServer, icon: const Icon(Icons.refresh), label: const Text('اتأكد من الأبلكيشنات')),
            ]),
          ]),
        ),
      );

  Widget _noServerCard(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('معندكش سيرفر لسه؟', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            const Text(
                'جهاز صغير في البيت (Mini PC أو Raspberry Pi) عليه Home Assistant والكاميرات و Zigbee وأبلكيشنات الصور والأفلام والباسوردات. '
                'أجهزة SmartNode بتشتغل من غيره عادي، ده للي عايز بيت ذكي كامل.',
                style: TextStyle(color: Colors.white70)),
            const SizedBox(height: 6),
            const _DeviceChoice(),
            const SizedBox(height: 10),
            const Text('على الجهاز، اكتب الأمر ده بس:', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: const Color(0x66000000), borderRadius: BorderRadius.circular(12), border: Border.all(color: kLine)),
              child: const SelectableText(kInstallCmd, textDirection: TextDirection.ltr, style: TextStyle(fontFamily: 'monospace', fontSize: 12.5)),
            ),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton.icon(
                onPressed: () {
                  Clipboard.setData(const ClipboardData(text: kInstallCmd));
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اتنسخ الأمر')));
                },
                icon: const Icon(Icons.copy),
                label: const Text('انسخ الأمر'),
              ),
              OutlinedButton.icon(
                  onPressed: () => Share.share('سيرفر البيت الذكي:\n$kInstallCmd\n\nالشرح: $kServerGuide'),
                  icon: const Icon(Icons.share),
                  label: const Text('ابعته لنفسك')),
              OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WebAppScreen(title: 'سيرفر البيت الكامل', url: kServerGuide))),
                  icon: const Icon(Icons.menu_book),
                  label: const Text('الشرح خطوة بخطوة')),
            ]),
          ]),
        ),
      );

  Widget _haBanner(BuildContext context) {
    final a = serverApp('ha')!;
    return Card(
      color: const Color(0x2241BDF5),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: const Text('🏠', style: TextStyle(fontSize: 30)),
        title: const Text('Home Assistant', style: TextStyle(fontWeight: FontWeight.w800)),
        subtitle: const Text('لوحات البيت كله، جوه بيتي'),
        trailing: const Icon(Icons.chevron_left),
        onTap: () => openServerApp(context, a),
      ),
    );
  }

  Widget _group(BuildContext context, String g, String title) {
    final apps = kServerApps.where((a) => a.group == g && a.id != 'ha').toList();
    if (apps.isEmpty) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
          child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white70)),
        ),
        GridView.count(
          crossAxisCount: MediaQuery.of(context).size.width > 600 ? 4 : 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.55,
          children: [for (final a in apps) _tile(context, a)],
        ),
      ]),
    );
  }

  Widget _tile(BuildContext context, ServerApp a) {
    final up = hub.svcUp[a.id];
    return Material(
      color: kCard,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => up == false ? _details(context, a) : openServerApp(context, a),
        onLongPress: () => _details(context, a),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: kLine)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(a.emoji, style: const TextStyle(fontSize: 24)),
              const Spacer(),
              Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: up == true ? kGreen : (up == false ? Colors.white24 : Colors.amber))),
            ]),
            const Spacer(),
            Text(a.name, style: const TextStyle(fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(up == false ? 'مش شغال' : a.desc, style: const TextStyle(fontSize: 12, color: Colors.white60), maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
      ),
    );
  }

  void _details(BuildContext context, ServerApp a) {
    final up = hub.svcUp[a.id] == true;
    showModalBottomSheet(
      context: context,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${a.emoji}  ${a.name}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(a.desc, style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 6),
            Text(hub.urlOf(a), textDirection: TextDirection.ltr, style: const TextStyle(color: Colors.white38, fontSize: 12.5)),
            if (!up) ...[
              const SizedBox(height: 10),
              const Text('مش شغال على السيرفر. يا إما ماختارتوش وقت التركيب، يا إما واقف. شغّل install.sh تاني واختاره.',
                  style: TextStyle(color: Colors.amber)),
            ],
            if (a.tip != null) ...[const SizedBox(height: 10), Text('💡 ${a.tip}')],
            const SizedBox(height: 14),
            FilledButton.icon(
                onPressed: () {
                  Navigator.pop(c);
                  openServerApp(context, a);
                },
                icon: const Icon(Icons.open_in_new),
                label: const Text('افتح')),
            if (a.androidPkg != null) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                  onPressed: () => launchUrl(Uri.parse('https://play.google.com/store/apps/details?id=${a.androidPkg}'), mode: LaunchMode.externalApplication),
                  icon: const Icon(Icons.shop),
                  label: const Text('الأبلكيشن الرسمي على الموبايل')),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _mqttCard(BuildContext context) => Card(
        margin: const EdgeInsets.only(top: 14),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          leading: const Icon(Icons.link, color: kGreen),
          title: const Text('اربط بيتي بسيرفر MQTT ده', style: TextStyle(fontWeight: FontWeight.w700)),
          subtitle: const Text('عشان الأجهزة تشتغل من غير النت جوه البيت. اليوزر والباسورد اتطبعوا في آخر التركيب.'),
          onTap: () => _mqttDialog(context),
        ),
      );

  Future<void> _mqttDialog(BuildContext context) async {
    final u = TextEditingController(text: 'smarthome'), p = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('سيرفر MQTT اللي في البيت'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${hub.serverHost} : 1883', textDirection: TextDirection.ltr),
          const SizedBox(height: 10),
          TextField(controller: u, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'اليوزر (MQTT_USER)')),
          const SizedBox(height: 8),
          TextField(controller: p, obscureText: true, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'الباسورد (MQTT_PASSWORD)')),
          const SizedBox(height: 8),
          const Text('من بره البيت الاتصال ده مش هيشتغل إلا مع Tailscale، أو لو السيرفر متربط بسيرفر على النت.',
              style: TextStyle(fontSize: 12.5, color: Colors.white60)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('اربط')),
        ],
      ),
    );
    if (ok == true) {
      await hub.useServerMqtt(u.text.trim(), p.text);
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اتحفظ، وبيتصل بسيرفر البيت')));
    }
  }
}


/// أنهي جهاز ينفع سيرفر: الجديد، أو القديم اللي في البيت
class _DeviceChoice extends StatelessWidget {
  const _DeviceChoice();

  static const _devices = [
    ('🖥️', 'Mini PC جديد', 'كل حاجة، ومعاها الكاميرات والصور. حوالي 10 وات بس'),
    ('💻', 'لابتوب قديم', 'على قد الرام. الأحسن في القديم: البطارية UPS لما الكهربا تقطع'),
    ('🗄️', 'كمبيوتر ديسكتوب قديم', 'على قد الرام. بيسحب 40 لـ 80 وات وهو شغال 24 ساعة'),
    ('🍓', 'Raspberry Pi 5', 'الأساسي و Zigbee والأبلكيشنات الخفيفة'),
    ('🍓', 'Raspberry Pi 4 (4 جيجا وأكتر)', 'الأساسي و Zigbee'),
    ('⛔', 'Pi 3 أو أقدم، أو جهاز 32-bit', 'مش أنصح بيه'),
  ];
  static const _ram = [
    ('أقل من 4 جيجا', 'الأساسي: Home Assistant، سيرفر MQTT، Zigbee'),
    ('4 لـ 8 جيجا', 'الأساسي + أغلب الأبلكيشنات اليومية'),
    ('8 جيجا وأكتر', 'كله، ومعاه الكاميرات والصور'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: const Color(0x11FFFFFF), borderRadius: BorderRadius.circular(14), border: Border.all(color: kLine)),
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        leading: const Icon(Icons.devices, color: kGreen),
        title: const Text('أنهي جهاز؟ ينفع جهاز قديم عندك', style: TextStyle(fontWeight: FontWeight.w800)),
        subtitle: const Text('مش لازم تشتري جديد', style: TextStyle(fontSize: 12.5, color: Colors.white60)),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final d in _devices)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(d.$1, style: const TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(d.$2, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(d.$3, style: const TextStyle(fontSize: 12.5, color: Colors.white60)),
                ])),
              ]),
            ),
          const Divider(height: 20),
          const Text('الرام بتحدد إيه اللي يشتغل:', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          for (final r in _ram)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 110, child: Text(r.$1, style: const TextStyle(color: kGreen, fontWeight: FontWeight.w700, fontSize: 13))),
                Expanded(child: Text(r.$2, style: const TextStyle(fontSize: 13))),
              ]),
            ),
          const Divider(height: 20),
          const Text('• التسطيب بيمسح الهارد: انقل ملفاتك المهمة الأول.', style: TextStyle(fontSize: 13)),
          const Text('• SSD بدل الهارد العادي بيفرق جدًا، وعلى Raspberry بدل كارت الميموري.', style: TextStyle(fontSize: 13)),
          const Text('• وصّله بكابل نت، وفي الـ BIOS خلي "Restore on AC Power Loss" على Power On.', style: TextStyle(fontSize: 13)),
          const Text('• السكريبت بيشوف الجهاز لوحده، ويقترح تشغّل إيه، ولو لابتوب بيخلّي قفل الغطا مايوقفوش.', style: TextStyle(fontSize: 13)),
        ],
      ),
    );
  }
}
