import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../main.dart';
import '../panel.dart';
import '../share_code.dart';
import '../widgets/share_ui.dart';
import '../widgets/rooms.dart';
import '../labels.dart';

/// "لوحتي": لوحة مخصصة زي IoT MQTT Panel
/// تضيف مفاتيح وزراير وقراءات مربوطة بأي توبيك MQTT
class PanelScreen extends StatelessWidget {
  const PanelScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final sel = app.rooms.contains(app.panelRoom) ? app.panelRoom : '';
        final items = sel.isEmpty ? app.panel : app.panel.where((p) => p.room == sel).toList();
        return Scaffold(
          backgroundColor: Colors.transparent,
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _edit(context, null),
            icon: const Icon(Icons.add),
            label: const Text('إضافة'),
          ),
          body: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: items.isEmpty
                        ? null
                        : () => showQrDialog(context,
                            title: 'شارك لوحتك',
                            data: panelShareCode(items),
                            hint: 'خلي صاحبك يفتح "لوحتي" ويدوس "استلم لوحة" ويمسح الكود ده.'),
                    icon: const Icon(Icons.qr_code_2),
                    label: const Text('شارك اللوحة'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final v = await scanCode(context, title: 'امسح كود اللوحة');
                      if (v != null && context.mounted) await importShared(context, v);
                    },
                    icon: const Icon(Icons.qr_code_scanner),
                    label: const Text('استلم لوحة'),
                  ),
                ),
              ]),
            ),
            RoomBar(
              selected: sel,
              onSelect: (r) => app.selectRoom(panel: r),
              count: (r) => r.isEmpty ? app.panel.length : app.panel.where((p) => p.room == r).length,
            ),
            Expanded(
              child: items.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Text(
                          sel.isNotEmpty
                              ? '📋 "$sel" لسه فاضية\n\nدوس "إضافة" وهتلاقي زرار "اختار من أجهزتي": بيملا كل حاجة لوحده.'
                              : '📋 لوحتك فاضية\n\nدوس "إضافة" واختار: مفتاح، أو زرار، أو قراءة، أو أسهم عربية، أو جويستك، أو مشهد (أوامر ورا بعض بتوقيت).\n\nكل حاجة بتتربط بأي جهاز: SmartNode أو Tasmota أو S.Garage أو أي جهاز بيتكلم MQTT.\n\n💡 قسّم لوحتك لغرف من الزرار اللي فوق، وكل غرفة ليها مفاتيحها.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white60, height: 1.6),
                        ),
                      ),
                    )
                  : LayoutBuilder(builder: (context, box) {
                      final w = box.maxWidth - 24;
                      final cols = (w / 180).floor().clamp(2, 6);
                      final cell = (w - (cols - 1) * 10) / cols;
                      return SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
                        child: Wrap(spacing: 10, runSpacing: 10, children: [
                          for (final it in items)
                            SizedBox(
                              width: _wide(it) ? w : cell,
                              height: _wide(it) ? 250 : 140,
                              child: _PanelTile(item: it, onEdit: () => _edit(context, it)),
                            ),
                        ]),
                      );
                    }),
            ),
          ]),
        );
      },
    );
  }

  static bool _wide(PanelItem it) => it.kind == 'dpad' || it.kind == 'joystick';

  Future<void> _edit(BuildContext context, PanelItem? existing) async {
    final it = existing == null
        ? PanelItem(id: DateTime.now().millisecondsSinceEpoch.toString(), room: app.rooms.contains(app.panelRoom) ? app.panelRoom : '')
        : PanelItem.fromJson(existing.toJson());
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (c) => _PanelEditor(item: it, isNew: existing == null),
    );
    if (result == 'save') app.savePanelItem(it);
    if (result == 'delete' && existing != null) app.deletePanelItem(existing);
  }
}

