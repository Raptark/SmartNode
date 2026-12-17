import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:usb_serial/usb_serial.dart';

import '../app_state.dart';
import '../flash/esp_flasher.dart';
import '../flash/usb_link.dart';
import '../main.dart';

const kFirmwareBase = 'https://raptark.github.io/SmartNode/flash/firmware/';

class FwChoice {
  final String id, name, desc;
  final String? bin8266, bin32;
  final bool takesConfig;
  const FwChoice(this.id, this.name, this.desc, {this.bin8266, this.bin32, this.takesConfig = false});
}

const kFirmwares = <FwChoice>[
  FwChoice('smartnode', 'SmartNode', 'السوفت الواحد لكل مشاريع المصمم', bin8266: 'smartnode-esp8266.bin', bin32: 'smartnode-esp32.bin', takesConfig: true),
  FwChoice('esp01', 'SmartNode لـ ESP-01', 'لموديول ESP-01 الصغير (1 ميجا)', bin8266: 'smartnode-esp01.bin', takesConfig: true),
  FwChoice('gate', 'البوابة DoorKit', 'القارئ جنب البوردة', bin8266: 'gate.bin'),
  FwChoice('gate_cable', 'البوابة (كابل طويل)', 'القارئ بعيد بكابل شبكة', bin8266: 'gate-cable.bin'),
  FwChoice('gate_reader', 'القارئ البعيد', 'D1 mini بيكلم البوابة لاسلكي', bin8266: 'gate-reader.bin'),
];

/// احرق البوردة من الموبايل بكابل OTG، وابعتلها المشروع والواي فاي والسيرفر
class FlashScreen extends StatefulWidget {
  /// من المصمم: {bin, cfg, title, board}
  final Map<String, dynamic>? request;
  const FlashScreen({super.key, this.request});

  @override
  State<FlashScreen> createState() => _FlashScreenState();
}

class _FlashScreenState extends State<FlashScreen> {
  List<UsbDevice> _devices = [];
  UsbDevice? _dev;
  late FwChoice _fw;
  bool _configOnly = false;
  final _ssid = TextEditingController(), _wpass = TextEditingController();
  bool _busy = false;
  double _progress = 0;
  final List<String> _log = [];
  String? _done, _error;

  Map<String, dynamic>? get _cfg => widget.request?['cfg'] as Map<String, dynamic>?;

  @override
  void initState() {
    super.initState();
    final bin = '${widget.request?['bin'] ?? 'auto'}';
    _fw = kFirmwares.firstWhere(
        (f) => bin == 'auto' ? f.id == (widget.request?['esp01'] == true ? 'esp01' : 'smartnode') : (f.bin8266 == bin || f.bin32 == bin),
        orElse: () => kFirmwares.first);
    SharedPreferences.getInstance().then((p) {
      _ssid.text = p.getString('flash_ssid') ?? '';
      _wpass.text = p.getString('flash_wpass') ?? '';
    });
    _scan();
    if (Platform.isAndroid) UsbSerial.usbEventStream?.listen((_) => _scan(), onError: (_) {});
  }

  Future<void> _scan() async {
    try {
      final l = await UsbSerial.listDevices();
      if (!mounted) return;
      setState(() {
        _devices = l;
        if (_dev == null || !l.any((d) => d.deviceId == _dev!.deviceId)) _dev = l.isNotEmpty ? l.first : null;
      });
    } catch (_) {}
  }

  void _add(String s) => setState(() => _log.add(s));

  Future<Uint8List> _download(String bin) async {
    final dir = await getApplicationSupportDirectory();
    final f = File('${dir.path}/fw_$bin');
    try {
      _add('بننزّل $bin ...');
      final r = await http.get(Uri.parse('$kFirmwareBase$bin')).timeout(const Duration(seconds: 60));
      if (r.statusCode != 200 || r.bodyBytes.length < 100000) throw Exception('HTTP ${r.statusCode}');
      await f.writeAsBytes(r.bodyBytes);
      _add('اتنزّل (${(r.bodyBytes.length / 1024).round()} KB)');
      return r.bodyBytes;
    } catch (e) {
      if (await f.exists()) {
        _add('مفيش نت، هنستخدم النسخة اللي اتنزّلت قبل كده');
        return f.readAsBytes();
      }
      throw FlashError('مقدرناش ننزّل السوفت. اتأكد من النت أول مرة.');
    }
  }

