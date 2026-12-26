import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'app_state.dart';
import 'labels.dart';
import 'main.dart';
import 'panel.dart';

/// أوامر صوتية بالعربي المصري:
///   "شغّل نور الصالة" · "اطفي المروحة" · "افتح الباب" · "اطفي كله" · "الحرارة كام" · "شغّل مشهد الخروج"
/// بيدوّر على أقرب اسم مكون أو مشهد للكلام اللي اتقال

String normAr(String s) => _norm(s);
List<String> wordsAr(String s) => _words(s);
int scoreName(List<String> said, String name) => _score(said, name);

String _norm(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[ً-ْـ]'), '')
    .replaceAll(RegExp('[؟،؛]'), ' ')
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي')
    .replaceAll(RegExp(r'[^\w؀-ۿ ]'), ' ')
    .trim();

List<String> _words(String s) => _norm(s)
    .split(RegExp(r'\s+'))
    .where((w) => w.isNotEmpty)
    .map((w) => w.length > 3 && w.startsWith('ال') ? w.substring(2) : w)
    .toList();

/// "اسأل بيتك" بيفهم أكتر (الغرف والأرقام والأسئلة)، فبيتجرب الأول
String? Function(String text)? askHook;

const _onWords = ['شغل', 'ولع', 'افتح', 'شغلي', 'ولعي', 'افتحي', 'on', 'open'];
const _offWords = ['اطفي', 'طفي', 'اقفل', 'قفل', 'اطفيه', 'اقفلي', 'وقف', 'off', 'close'];
const _toggleWords = ['اعكس', 'بدل'];
const _askWords = ['كام', 'قد', 'ايه', 'حاله', 'درجه'];
const _allWords = ['كله', 'كل', 'كلهم', 'جميع'];

int _score(List<String> said, String name) {
  final n = _words(name);
  var s = 0;
  for (final w in n) {
    if (said.contains(w)) {
      s += 3;
    } else if (w.length >= 3 && said.any((x) => x.length >= 3 && (x.contains(w) || w.contains(x)))) {
      s += 1;
    }
  }
  return s;
}

/// ينفذ الجملة ويرجع رسالة بالنتيجة
String runVoiceCommand(String text) {
  final said = _words(text);
  if (said.isEmpty) return 'مسمعتش حاجة';
  bool has(List<String> l) => said.any((w) => l.contains(w));
  final cmd = has(_offWords) ? 'OFF' : has(_toggleWords) ? 'TOGGLE' : has(_onWords) ? 'ON' : null;

  // 1) مشهد من "لوحتي"
  PanelItem? scene;
  var best = 0;
  for (final it in app.panel.where((p) => p.kind == 'scene')) {
    final sc = _score(said, it.title);
    if (sc > best) {
      best = sc;
      scene = it;
    }
  }
  if (scene != null && best >= 3 && (said.contains('مشهد') || cmd != 'OFF')) {
    app.runScene(scene);
    return 'شغّلت مشهد ${scene.title}';
  }

  // 2) كل الأجهزة
  if (cmd != null && cmd != 'TOGGLE' && has(_allWords)) {
    for (final d in app.sortedDevices) {
      if (cmd == 'ON' && d.tag == 'gate') continue; // "شغّل كله" ميفتحش البوابة
      if (d.relays.isNotEmpty) app.allRelays(d, cmd == 'ON');
    }
    return cmd == 'ON' ? 'شغّلت كل حاجة' : 'طفيت كل حاجة';
  }

  // 3) أقرب مكون للاسم اللي اتقال
  (Device, Comp)? target;
  best = 0;
  final pool = cmd == null ? [for (final d in app.sortedDevices) for (final c in d.comps) (d, c)] : app.controllable;
  for (final (d, c) in pool) {
    final sc = _score(said, c.name) * 2 + _score(said, d.name);
    if (sc > best) {
      best = sc;
      target = (d, c);
    }
  }
  if (target == null || best < 2) {
    return cmd == null ? 'مش فاهم. قول مثلاً: شغّل النور، أو الحرارة كام' : 'ملقتش حاجة بالاسم ده';
  }
  final (d, c) = target;
  if (cmd == null || (has(_askWords) && !has(_onWords) && !has(_offWords))) {
    return '${c.name}: ${formatState(c.type, c.state)}';
  }
  var v = cmd;
  final b = baseType(c.type);
  if (b == 'buzzer' && cmd == 'ON') v = 'BEEP';
  if (c.type == 'servo') v = cmd == 'ON' ? 'OPEN' : cmd == 'OFF' ? 'CLOSE' : 'TOGGLE';
  app.command(d, c, v);
  final what = cmd == 'ON' ? 'شغّلت' : cmd == 'OFF' ? 'طفيت' : 'عكست';
  return '$what ${c.name}${app.sortedDevices.length > 1 ? ' (${d.name})' : ''}';
}

class VoiceButton extends StatelessWidget {
  const VoiceButton({super.key});

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      heroTag: 'voice',
      tooltip: 'أمر صوتي',
      onPressed: () => showModalBottomSheet(context: context, builder: (_) => const _VoiceSheet()),
      child: const Icon(Icons.mic),
    );
  }
}

