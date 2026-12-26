import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../app_state.dart';
import '../hub/hub_state.dart';
import 'flash_screen.dart';

/// مصمم المشاريع: نفس صفحة الويب (assets/designer) جوه WebView
/// والصفحة بتكلم الأبلكيشن عن طريق قناة SmartNodeApp
class DesignerScreen extends StatefulWidget {
  const DesignerScreen({super.key});

  /// يفتح مشروع من "مشاريعي" (بنفس الإجابات لو اتعمل قبل كده)
  static void openProject(String id, String board) {
    final js = 'window.openProjectFromApp && openProjectFromApp(${jsonEncode(id)}, ${jsonEncode(board)});';
    final st = _DesignerScreenState._current;
    if (st != null && st._ready) {
      st._web.runJavaScript(js);
    } else {
      _DesignerScreenState._pendingOpen = js;
    }
  }

  @override
  State<DesignerScreen> createState() => _DesignerScreenState();
}

class _DesignerScreenState extends State<DesignerScreen> with AutomaticKeepAliveClientMixin {
  late final WebViewController _web;
  static String? _pendingOpen;
  static _DesignerScreenState? _current;
  bool _ready = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _current = this;
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF0F1419))
      ..addJavaScriptChannel('SmartNodeApp', onMessageReceived: (m) => _onMessage(m.message))
      ..setNavigationDelegate(NavigationDelegate(
        onPageFinished: (_) {
          _web.runJavaScript('window.SN_FLASH_URL = ${jsonEncode(app.settings.flashUrl)};');
          if (_pendingOpen != null) {
            _web.runJavaScript(_pendingOpen!);
            _pendingOpen = null;
          }
          _ready = true;
        },
        onNavigationRequest: (req) {
          if (req.url.startsWith('http')) {
            launchUrl(Uri.parse(req.url), mode: LaunchMode.externalApplication);
            return NavigationDecision.prevent;
          }
          return NavigationDecision.navigate;
        },
      ))
      ..loadFlutterAsset('assets/designer/index.html');
  }

  Future<void> _onMessage(String raw) async {
    Map<String, dynamic> m;
    try {
      m = jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    switch (m['action']) {
      case 'copy':
        await Clipboard.setData(ClipboardData(text: '${m['text']}'));
        _toast('اتنسخ');
      case 'saveFile':
        final dir = await getTemporaryDirectory();
        final f = File('${dir.path}/${m['name']}');
        await f.writeAsString('${m['content']}');
        await Share.shareXFiles([XFile(f.path)], text: '${m['name']}');
      case 'openUrl':
        final url = '${m['url']}';
        // صور جوجل والأسعار بتفتح جوه الأبلكيشن، والباقي في المتصفح
        await launchUrl(Uri.parse(url), mode: url.contains('google.com/search') ? LaunchMode.inAppBrowserView : LaunchMode.externalApplication);
      case 'flash':
        if (mounted) await Navigator.of(context).push(MaterialPageRoute(builder: (_) => FlashScreen(request: m)));
      case 'projectSaved':
        hub.addProject(m);
      case 'sendConfig':
        if (m['config'] is Map<String, dynamic>) await _pickDevice(m['config'] as Map<String, dynamic>, '${m['project'] ?? ''}');
    }
  }

  void _toast(String t) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _pickDevice(Map<String, dynamic> config, String project) async {
    final list = app.sortedDevices.where((d) => d.kind == DeviceKind.smartnode).toList();
    if (list.isEmpty) {
      _toast('مفيش أجهزة SmartNode متصلة. احرق البوردة ووصّلها بنفس السيرفر الأول.');
      return;
    }
    final d = await showModalBottomSheet<Device>(
      context: context,
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          Padding(padding: const EdgeInsets.all(16), child: Text('ابعت "$project" لأنهي جهاز؟', style: const TextStyle(fontWeight: FontWeight.w700))),
          for (final dev in list)
            ListTile(
              leading: Icon(Icons.memory, color: dev.online == true ? Colors.greenAccent : Colors.white38),
              title: Text(dev.name),
              subtitle: Text('${dev.chip} · ${dev.online == true ? 'متصل' : 'مش متصل'}'),
              onTap: () => Navigator.pop(c, dev),
            ),
        ]),
      ),
    );
    if (d == null || !mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تأكيد'),
        content: Text('المكونات والأوامر اللي على "${d.name}" هتتبدّل بالمشروع الجديد، والجهاز هيعيد التشغيل. اتأكد إن التوصيل نفس اللي في الرسمة.'),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('ابعت'))],
      ),
    );
    if (ok == true) {
      app.sendConfig(d, config);
      _toast('اتبعت لـ ${d.name}');
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return WebViewWidget(controller: _web);
  }
}
