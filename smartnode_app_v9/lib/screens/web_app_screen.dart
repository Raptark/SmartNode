import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// أبلكيشن من السيرفر (Home Assistant، Immich ...) مفتوح جوه بيتي
class WebAppScreen extends StatefulWidget {
  final String title, url;
  final String? androidPkg;
  const WebAppScreen({super.key, required this.title, required this.url, this.androidPkg});

  @override
  State<WebAppScreen> createState() => _WebAppScreenState();
}

class _WebAppScreenState extends State<WebAppScreen> {
  late final WebViewController _web;
  int _progress = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF07111F))
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (p) => setState(() => _progress = p),
        onPageStarted: (_) => setState(() => _error = null),
        onWebResourceError: (e) {
          if (e.isForMainFrame ?? true) setState(() => _error = e.description);
        },
      ))
      ..loadRequest(Uri.parse(widget.url));
  }

  Future<void> _external() => launchUrl(Uri.parse(widget.url), mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _web.canGoBack()) {
          await _web.goBack();
        } else if (context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF07111F),
        appBar: AppBar(
          title: Text(widget.title),
          actions: [
            IconButton(tooltip: 'تحديث', onPressed: () => _web.reload(), icon: const Icon(Icons.refresh)),
            IconButton(tooltip: 'افتح في المتصفح', onPressed: _external, icon: const Icon(Icons.open_in_browser)),
          ],
          bottom: _progress < 100
              ? PreferredSize(preferredSize: const Size.fromHeight(3), child: LinearProgressIndicator(value: _progress / 100, minHeight: 3))
              : null,
        ),
        body: _error == null
            ? WebViewWidget(controller: _web)
            : Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Text('📡', style: TextStyle(fontSize: 48)),
                    const SizedBox(height: 8),
                    Text('${widget.title} مش بيرد', style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 8),
                    const Text('اتأكد إنك على واي فاي البيت (أو Tailscale شغال)، وإن الأبلكيشن متشغل على السيرفر.',
                        textAlign: TextAlign.center, style: TextStyle(color: Colors.white60)),
                    const SizedBox(height: 6),
                    Text(widget.url, textDirection: TextDirection.ltr, style: const TextStyle(color: Colors.white38, fontSize: 12)),
                    const SizedBox(height: 16),
                    Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
                      FilledButton(onPressed: () => _web.reload(), child: const Text('جرّب تاني')),
                      OutlinedButton(onPressed: _external, child: const Text('افتح في المتصفح')),
                    ]),
                  ]),
                ),
              ),
      ),
    );
  }
}
