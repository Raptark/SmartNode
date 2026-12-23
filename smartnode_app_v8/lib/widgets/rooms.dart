import 'package:flutter/material.dart';

import '../app_state.dart';
import '../main.dart';

/// شريط الغرف: "الكل" + الغرف + "غرفة جديدة"
/// دوسة = تختار الغرفة، ضغطة طويلة = تغيّر اسمها أو تحذفها أو ترتّبها
class RoomBar extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onSelect;
  final int Function(String room)? count;
  const RoomBar({super.key, required this.selected, required this.onSelect, this.count});

  @override
  Widget build(BuildContext context) {
    Widget chip(String label, String value, {IconData? icon}) {
      final n = count?.call(value);
      return Padding(
        padding: const EdgeInsetsDirectional.only(end: 6),
        child: GestureDetector(
          onLongPress: value.isEmpty ? null : () => roomActions(context, value),
          child: ChoiceChip(
            avatar: icon == null ? null : Icon(icon, size: 16),
            label: Text(n == null ? label : '$label  $n'),
            selected: selected == value,
            onSelected: (_) => onSelect(value),
          ),
        ),
      );
    }

    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        children: [
          chip('الكل', '', icon: Icons.home_outlined),
          for (final r in app.rooms) chip(r, r),
          ActionChip(
            avatar: const Icon(Icons.add, size: 16),
            label: Text(app.rooms.isEmpty ? 'قسّم البيت لغرف' : 'غرفة'),
            onPressed: () async {
              final n = await askRoomName(context);
              if (n != null && app.addRoom(n)) onSelect(n);
            },
          ),
        ],
      ),
    );
  }
}

/// أسماء جاهزة عشان اليوزر ميكتبش
const kRoomIdeas = ['الصالة', 'الريسبشن', 'أوضة النوم', 'أوضة الأولاد', 'المطبخ', 'الحمام', 'الجنينة', 'السطح', 'الجراج', 'المدخل', 'المكتب', 'المحل'];

Future<String?> askRoomName(BuildContext context, {String initial = ''}) {
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(initial.isEmpty ? 'غرفة جديدة' : 'اسم الغرفة'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(controller: c, autofocus: true, decoration: const InputDecoration(labelText: 'الاسم', hintText: 'الصالة')),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 4, children: [
          for (final r in kRoomIdeas.where((r) => !app.rooms.contains(r)))
            ActionChip(label: Text(r, style: const TextStyle(fontSize: 12)), visualDensity: VisualDensity.compact, onPressed: () => c.text = r),
        ]),
        const SizedBox(height: 8),
        const Text('كل غرفة ليها أجهزتها ومفاتيحها، زي الـ Dashboard في IoT MQTT Panel.', style: TextStyle(fontSize: 12, color: Colors.white54)),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('حفظ')),
      ],
    ),
  );
}

Future<void> roomActions(BuildContext context, String room) async {
  final a = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(title: Text(room, style: const TextStyle(fontWeight: FontWeight.w700))),
        ListTile(leading: const Icon(Icons.edit), title: const Text('غيّر الاسم'), onTap: () => Navigator.pop(ctx, 'rename')),
        ListTile(leading: const Icon(Icons.arrow_forward), title: const Text('قدّمها'), onTap: () => Navigator.pop(ctx, 'up')),
        ListTile(leading: const Icon(Icons.arrow_back), title: const Text('أخّرها'), onTap: () => Navigator.pop(ctx, 'down')),
        ListTile(
          leading: const Icon(Icons.delete_outline, color: kRed),
          title: const Text('احذف الغرفة', style: TextStyle(color: kRed)),
          subtitle: const Text('الأجهزة والمفاتيح اللي فيها مش هتتمسح، هتبقى من غير غرفة'),
          onTap: () => Navigator.pop(ctx, 'delete'),
        ),
      ]),
    ),
  );
  if (!context.mounted) return;
  switch (a) {
    case 'rename':
      final n = await askRoomName(context, initial: room);
      if (n != null) app.renameRoom(room, n);
    case 'up':
      app.moveRoom(room, -1);
    case 'down':
      app.moveRoom(room, 1);
    case 'delete':
      app.deleteRoom(room);
  }
}

/// تختار غرفة لجهاز أو مفتاح. بترجع '' = من غير غرفة، و null = إلغاء
Future<String?> pickRoom(BuildContext context, String current) {
  return showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: ListView(shrinkWrap: true, children: [
        const ListTile(title: Text('في أنهي غرفة؟', style: TextStyle(fontWeight: FontWeight.w700))),
        for (final r in app.rooms)
          ListTile(
            leading: Icon(current == r ? Icons.radio_button_checked : Icons.radio_button_off, color: current == r ? kGreen : null),
            title: Text(r),
            onTap: () => Navigator.pop(ctx, r),
          ),
        ListTile(
          leading: Icon(current.isEmpty ? Icons.radio_button_checked : Icons.radio_button_off, color: current.isEmpty ? kGreen : null),
          title: const Text('من غير غرفة'),
          onTap: () => Navigator.pop(ctx, ''),
        ),
        ListTile(
          leading: const Icon(Icons.add),
          title: const Text('غرفة جديدة'),
          onTap: () async {
            final n = await askRoomName(ctx);
            if (n != null && n.isNotEmpty && ctx.mounted) {
              app.addRoom(n);
              Navigator.pop(ctx, n);
            }
          },
        ),
      ]),
    ),
  );
}

/// للتجميع: الغرف بالترتيب وبعدها "من غير غرفة"
List<String> roomOrder() => [...app.rooms, ''];

String roomTitle(String r) => r.isEmpty ? 'من غير غرفة' : r;

extension DeviceRoom on Device {
  String get room => app.roomOf(this);
}