  /// إعدادات المشروع + الواي فاي + سيرفر الأبلكيشن
  String _fullConfig() {
    final c = jsonDecode(jsonEncode(_cfg ?? {})) as Map<String, dynamic>;
    c['name'] = '${widget.request?['project'] ?? 'smartnode'}-node';
    if (_ssid.text.trim().isNotEmpty) {
      c['wifi'] = {'ssid': _ssid.text.trim(), 'pass': _wpass.text, 'ip': '', 'gateway': '', 'subnet': '255.255.255.0', 'dns': '8.8.8.8'};
    }
    final s = app.settings;
    if (s.host.isNotEmpty) {
      c['mqtt'] = {'host': s.host, 'port': s.port, 'user': s.user, 'pass': s.pass, 'prefix': s.prefix, 'tls': s.tls};
    }
    return jsonEncode(c);
  }

  Future<void> _go() async {
    if (_dev == null) return;
    final p = await SharedPreferences.getInstance();
    await p.setString('flash_ssid', _ssid.text.trim());
    await p.setString('flash_wpass', _wpass.text);
    setState(() {
      _busy = true;
      _progress = 0;
      _log.clear();
      _done = null;
      _error = null;
    });
    UsbPort? port;
    EspFlasher? f;
    try {
      port = await _dev!.create();
      if (port == null || !await port.open()) throw FlashError('مقدرناش نفتح الكابل. وافق على إذن USB لما يظهر، وجرّب تاني.');
      f = EspFlasher(UsbLink(port), _add);
      await f.start();
      if (!_configOnly) {
        await f.connect();
        final bin = f.chip == EspChip.esp32 ? _fw.bin32 : _fw.bin8266;
        if (bin == null) {
          throw FlashError('${_fw.name} محتاج ${f.chip == EspChip.esp32 ? 'ESP8266' : 'ESP32'}، والبوردة دي ${f.chip == EspChip.esp32 ? 'ESP32' : 'ESP8266'}.');
        }
        final img = await _download(bin);
        await f.flash(img, progress: (v) => setState(() => _progress = v));
      }
      if (_fw.takesConfig && (_cfg != null || _ssid.text.trim().isNotEmpty)) {
        await f.sendConfig(_fullConfig());
        _done = _cfg != null
            ? 'البوردة اتحرقت واتظبطت بالمشروع. خلال دقيقة هتظهر في "أجهزتي" لوحدها.'
            : 'البوردة اتحرقت واتصلت بالواي فاي. اختار مشروعها من المصمم وابعته للجهاز.';
      } else {
        await f.hardReset();
        _done = _fw.takesConfig
            ? 'اتحرقت. اتصل من الموبايل بشبكة smartnode-xxxx وكمّل الإعداد.'
            : 'اتحرقت. اتصل من الموبايل بشبكة البوابة (DoorKit) وكمّل الإعداد من صفحتها.';
      }
    } on FlashError catch (e) {
      _error = e.msg;
    } catch (e) {
      _error = 'حصلت مشكلة: $e';
    } finally {
      await f?.close();
      await port?.close();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.request?['title'] as String?;
    return Scaffold(
      appBar: AppBar(title: const Text('احرق من الموبايل')),
      body: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 30), children: [
        if (title != null)
          Card(
            child: ListTile(
              leading: const Icon(Icons.design_services, color: kGreen),
              title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text(_cfg != null ? 'المشروع والواي فاي والسيرفر هيتبعتوا للبوردة بعد الحرق' : _fw.name),
            ),
          ),
        _step(1, 'وصّل البوردة', [
          const Text('بكابل OTG (USB-C أو Micro) من الموبايل لبوردة ESP. لازم الكابل يكون داتا مش شحن بس.', style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 8),
          if (_devices.isEmpty)
            Row(children: [
              const Icon(Icons.usb_off, color: Colors.white38),
              const SizedBox(width: 8),
              const Expanded(child: Text('مفيش بوردة متوصلة', style: TextStyle(color: Colors.white54))),
              TextButton(onPressed: _scan, child: const Text('دوّر تاني')),
            ])
          else
            for (final d in _devices)
              RadioListTile<int>(
                contentPadding: EdgeInsets.zero,
                value: d.deviceId ?? 0,
                groupValue: _dev?.deviceId,
                onChanged: _busy ? null : (_) => setState(() => _dev = d),
                title: Text(d.productName ?? d.manufacturerName ?? 'USB Serial', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${_chipName(d)}  ·  ${d.vid?.toRadixString(16)}:${d.pid?.toRadixString(16)}', textDirection: TextDirection.ltr),
              ),
        ]),
        _step(2, 'السوفت', [
          for (final fw in kFirmwares)
            RadioListTile<String>(
              contentPadding: EdgeInsets.zero,
              value: fw.id,
              groupValue: _fw.id,
              onChanged: _busy ? null : (_) => setState(() => _fw = fw),
              title: Text(fw.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(fw.desc),
            ),
          if (_fw.takesConfig)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _configOnly,
              onChanged: _busy ? null : (v) => setState(() => _configOnly = v),
              title: const Text('البوردة عليها SmartNode بالفعل'),
              subtitle: const Text('ابعت الإعدادات بس من غير حرق'),
            ),
        ]),
        if (_fw.takesConfig)
          _step(3, 'الواي فاي', [
            const Text('البوردة هتتصل بالشبكة دي وبسيرفر الأبلكيشن لوحدها، من غير ما تتصل بنقطة الواي فاي بتاعتها.', style: TextStyle(color: Colors.white70)),
            const SizedBox(height: 8),
            TextField(controller: _ssid, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'اسم شبكة البيت (2.4GHz)')),
            const SizedBox(height: 8),
            TextField(controller: _wpass, obscureText: true, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'باسورد الواي فاي')),
            const SizedBox(height: 6),
            Text(app.settings.host.isEmpty ? 'سيرفر MQTT: مش متظبط في الأبلكيشن، هتظبطه من صفحة الجهاز بعدين.' : 'سيرفر MQTT: ${app.settings.host} (من إعدادات الأبلكيشن)',
                style: const TextStyle(fontSize: 12.5, color: Colors.white54)),
          ]),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: _busy || _dev == null ? null : _go,
          icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white)) : const Icon(Icons.bolt),
          label: Text(_busy ? 'شغال... ماتشيلش الكابل' : (_configOnly ? 'ابعت الإعدادات' : 'احرق ${_fw.name}')),
        ),
        if (_busy || _progress > 0) ...[
          const SizedBox(height: 12),
          ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: _progress == 0 && _busy ? null : _progress, minHeight: 10)),
          const SizedBox(height: 4),
          Text('${(_progress * 100).round()}%', textAlign: TextAlign.center),
        ],
        if (_done != null) _banner(kGreen, Icons.check_circle, _done!),
        if (_error != null) _banner(kRed, Icons.error, _error!),
        if (_log.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: const Color(0x55000000), borderRadius: BorderRadius.circular(12)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final l in _log) Text('• $l', style: const TextStyle(fontSize: 12.5, color: Colors.white70))]),
          ),
        const SizedBox(height: 12),
        const ExpansionTile(
          title: Text('مش شغال؟'),
          childrenPadding: EdgeInsets.fromLTRB(12, 0, 12, 12),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('• الموبايل لازم يدعم OTG. بعض الموبايلات محتاجة تفعّله من الإعدادات.'),
            Text('• جرّب كابل تاني: كابلات كتير بتشحن بس ومفيهاش داتا.'),
            Text('• لو "مقدرناش نوصل للبوردة": دوس على زرار BOOT أو FLASH في البوردة واستمر دايس وانت بتضغط احرق، وسيبه بعد ما يبدأ.'),
            Text('• بوردات ESP32-S2 و S3 و C3 لسه مش مدعومة من الموبايل، احرقها من الكمبيوتر.'),
            Text('• من الكمبيوتر: صفحة الحرق raptark.github.io/SmartNode/flash على Chrome.'),
          ],
        ),
      ]),
    );
  }

  static String _chipName(UsbDevice d) => switch (d.vid) {
        0x1a86 => 'CH340',
        0x10c4 => 'CP210x',
        0x0403 => 'FTDI',
        0x303a => 'Espressif USB',
        _ => 'USB',
      };

  Widget _step(int n, String t, List<Widget> children) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              CircleAvatar(radius: 14, backgroundColor: kGreen.withValues(alpha: .3), child: Text('$n', style: const TextStyle(fontWeight: FontWeight.w800))),
              const SizedBox(width: 10),
              Text(t, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ]),
            const SizedBox(height: 8),
            ...children,
          ]),
        ),
      );

  Widget _banner(Color c, IconData i, String t) => Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: c.withValues(alpha: .15), borderRadius: BorderRadius.circular(14), border: Border.all(color: c.withValues(alpha: .5))),
        child: Row(children: [Icon(i, color: c), const SizedBox(width: 10), Expanded(child: Text(t))]),
      );
}