class _PanelTile extends StatelessWidget {
  final PanelItem item;
  final VoidCallback onEdit;
  const _PanelTile({required this.item, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final raw = app.topicValues[item.subTopic];
    final val = item.extract(raw);
    final isOn = raw != null && (val == item.onPayload || val.toUpperCase() == item.onPayload.toUpperCase());
    final online = app.connected;

    final accent = Color(item.color == 0 ? 0xFF16C062 : item.color);
    final ic = kPanelIcons[item.icon.isEmpty ? guessIcon(item.title, item.kind) : item.icon] ?? Icons.lightbulb;
    Widget control;
    switch (item.kind) {
      case 'switch':
        // زي IoT MQTT Panel: أيقونة كبيرة بتنور بلونها لما يشتغل، ودوسة عليها = تشغيل/إطفاء
        control = Row(children: [
          InkWell(
            borderRadius: BorderRadius.circular(30),
            onTap: online ? () => app.publish(item.pubTopic, isOn ? item.offPayload : item.onPayload) : null,
            child: Padding(padding: const EdgeInsets.all(2), child: Icon(ic, size: 40, color: isOn ? accent : Colors.white30)),
          ),
          const Spacer(),
          Switch(value: isOn, activeColor: accent, onChanged: online ? (v) => app.publish(item.pubTopic, v ? item.onPayload : item.offPayload) : null),
        ]);
      case 'button':
        control = FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: accent, foregroundColor: item.color == 0xFFFFFFFF || item.color == 0xFFFFEB3B ? Colors.black : null),
            onPressed: online ? () => app.publish(item.pubTopic, item.onPayload) : null,
            icon: Icon(ic, size: 18),
            label: Text(item.onPayload.length > 10 ? 'ابعت' : item.onPayload));
      case 'slider':
        control = _PanelSlider(item: item, current: double.tryParse(val));
      case 'dpad':
        control = Expanded(child: _DPad(item: item));
      case 'joystick':
        control = Expanded(child: _Joystick(item: item));
      case 'scene':
        final running = app.runningScenes.contains(item.id);
        control = FilledButton.icon(
          style: running ? FilledButton.styleFrom(backgroundColor: kRed) : null,
          onPressed: online || running ? () => app.runScene(item) : null,
          icon: Icon(running ? Icons.stop : Icons.play_arrow),
          label: Text(running ? 'وقّف' : 'شغّل'),
        );
      case 'value':
        control = Row(children: [
          Icon(ic, size: 26, color: accent),
          const SizedBox(width: 8),
          Expanded(child: Text('$val ${item.unit}'.trim(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700))),
        ]);
      default:
        control = Text('$val ${item.unit}'.trim(),
            maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: item.kind == 'value' ? 26 : 15, fontWeight: FontWeight.w700));
    }

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onLongPress: onEdit,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isOn && item.kind == 'switch' ? accent.withValues(alpha: 0.16) : kCard2,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: isOn && item.kind == 'switch' ? accent : kLine),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(item.title.isEmpty ? (item.subTopic.isEmpty ? (kPanelKinds[item.kind] ?? '') : item.subTopic) : item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70))),
            if (item.room.isNotEmpty && !app.rooms.contains(app.panelRoom))
              Padding(padding: const EdgeInsetsDirectional.only(end: 4), child: Text(item.room, style: const TextStyle(fontSize: 10, color: Colors.white38))),
            InkWell(onTap: onEdit, child: const Icon(Icons.more_vert, size: 18, color: Colors.white38)),
          ]),
          if (item.kind == 'dpad' || item.kind == 'joystick') ...[
            const SizedBox(height: 6),
            control,
          ] else ...[
            const Spacer(),
            control,
            const Spacer(),
          ],
          if (item.kind == 'scene')
            Text('${item.steps.length} خطوة${item.repeat ? ' · بيتكرر' : ''}', style: const TextStyle(fontSize: 11, color: Colors.white38)),
          if (const ['switch', 'button', 'slider'].contains(item.kind) && raw != null)
            Text('الحالة: $val', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Colors.white38)),
        ]),
      ),
    );
  }
}

