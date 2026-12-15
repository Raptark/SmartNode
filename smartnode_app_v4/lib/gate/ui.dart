import 'package:flutter/material.dart';

const bg = Colors.transparent; // نفس خلفية بيتي الزجاجية
const card = Color(0x14FFFFFF);
const muted = Color(0xFF94A3B8);
const accent = Color(0xFF16C062);
const green = Color(0xFF22C55E);
const danger = Color(0xFF7F1D1D);

void toast(BuildContext context, String msg) {
  final m = ScaffoldMessenger.maybeOf(context);
  m?.hideCurrentSnackBar();
  m?.showSnackBar(SnackBar(content: Text(msg, textDirection: TextDirection.rtl)));
}

Future<bool> confirm(BuildContext context, String msg) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      content: Text(msg),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لأ')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('أيوه')),
      ],
    ),
  );
  return r ?? false;
}

Future<String?> askText(BuildContext context, String title, {String hint = '', bool ltr = false}) async {
  final t = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: t,
        autofocus: true,
        textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
        decoration: InputDecoration(hintText: hint),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(c, t.text.trim()), child: const Text('حفظ')),
      ],
    ),
  );
}

class Section extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const Section({super.key, required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            ),
          ...children,
        ],
      ),
    );
  }
}

class BigButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final double height;
  const BigButton({super.key, required this.label, this.onPressed, this.color = accent, this.height = 52});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: FilledButton(
        style: FilledButton.styleFrom(backgroundColor: color, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
        onPressed: onPressed,
        child: Text(label, style: TextStyle(fontSize: height > 60 ? 24 : 17, fontWeight: FontWeight.w800)),
      ),
    );
  }
}

/// سطر في لستة: اسم + تفاصيل صغيرة + أزرار.
class ItemRow extends StatelessWidget {
  final String title;
  final String sub;
  final List<Widget> actions;
  const ItemRow({super.key, required this.title, this.sub = '', this.actions = const []});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFF334155)))),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            if (sub.isNotEmpty) Text(sub, textDirection: TextDirection.ltr, style: const TextStyle(color: muted, fontSize: 12, fontFamily: 'monospace')),
          ]),
        ),
        ...actions,
      ]),
    );
  }
}

Widget smallBtn(String label, VoidCallback onTap, {bool red = false}) => Padding(
      padding: const EdgeInsetsDirectional.only(start: 6),
      child: TextButton(
        style: TextButton.styleFrom(
          backgroundColor: red ? danger : const Color(0xFF334155),
          foregroundColor: red ? const Color(0xFFFECACA) : Colors.white,
          minimumSize: const Size(44, 36),
        ),
        onPressed: onTap,
        child: Text(label),
      ),
    );

const muteStyle = TextStyle(color: muted, fontSize: 13);
