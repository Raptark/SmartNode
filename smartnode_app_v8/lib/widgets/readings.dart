import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../app_state.dart';
import '../main.dart';

/// قسم "القراءات": رسم صغير لكل قراءة (حرارة، رطوبة، استهلاك...) وزرار يحفظها ملف Excel
class ReadingsCard extends StatelessWidget {
  final Device device;
  const ReadingsCard({super.key, required this.device});

  Future<void> _export(BuildContext context) async {
    final csv = app.readingsCsv(device);
    final dir = await getTemporaryDirectory();
    final t = DateTime.now();
    final safe = device.name.replaceAll(RegExp(r'[^\w؀-ۿ-]+'), '_');
    final f = File('${dir.path}/${safe}_${t.year}-${t.month}-${t.day}_${t.hour}-${t.minute}.csv');
    await f.writeAsString(csv);
    await Share.shareXFiles([XFile(f.path, mimeType: 'text/csv')], text: 'قراءات ${device.name}');
  }

  @override
  Widget build(BuildContext context) {
    final series = app.readingsOf(device);
    if (series.isEmpty) return const SizedBox.shrink();
    return Card(
      color: kCard,
      elevation: 0,
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: kLine)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Expanded(child: Text('القراءات من ساعة ما فتحت الأبلكيشن', style: TextStyle(fontWeight: FontWeight.w700))),
            TextButton.icon(onPressed: () => _export(context), icon: const Icon(Icons.table_view, size: 18), label: const Text('ملف Excel')),
          ]),
          for (final (c, f, l) in series) ...[
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: Text('${c.name} · ${AppState.readingLabel(f)}', style: const TextStyle(color: Colors.white70, fontSize: 13))),
              Text(_fmt(l.last.v), style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(height: 4),
            SizedBox(height: 54, child: CustomPaint(painter: _Spark(l), size: Size.infinite)),
            Text('أقل ${_fmt(l.map((r) => r.v).reduce(math.min))} · أعلى ${_fmt(l.map((r) => r.v).reduce(math.max))} · ${l.length} قراءة',
                style: const TextStyle(fontSize: 11, color: Colors.white38)),
          ],
        ]),
      ),
    );
  }

  static String _fmt(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
}

class _Spark extends CustomPainter {
  final List<Reading> pts;
  _Spark(this.pts);

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = const Color(0xFF16202A);
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8)), bg);
    if (pts.length < 2) return;
    final lo = pts.map((r) => r.v).reduce(math.min);
    final hi = pts.map((r) => r.v).reduce(math.max);
    final span = (hi - lo).abs() < 1e-9 ? 1.0 : hi - lo;
    final t0 = pts.first.t.millisecondsSinceEpoch.toDouble();
    final tspan = math.max(1.0, pts.last.t.millisecondsSinceEpoch - t0);
    final path = Path();
    for (var i = 0; i < pts.length; i++) {
      final x = 4 + (pts[i].t.millisecondsSinceEpoch - t0) / tspan * (size.width - 8);
      final y = size.height - 6 - (pts[i].v - lo) / span * (size.height - 12);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = kGreen
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..isAntiAlias = true);
  }

  @override
  bool shouldRepaint(covariant _Spark old) => true;
}