/// أسهم عربية أو روبوت: بيبعت الأمر لما تدوس، وأمر الوقوف لما تسيب
class _DPad extends StatelessWidget {
  final PanelItem item;
  const _DPad({required this.item});

  Widget _btn(IconData icon, String cmd) => _HoldButton(
        icon: icon,
        onDown: () => app.publish(item.pubTopic, cmd),
        onUp: () {
          if (item.offPayload.isNotEmpty) app.publish(item.pubTopic, item.offPayload);
        },
      );

  @override
  Widget build(BuildContext context) {
    final c = item.dpadCmds; // فوق، تحت، يمين، شمال
    return _NoScroll(
        child: Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: AspectRatio(
          aspectRatio: 1,
          child: Column(children: [
            Expanded(child: Row(children: [const Spacer(), Expanded(child: _btn(Icons.keyboard_arrow_up, c[0])), const Spacer()])),
            Expanded(
              child: Row(children: [
                Expanded(child: _btn(Icons.keyboard_arrow_left, c[3])),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(shape: const CircleBorder(), foregroundColor: kRed),
                      onPressed: item.offPayload.isEmpty ? null : () => app.publish(item.pubTopic, item.offPayload),
                      child: const Icon(Icons.stop),
                    ),
                  ),
                ),
                Expanded(child: _btn(Icons.keyboard_arrow_right, c[2])),
              ]),
            ),
            Expanded(child: Row(children: [const Spacer(), Expanded(child: _btn(Icons.keyboard_arrow_down, c[1])), const Spacer()])),
          ]),
        ),
      ),
    ));
  }
}

/// بيمنع الصفحة إنها تتحرك (Scroll) وإنت ماسك الجويستك أو الأسهم
class _NoScroll extends StatelessWidget {
  final Widget child;
  const _NoScroll({required this.child});

  @override
  Widget build(BuildContext context) => RawGestureDetector(
        gestures: {
          EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(() => EagerGestureRecognizer(), (_) {}),
        },
        child: child,
      );
}

class _HoldButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback onDown, onUp;
  const _HoldButton({required this.icon, required this.onDown, required this.onUp});

  @override
  State<_HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<_HoldButton> {
  bool down = false;

  void _set(bool v) {
    if (v == down) return;
    setState(() => down = v);
    if (v) {
      widget.onDown();
    } else {
      widget.onUp();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: Container(
        margin: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: down ? kGreen : const Color(0xFF2A3441),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(child: Icon(widget.icon, size: 34)),
      ),
    );
  }
}

/// جويستك: بيبعت "x,y" من -100 لـ 100 كل شوية طول ما إنت ماسكه، و 0,0 لما تسيب
class _Joystick extends StatefulWidget {
  final PanelItem item;
  const _Joystick({required this.item});

  @override
  State<_Joystick> createState() => _JoystickState();
}

class _JoystickState extends State<_Joystick> {
  Offset knob = Offset.zero; // من -1 لـ 1
  Timer? timer;
  String lastSent = '';

  String _payload(int x, int y) {
    final t = widget.item.onPayload.isEmpty || widget.item.onPayload == 'ON' ? '{x},{y}' : widget.item.onPayload;
    return t.replaceAll('{x}', '$x').replaceAll('{y}', '$y');
  }

  void _send({bool force = false}) {
    final p = _payload((knob.dx * 100).round(), (-knob.dy * 100).round());
    if (!force && p == lastSent) return;
    lastSent = p;
    app.publish(widget.item.pubTopic, p);
  }

  void _move(Offset local, double r) {
    var v = (local - Offset(r, r)) / r;
    if (v.distance > 1) v = v / v.distance;
    setState(() => knob = v);
    timer ??= Timer.periodic(Duration(milliseconds: widget.item.everyMs.clamp(50, 1000)), (_) => _send());
  }

