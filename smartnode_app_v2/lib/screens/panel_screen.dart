import 'package:flutter/material.dart';

import '../app_state.dart';
import '../main.dart';
import '../panel.dart';

/// "لوحتي": لوحة مخصصة زي IoT MQTT Panel
/// تضيف مفاتيح وزراير وقراءات مربوطة بأي توبيك MQTT
class PanelScreen extends StatelessWidget {
  const PanelScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final items = app.panel;
        return Scaffold(
          backgroundColor: kBg,
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _edit(context, null),
            icon: const Icon(Icons.add),
            label: const Text('إضافة'),
          ),
          body: items.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(28),
                    child: Text(
                      '📋 لوحتك فاضية\n\nدوس "إضافة" واعمل مفتاح أو زرار أو قراءة، واربطه بأي توبيك MQTT. ده بيشتغل مع أي جهاز: SmartNode أو Tasmota أو Sabry أو أي جهاز تاني.\n\nمثال: توبيك القراءة smarthome/abc123/dht1/state ، والمفتاح temperature',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white60, height: 1.6),
                    ),
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 200, mainAxisSpacing: 10, crossAxisSpacing: 10, mainAxisExtent: 140),
                  itemCount: items.length,
                  itemBuilder: (context, i) => _PanelTile(item: items[i], onEdit: () => _edit(context, items[i])),
                ),
        );
      },
    );
  }

  Future<void> _edit(BuildContext context, PanelItem? existing) async {
    final it = existing == null
        ? PanelItem(id: DateTime.now().millisecondsSinceEpoch.toString())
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

    Widget control;
    switch (item.kind) {
      case 'switch':
        control = Switch(value: isOn, onChanged: online ? (v) => app.publish(item.pubTopic, v ? item.onPayload : item.offPayload) : null);
      case 'button':
        control = FilledButton(onPressed: online ? () => app.publish(item.pubTopic, item.onPayload) : null, child: Text(item.onPayload.length > 10 ? 'ابعت' : item.onPayload));
      case 'slider':
        control = _PanelSlider(item: item, current: double.tryParse(val));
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
          color: isOn && item.kind == 'switch' ? const Color(0xFF173D2E) : kCard2,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: isOn && item.kind == 'switch' ? kGreen : kLine),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(item.title.isEmpty ? item.subTopic : item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70))),
            InkWell(onTap: onEdit, child: const Icon(Icons.more_vert, size: 18, color: Colors.white38)),
          ]),
          const Spacer(),
          control,
          const Spacer(),
          if (item.kind != 'value' && item.kind != 'text' && raw != null)
            Text('الحالة: $val', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Colors.white38)),
        ]),
      ),
    );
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
    };
  }

  Widget _f(String k, String label, {String? hint, bool ltr = true}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(controller: c[k], textDirection: ltr ? TextDirection.ltr : null, decoration: InputDecoration(labelText: label, hintText: hint)),
      );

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
    Navigator.pop(context, 'save');
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    final k = it.kind;
    final sends = k == 'switch' || k == 'button' || k == 'slider';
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
              onChanged: (v) => setState(() => it.kind = v ?? 'switch'),
            ),
            const SizedBox(height: 10),
            _f('title', 'الاسم', ltr: false),
            if (sends) _f('pub', 'توبيك الإرسال', hint: 'smarthome/abc123/light1/set'),
            _f('sub', 'توبيك القراءة (الحالة)', hint: k == 'value' ? 'smarthome/abc123/dht1/state' : 'smarthome/abc123/light1/state'),
            _f('key', 'المفتاح لو الرسالة JSON (اختياري)', hint: k == 'value' ? 'temperature' : 'state'),
            if (k == 'switch' || k == 'button') Row(children: [
              Expanded(child: _f('on', k == 'button' ? 'الرسالة' : 'رسالة التشغيل')),
              if (k == 'switch') const SizedBox(width: 10),
              if (k == 'switch') Expanded(child: _f('off', 'رسالة الإطفاء')),
            ]),
            if (k == 'slider') Row(children: [Expanded(child: _f('min', 'من')), const SizedBox(width: 10), Expanded(child: _f('max', 'لحد'))]),
            if (k == 'value' || k == 'slider') _f('unit', 'الوحدة', hint: '°C'),
            const Text('أمثلة جاهزة:\n• SmartNode: توبيك الإرسال prefix/ID/المكون/set ، والقراءة prefix/ID/المكون/state ، والمفتاح state\n• Tasmota: cmnd/اسم/POWER1 و stat/اسم/POWER1\n• Sabry: prefix/control/relay1 و prefix/status/relay1',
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
