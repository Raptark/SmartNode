import 'package:flutter/material.dart';

import '../app_state.dart';
import '../labels.dart';
import '../main.dart';

/// مربع مكون واحد: ريلاي بيتشغل بدوسة، ليد بـ slider، بازر بزراير، والحساسات بتعرض قيمتها
class CompTile extends StatelessWidget {
  final Device device;
  final Comp comp;
  const CompTile({super.key, required this.device, required this.comp});

  @override
  Widget build(BuildContext context) {
    final s = comp.state;
    final b = baseType(comp.type);
    final on = s['state'] == 'ON' || s['state'] == 'GRANTED';
    final alarm = alarmState(comp.type, s) || (b == 'buzzer' && s['mode'] == 'ALARM');
    final online = device.online != false;
    final bg = alarm ? const Color(0xFF4A1D1D) : on ? const Color(0xFF173D2E) : kCard2;
    final border = alarm ? kRed : on ? kGreen : kLine;

    Widget body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(iconFor(comp.type), style: const TextStyle(fontSize: 24)),
        const SizedBox(height: 4),
        Text(comp.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: Colors.white70)),
        Text(formatState(comp.type, s), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        if (b == 'dimmer') _DimSlider(device: device, comp: comp, enabled: online),
        if (b == 'buzzer')
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(spacing: 6, children: [
              _small('صفارة', online ? () => app.command(device, comp, 'BEEP') : null),
              _small('إسكات', online ? () => app.command(device, comp, 'OFF') : null),
            ]),
          ),
      ],
    );

    final tile = AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14), border: Border.all(color: border, width: 1.4)),
      child: body,
    );

    final tappable = b == 'relay' && comp.ctrl;
    return Opacity(
      opacity: online ? 1 : .5,
      child: tappable
          ? InkWell(borderRadius: BorderRadius.circular(14), onTap: online ? () => app.command(device, comp, 'TOGGLE') : null, child: tile)
          : tile,
    );
  }

  Widget _small(String t, VoidCallback? f) => SizedBox(
        height: 30,
        child: OutlinedButton(onPressed: f, style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10)), child: Text(t, style: const TextStyle(fontSize: 12))),
      );
}

/// شبكة المربعات
class CompGrid extends StatelessWidget {
  final Device device;
  const CompGrid({super.key, required this.device});

  @override
  Widget build(BuildContext context) {
    if (device.comps.isEmpty) {
      return const Padding(padding: EdgeInsets.all(12), child: Text('مفيش مكونات. افتح المصمم وابعت إعدادات للجهاز.', style: TextStyle(color: Colors.white54)));
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 190, mainAxisSpacing: 8, crossAxisSpacing: 8, mainAxisExtent: 146),
      itemCount: device.comps.length,
      itemBuilder: (context, i) => CompTile(device: device, comp: device.comps[i]),
    );
  }
}

/// slider الإضاءة: بيتحرك مع صباعك، وبيبعت القيمة لما تسيبه
class _DimSlider extends StatefulWidget {
  final Device device;
  final Comp comp;
  final bool enabled;
  const _DimSlider({required this.device, required this.comp, required this.enabled});

  @override
  State<_DimSlider> createState() => _DimSliderState();
}

class _DimSliderState extends State<_DimSlider> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final cur = ((widget.comp.state['brightness'] as num?) ?? 0).toDouble().clamp(0, 100).toDouble();
    // slider صغير عشان يدخل في المربع من غير ما يطلع بره
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 3,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
      ),
      child: SizedBox(height: 24, child: Slider(
      value: _drag ?? cur,
      max: 100,
      divisions: 20,
      onChanged: widget.enabled ? (v) => setState(() => _drag = v) : null,
      onChangeEnd: widget.enabled
          ? (v) {
              app.command(widget.device, widget.comp, v.round().toString());
              setState(() => _drag = null);
            }
          : null,
    )));
  }
}