  void _release() {
    timer?.cancel();
    timer = null;
    setState(() => knob = Offset.zero);
    _send(force: true);
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final d = box.biggest.shortestSide;
      final r = d / 2;
      return Center(
        child: _NoScroll(
            child: Listener(
          onPointerDown: app.connected ? (e) => _move(e.localPosition, r) : null,
          onPointerMove: app.connected ? (e) => _move(e.localPosition, r) : null,
          onPointerUp: (_) => _release(),
          onPointerCancel: (_) => _release(),
          child: Container(
            width: d,
            height: d,
            decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF16202A), border: Border.all(color: kLine, width: 2)),
            child: Stack(children: [
              Positioned(
                left: r + knob.dx * r * 0.62 - r * 0.38,
                top: r + knob.dy * r * 0.62 - r * 0.38,
                child: Container(
                  width: r * 0.76,
                  height: r * 0.76,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: timer != null ? kGreen : const Color(0xFF2F3B49)),
                ),
              ),
            ]),
          ),
        )),
      );
    });
  }
}

class _PanelSlider extends StatefulWidget {
  final PanelItem item;
  final double? current;
  const _PanelSlider({required this.item, required this.current});

  @override
  State<_PanelSlider> createState() => _PanelSliderState();
}

class _PanelSliderState extends State<_PanelSlider> {
  double? drag;

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    final v = (drag ?? widget.current ?? it.min).clamp(it.min, it.max).toDouble();
    return Row(children: [
      Expanded(
        child: Slider(
          value: v,
          min: it.min,
          max: it.max <= it.min ? it.min + 1 : it.max,
          onChanged: app.connected ? (x) => setState(() => drag = x) : null,
          onChangeEnd: (x) {
            app.publish(it.pubTopic, x.round().toString());
            setState(() => drag = null);
          },
        ),
      ),
      Text('${v.round()}${it.unit}', style: const TextStyle(fontWeight: FontWeight.w700)),
    ]);
  }
}

class _PanelEditor extends StatefulWidget {
  final PanelItem item;
  final bool isNew;
  const _PanelEditor({required this.item, required this.isNew});

  @override
  State<_PanelEditor> createState() => _PanelEditorState();
}