class _VoiceSheet extends StatefulWidget {
  const _VoiceSheet();

  @override
  State<_VoiceSheet> createState() => _VoiceSheetState();
}

class _VoiceSheetState extends State<_VoiceSheet> {
  final SpeechToText _stt = SpeechToText();
  String heard = '';
  String result = '';
  bool listening = false;
  String? locale;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    setState(() {
      heard = '';
      result = '';
    });
    final ok = await _stt.initialize(
      onStatus: (s) {
        if (!mounted) return;
        if (s == 'done' || s == 'notListening') setState(() => listening = false);
      },
      onError: (e) {
        if (!mounted) return;
        setState(() {
          listening = false;
          if (result.isEmpty) result = heard.isEmpty ? 'مسمعتش حاجة. دوس على المايك واتكلم تاني' : result;
        });
      },
    );
    if (!ok) {
      if (mounted) setState(() => result = 'مش قادر أسمعك. اسمح للأبلكيشن بالمايك من إعدادات الموبايل');
      return;
    }
    if (locale == null) {
      final all = await _stt.locales();
      final ids = all.map((l) => l.localeId).toList();
      locale = ids.firstWhere((x) => x == 'ar_EG' || x == 'ar-EG', orElse: () => ids.firstWhere((x) => x.startsWith('ar'), orElse: () => 'ar_EG'));
    }
    if (!mounted) return;
    setState(() => listening = true);
    await _stt.listen(
      onResult: _onResult,
      localeId: locale,
      listenFor: const Duration(seconds: 10),
      pauseFor: const Duration(seconds: 3),
      listenOptions: SpeechListenOptions(partialResults: true),
    );
  }

  void _onResult(SpeechRecognitionResult r) {
    if (!mounted) return;
    setState(() => heard = r.recognizedWords);
    if (r.finalResult) {
      final msg = app.connected ? (askHook?.call(r.recognizedWords) ?? runVoiceCommand(r.recognizedWords)) : 'مش متصل بالسيرفر';
      setState(() {
        result = msg;
        listening = false;
      });
    }
  }

  @override
  void dispose() {
    _stt.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          GestureDetector(
            onTap: listening ? () => _stt.stop() : _start,
            child: CircleAvatar(
              radius: 38,
              backgroundColor: listening ? kRed : kGreen,
              child: Icon(listening ? Icons.graphic_eq : Icons.mic, size: 36, color: Colors.white),
            ),
          ),
          const SizedBox(height: 12),
          Text(listening ? 'بسمعك...' : 'دوس على المايك واتكلم', style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 10),
          Text(heard.isEmpty ? '' : '"$heard"', textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          if (result.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(result, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, color: kGreen)),
          ],
          const SizedBox(height: 14),
          const Text('قول مثلاً: "شغّل نور الصالة" · "اطفي المروحة" · "افتح الباب" · "اطفي كله" · "الحرارة كام"',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.white38, height: 1.6)),
        ]),
      ),
    );
  }
}

/// يفتح الأوامر الصوتية من أي مكان (من الرئيسية مثلاً)
void openVoice(BuildContext context) => showModalBottomSheet(context: context, builder: (_) => const _VoiceSheet());
