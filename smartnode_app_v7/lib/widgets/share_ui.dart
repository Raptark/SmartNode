import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../app_state.dart';
import '../main.dart';
import '../share_code.dart';

/// يعرض كود QR، ومعاه زرار يبعت نفس الكود كرسالة (واتساب مثلاً)
Future<void> showQrDialog(BuildContext context, {required String title, required String data, required String hint, String? warning}) {
  final fits = data.length <= 2200;
  return showDialog(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (fits)
            Container(
              color: Colors.white,
              padding: const EdgeInsets.all(10),
              child: SizedBox(width: 240, height: 240, child: QrImageView(data: data, version: QrVersions.auto, backgroundColor: Colors.white)),
            )
          else
            const Text('الكود كبير على الـ QR. ابعته كرسالة من الزرار اللي تحت.', style: TextStyle(color: Colors.amber)),
          const SizedBox(height: 12),
          Text(hint, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, height: 1.5)),
          if (warning != null) ...[
            const SizedBox(height: 8),
            Text(warning, textAlign: TextAlign.center, style: const TextStyle(color: Colors.amber, fontSize: 12, height: 1.5)),
          ],
        ]),
      ),
      actions: [
        TextButton.icon(onPressed: () => Share.share(data), icon: const Icon(Icons.share), label: const Text('ابعته كرسالة')),
        FilledButton(onPressed: () => Navigator.pop(c), child: const Text('تمام')),
      ],
    ),
  );
}

/// يفتح الكاميرا يقرا كود، أو تلصق الكود بإيدك
Future<String?> scanCode(BuildContext context, {String title = 'امسح الكود'}) =>
    Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => _ScanScreen(title: title)));

class _ScanScreen extends StatefulWidget {
  final String title;
  const _ScanScreen({required this.title});

  @override
  State<_ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<_ScanScreen> {
  bool done = false;

  void _finish(String v) {
    if (done) return;
    done = true;
    Navigator.pop(context, v);
  }

  Future<void> _paste() async {
    final ctl = TextEditingController();
    final v = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('الصق الكود'),
        content: TextField(controller: ctl, maxLines: 4, textDirection: TextDirection.ltr, decoration: const InputDecoration(hintText: 'https://raptark.github.io/SmartNode/#sn=...')),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(c, ctl.text), child: const Text('تمام'))],
      ),
    );
    if (v != null && v.trim().isNotEmpty) _finish(v.trim());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(children: [
        Expanded(
          child: MobileScanner(
            onDetect: (capture) {
              final v = capture.barcodes.firstOrNull?.rawValue;
              if (v != null && v.isNotEmpty) _finish(v);
            },
            errorBuilder: (context, error, child) => const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('الكاميرا مش متاحة. اسمح للأبلكيشن بالكاميرا من إعدادات الموبايل، أو الصق الكود.', textAlign: TextAlign.center),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(14),
          child: Column(children: [
            const Text('وجّه الكاميرا على الكود اللي على موبايل صاحب البيت', style: TextStyle(color: Colors.white70)),
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed: _paste, icon: const Icon(Icons.content_paste), label: const Text('أو الصق الكود')),
          ]),
        ),
      ]),
    );
  }
}

/// يقرا أي كود (إعدادات أو لوحة) ويطبقه بعد ما يسأل
Future<void> importShared(BuildContext context, String raw) async {
  final r = parseShareCode(raw);
  final messenger = ScaffoldMessenger.of(context);
  if (r.error != null) {
    messenger.showSnackBar(SnackBar(content: Text(r.error!)));
    return;
  }
  if (r.settings != null) {
    final s = r.settings!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تضيف البيت ده؟'),
        content: Text('السيرفر: ${s.host}\nاليوزر: ${s.user}${r.sabry.isNotEmpty ? '\nوكمان ${r.sabry.length} جهاز S.Garage' : ''}\n\nبيانات السيرفر الحالية هتتغير بالبيانات دي.',
            style: const TextStyle(height: 1.6)),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لأ')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('أيوه، ضيفه'))],
      ),
    );
    if (ok == true) {
      await app.applyShared(s, r.sabry);
      messenger.showSnackBar(const SnackBar(content: Text('اتضاف. الأجهزة هتظهر في ثواني')));
    }
    return;
  }
  final items = r.panel!;
  if (!context.mounted) return;
  final choice = await showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text('لوحة فيها ${items.length} عنصر'),
      content: const Text('تحطها مكان لوحتك، ولا تضيف عناصرها على اللي عندك؟'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
        TextButton(onPressed: () => Navigator.pop(c, 'add'), child: const Text('ضيفها')),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: kRed), onPressed: () => Navigator.pop(c, 'replace'), child: const Text('مكان لوحتي')),
      ],
    ),
  );
  if (choice == 'add') app.addPanelItems(items);
  if (choice == 'replace') app.replacePanel(items);
  if (choice != null) messenger.showSnackBar(const SnackBar(content: Text('اللوحة اتحطت')));
}