class _PanelEditorState extends State<_PanelEditor> {
  late final Map<String, TextEditingController> c;

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    c = {
      'title': TextEditingController(text: it.title),
      'pub': TextEditingController(text: it.pubTopic),
      'sub': TextEditingController(text: it.subTopic),
      'on': TextEditingController(text: it.onPayload),
      'off': TextEditingController(text: it.offPayload),
      'key': TextEditingController(text: it.jsonKey),
      'unit': TextEditingController(text: it.unit),
      'min': TextEditingController(text: it.min.toStringAsFixed(0)),
      'max': TextEditingController(text: it.max.toStringAsFixed(0)),
      'ms': TextEditingController(text: '${it.everyMs}'),
    };
    c['title']!.addListener(() {
      if (widget.item.icon.isEmpty && mounted) setState(() {});
    });
  }

  Widget _f(String k, String label, {String? hint, bool ltr = true}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(controller: c[k], textDirection: ltr ? TextDirection.ltr : null, decoration: InputDecoration(labelText: label, hintText: hint)),
      );

  Widget _roomRow() {
    final it = widget.item;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: () async {
          final r = await pickRoom(context, it.room);
          if (r != null) setState(() => it.room = r);
        },
        child: InputDecorator(
          decoration: const InputDecoration(labelText: 'الغرفة (زي الـ Dashboard)'),
          child: Row(children: [
            const Icon(Icons.meeting_room_outlined, size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text(roomTitle(it.room))),
            const Icon(Icons.arrow_drop_down),
          ]),
        ),
      ),
    );
  }

  /// الأيقونة واللون
  Widget _looks() {
    final it = widget.item;
    final cur = it.icon.isEmpty ? guessIcon(c['title']!.text, it.kind) : it.icon;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('الأيقونة${it.icon.isEmpty ? ' (اتختارت من الاسم، غيّرها لو عايز)' : ''}', style: const TextStyle(fontSize: 13, color: Colors.white70)),
      const SizedBox(height: 6),
      SizedBox(
        height: 96,
        child: GridView.count(
          crossAxisCount: 2,
          scrollDirection: Axis.horizontal,
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
          children: [
            for (final e in kPanelIcons.entries)
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => setState(() => it.icon = e.key),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: cur == e.key ? kGreen : kLine),
                    color: cur == e.key ? kGreen.withValues(alpha: 0.15) : null,
                  ),
                  child: Icon(e.value, size: 22, color: cur == e.key ? Color(it.color == 0 ? 0xFF16C062 : it.color) : Colors.white60),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      Text(it.kind == 'switch' ? 'لونه وهو شغال' : 'اللون', style: const TextStyle(fontSize: 13, color: Colors.white70)),
      const SizedBox(height: 6),
      Wrap(spacing: 8, children: [
        for (final col in kPanelColors)
          GestureDetector(
            onTap: () => setState(() => it.color = col),
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: Color(col),
                shape: BoxShape.circle,
                border: Border.all(color: (it.color == 0 ? 0xFF16C062 : it.color) == col ? Colors.white : Colors.transparent, width: 3),
              ),
            ),
          ),
      ]),
      const SizedBox(height: 12),
    ]);
  }

  /// يملا التوبيكات من جهاز معروف (SmartNode أو Tasmota أو S.Garage)
  Future<void> _fromDevice() async {
    final it = widget.item;
    final k = it.kind;
    final opts = <(String, String, String, String, String, String, String)>[]; // اسم الجهاز، الاسم، pub، sub، key، on، off
    final p = app.settings.prefix;
    for (final d in app.sortedDevices) {
      final relays = d.comps.where((x) => baseType(x.type) == 'relay').toList();
      for (final cmp in d.comps) {
        final b = baseType(cmp.type);
        final ctl = cmp.ctrl || const ['relay', 'dimmer', 'buzzer', 'servo', 'ws2812'].contains(b);
        final wantCtl = k == 'switch' || k == 'button' || k == 'slider';
        if (wantCtl && !ctl) continue;
        if (k == 'slider' && b != 'dimmer' && b != 'servo') continue;
        String pub = '', sub = '', key = '';
        switch (d.kind) {
          case DeviceKind.smartnode:
            pub = '$p/${d.topic}/${cmp.id}/set';
            sub = '$p/${d.topic}/${cmp.id}/state';
            key = 'state';
            if (k == 'slider') key = b == 'dimmer' ? 'brightness' : 'angle';
            if (k == 'value' || k == 'text') {
              key = cmp.state.entries.firstWhere((e) => e.value is num, orElse: () => const MapEntry<String, dynamic>('state', '')).key;
            }
          case DeviceKind.tasmota:
            pub = app.tasTopic(d, 0, cmp.id);
            sub = app.tasTopic(d, 1, cmp.id);
          case DeviceKind.sabry:
            pub = '${d.topic}/control/${cmp.id}';
            sub = '${d.topic}/status/${cmp.id}';
          default:
            continue;
        }
        opts.add((d.name, cmp.name, pub, sub, key, 'ON', 'OFF'));
      }
      if (k == 'switch' && relays.length > 1) {
        switch (d.kind) {
          case DeviceKind.smartnode:
            opts.add((d.name, 'الكل (كل الريلايهات)', '$p/${d.topic}/all/set', '$p/${d.topic}/all/state', '', 'ON', 'OFF'));
          case DeviceKind.sabry:
            opts.add((d.name, 'الكل (كل الريلايهات)', '${d.topic}/control/all', '${d.topic}/status/all', '', 'ON', 'OFF'));
          case DeviceKind.tasmota:
            opts.add((d.name, 'الكل (كل الريلايهات)', app.tasTopic(d, 0, 'POWER0'), '', '', 'ON', 'OFF'));
          default:
            break;
        }
      }
    }
    if (!mounted) return;
    if (opts.isEmpty) {
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('مفيش أجهزة ظاهرة'),
          content: Text(app.connected
              ? 'مفيش أجهزة فيها حاجة تنفع للنوع ده. أجهزة SmartNode و Tasmota بتظهر لوحدها لو على نفس السيرفر ونفس الـ Prefix، و S.Garage ضيفه من الإعدادات.'
              : 'الأبلكيشن مش متصل بالسيرفر. روح للإعدادات واتصل الأول، والأجهزة هتظهر لوحدها.'),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('تمام'))],
        ),
      );
      return;
    }
    final pick = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
          child: ListView(shrinkWrap: true, children: [
            const ListTile(title: Text('اختار', style: TextStyle(fontWeight: FontWeight.w700))),
            for (var i = 0; i < opts.length; i++)
              ListTile(
                leading: Icon(kPanelIcons[guessIcon(opts[i].$2, k)]),
                title: Text(opts[i].$2),
                subtitle: Text(opts[i].$1, style: const TextStyle(fontSize: 12)),
                onTap: () => Navigator.pop(ctx, i),
              ),
          ]),
        ),
      ),
    );
    if (pick == null) return;
    final o = opts[pick];
    setState(() {
      if (c['title']!.text.trim().isEmpty) c['title']!.text = o.$2;
      c['pub']!.text = o.$3;
      c['sub']!.text = o.$4;
      c['key']!.text = o.$5;
      if (k == 'switch') {
        c['on']!.text = o.$6;
        c['off']!.text = o.$7;
      }
      if (k == 'slider' && o.$5 == 'angle') c['max']!.text = '180';
    });
  }

  void _save() {
    final it = widget.item;
    it.title = c['title']!.text.trim();
    it.pubTopic = c['pub']!.text.trim();
    it.subTopic = c['sub']!.text.trim();
    it.onPayload = c['on']!.text;
    it.offPayload = c['off']!.text;
    it.jsonKey = c['key']!.text.trim();
    it.unit = c['unit']!.text;
    it.min = double.tryParse(c['min']!.text) ?? 0;
    it.max = double.tryParse(c['max']!.text) ?? 100;
    it.everyMs = (int.tryParse(c['ms']!.text) ?? 150).clamp(50, 1000);
    it.steps.removeWhere((st) => st.comp.isEmpty);
    Navigator.pop(context, 'save');
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    final k = it.kind;
    final sends = const ['switch', 'button', 'slider', 'dpad', 'joystick'].contains(k);
    final reads = const ['switch', 'button', 'slider', 'value', 'text'].contains(k);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(widget.isNew ? 'عنصر جديد' : 'تعديل', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: k,
              decoration: const InputDecoration(labelText: 'النوع'),
              items: [for (final e in kPanelKinds.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
              onChanged: (v) => setState(() {
                it.kind = v ?? 'switch';
                if (it.kind == 'dpad' && (c['on']!.text == 'ON' || c['on']!.text.contains('{'))) {
                  c['on']!.text = 'F,B,R,L';
                  c['off']!.text = 'S';
                }
                if (it.kind == 'joystick' && !c['on']!.text.contains('{')) c['on']!.text = '{x},{y}';
                if ((it.kind == 'switch' || it.kind == 'button') && (c['on']!.text.contains(',') || c['on']!.text.contains('{'))) {
                  c['on']!.text = 'ON';
                  c['off']!.text = 'OFF';
                }
              }),
            ),
            const SizedBox(height: 10),
            if (const ['switch', 'button', 'slider', 'value', 'text'].contains(k)) ...[
              FilledButton.tonalIcon(
                onPressed: _fromDevice,
                icon: const Icon(Icons.auto_fix_high),
                label: const Text('اختار من أجهزتي (بيملا التوبيكات لوحده)'),
              ),
              const SizedBox(height: 4),
              const Text('أو اكتبها بإيدك تحت لو الجهاز مش ظاهر عندك.', style: TextStyle(fontSize: 12, color: Colors.white54)),
              const SizedBox(height: 10),
            ],
            _f('title', 'الاسم', ltr: false),
            _roomRow(),
            if (const ['switch', 'button', 'value', 'scene'].contains(k)) _looks(),
            if (sends) _f('pub', 'توبيك الإرسال', hint: 'smarthome/abc123/light1/set'),
            if (reads) _f('sub', 'توبيك القراءة (الحالة)', hint: k == 'value' ? 'smarthome/abc123/dht1/state' : 'smarthome/abc123/light1/state'),
            if (reads) _f('key', 'المفتاح لو الرسالة JSON (اختياري)', hint: k == 'value' ? 'temperature' : 'state'),
            if (k == 'dpad') ...[
              _f('on', 'أوامر الأسهم: فوق، تحت، يمين، شمال (بفاصلة)', hint: 'F,B,R,L'),
              _f('off', 'أمر الوقوف لما تسيب الزرار (فاضي = مفيش)', hint: 'S'),
            ],
            if (k == 'joystick') ...[
              _f('on', 'شكل الرسالة ({x} و {y} من -100 لـ 100)', hint: '{x},{y}'),
              _f('ms', 'يبعت كل كام ملي ثانية (50 لـ 1000)'),
            ],
            if (k == 'scene') _SceneEditor(item: it),
            if (k == 'switch' || k == 'button') Row(children: [
              Expanded(child: _f('on', k == 'button' ? 'الرسالة' : 'رسالة التشغيل')),
              if (k == 'switch') const SizedBox(width: 10),
              if (k == 'switch') Expanded(child: _f('off', 'رسالة الإطفاء')),
            ]),
            if (k == 'slider') Row(children: [Expanded(child: _f('min', 'من')), const SizedBox(width: 10), Expanded(child: _f('max', 'لحد'))]),
            if (k == 'value' || k == 'slider') _f('unit', 'الوحدة', hint: '°C'),
            if (k != 'scene' && k != 'dpad' && k != 'joystick') const Text('شرح الخانات:\n• توبيك الإرسال: الأمر اللي بيروح للبوردة (بيفتح أو يقفل).\n• توبيك القراءة: البوردة بترد عليه بالحالة، عشان المفتاح يعرف هو شغال ولا لأ.\n• ON و OFF: الرسايل نفسها، كابيتال زي ما الجهاز مستنيها.\n\nأمثلة:\n• SmartNode: prefix/ID/المكون/set و prefix/ID/المكون/state ، والمفتاح state. والكل: prefix/ID/all/set و all/state\n• Tasmota: cmnd/اسم/POWER1 و stat/اسم/POWER1\n• S.Garage: prefix/control/relay1 و prefix/status/relay1 ، والكل: control/all و status/all',
                style: TextStyle(fontSize: 12, color: Colors.white54, height: 1.6)),
            const SizedBox(height: 14),
            Row(children: [
              if (!widget.isNew)
                TextButton.icon(onPressed: () => Navigator.pop(context, 'delete'), icon: const Icon(Icons.delete_outline, color: kRed), label: const Text('حذف', style: TextStyle(color: kRed))),
              const Spacer(),
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
              const SizedBox(width: 8),
              FilledButton(onPressed: _save, child: const Text('حفظ')),
            ]),
          ]),
        ),
      ),
    );
  }
}


/// محرر المشهد: خطوات (جهاز ← مكون ← أمر ← استنى)
class _SceneEditor extends StatefulWidget {
  final PanelItem item;
  const _SceneEditor({required this.item});

  @override
  State<_SceneEditor> createState() => _SceneEditorState();
}

class _SceneEditorState extends State<_SceneEditor> {
  final Map<SceneStep, TextEditingController> _cmd = {};

  @override
  void dispose() {
    for (final c in _cmd.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    final targets = app.controllable;
    final options = <String, String>{for (final (d, c) in targets) '${d.id}|${c.id}': '${d.name} ← ${c.name}'};
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('الخطوات بتتنفذ ورا بعض من الموبايل. مثال: النور ON، استنى 2 ثانية، البازر BEEP.', style: TextStyle(fontSize: 12, color: Colors.white54, height: 1.5)),
      const SizedBox(height: 8),
      for (var i = 0; i < it.steps.length; i++) _step(i, it.steps[i], options),
      OutlinedButton.icon(
        onPressed: () => setState(() {
          final first = targets.isEmpty ? null : targets.first;
          it.steps.add(SceneStep(device: first?.$1.id ?? '', comp: first?.$2.id ?? '', cmd: 'ON', wait: 1));
        }),
        icon: const Icon(Icons.add),
        label: const Text('ضيف خطوة'),
      ),
      if (targets.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text('مفيش أجهزة ظاهرة دلوقتي. اتصل بالسيرفر الأول عشان تختار من أجهزتك.', style: TextStyle(fontSize: 12, color: Colors.amber)),
        ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('كرر لحد ما أوقفه'),
        value: it.repeat,
        onChanged: (v) => setState(() => it.repeat = v),
      ),
      const SizedBox(height: 8),
    ]);
  }

  Widget _step(int i, SceneStep st, Map<String, String> options) {
    final key = '${st.device}|${st.comp}';
    final known = options.containsKey(key);
    final ctl = _cmd.putIfAbsent(st, () => TextEditingController(text: st.cmd));
    return Container(
      key: ObjectKey(st),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(border: Border.all(color: kLine), borderRadius: BorderRadius.circular(10)),
      child: Column(children: [
        Row(children: [
          Text('${i + 1}', style: const TextStyle(fontWeight: FontWeight.w700, color: kGreen)),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButton<String>(
              isExpanded: true,
              value: known ? key : null,
              hint: Text(st.comp.isEmpty ? 'اختار' : st.comp, overflow: TextOverflow.ellipsis),
              items: [for (final e in options.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
              onChanged: (v) => setState(() {
                if (v == null) return;
                final p = v.split('|');
                st.device = p[0];
                st.comp = p.sublist(1).join('|');
              }),
            ),
          ),
          IconButton(onPressed: () => setState(() => widget.item.steps.removeAt(i)), icon: const Icon(Icons.close, size: 18)),
        ]),
        Row(children: [
          for (final cmd in const ['ON', 'OFF', 'TOGGLE', 'BEEP'])
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 4),
              child: ChoiceChip(
                label: Text(cmd, style: const TextStyle(fontSize: 11)),
                visualDensity: VisualDensity.compact,
                selected: st.cmd == cmd,
                onSelected: (_) => setState(() {
                  st.cmd = cmd;
                  ctl.text = cmd;
                }),
              ),
            ),
        ]),
        Row(children: [
          const Text('بعدها استنى', style: TextStyle(fontSize: 13)),
          const SizedBox(width: 8),
          SizedBox(
            width: 70,
            child: TextFormField(
              initialValue: st.wait == st.wait.roundToDouble() ? st.wait.toInt().toString() : '${st.wait}',
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textDirection: TextDirection.ltr,
              onChanged: (v) => st.wait = (double.tryParse(v) ?? 0).clamp(0, 600).toDouble(),
            ),
          ),
          const SizedBox(width: 6),
          const Text('ثانية', style: TextStyle(fontSize: 13)),
          const Spacer(),
          SizedBox(
            width: 90,
            child: TextField(
              controller: ctl,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(labelText: 'أمر تاني'),
              onChanged: (v) => st.cmd = v.trim(),
            ),
          ),
        ]),
      ]),
    );
  }
}
