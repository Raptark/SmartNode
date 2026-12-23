// بعد flutter pub get: تصليح ملف Gradle القديم بتاع usb_serial عشان يشتغل مع Android Gradle الجديد
import 'dart:io';

void main() {
  final home = Platform.environment['PUB_CACHE'] ?? '${Platform.environment['HOME']}/.pub-cache';
  final hosted = Directory('$home/hosted/pub.dev');
  if (!hosted.existsSync()) {
    stderr.writeln('⚠ مش لاقي ${hosted.path}');
    return;
  }
  for (final d in hosted.listSync().whereType<Directory>().where((d) => d.uri.pathSegments.where((s) => s.isNotEmpty).last.startsWith('usb_serial-'))) {
    final f = File('${d.path}/android/build.gradle');
    if (!f.existsSync()) continue;
    var g = f.readAsStringSync();
    print('----- ${f.path} (قبل)\n$g\n-----');
    // jcenter اتشال من Gradle، و buildscript القديم (AGP 4.1) بيبوّظ البناء: فلاتر بيوفر AGP لوحده
    g = g.replaceAll('jcenter()', 'mavenCentral()');
    g = g.replaceFirst(RegExp(r'buildscript\s*\{[\s\S]*?\n\}\n'), '');
    g = g.replaceFirst(RegExp(r'compileSdkVersion\s+\d+'), 'compileSdkVersion 36');
    final kotlin = RegExp(r'''^\s*apply plugin:\s*['"](kotlin-android|org\.jetbrains\.kotlin\.android)['"]\s*$''', multiLine: true);
    final hadKotlin = kotlin.hasMatch(g);
    g = g.replaceAll(kotlin, '');
    final lib = RegExp(r'''^\s*apply plugin:\s*['"]com\.android\.library['"]\s*$''', multiLine: true);
    if (!lib.hasMatch(g)) {
      g = "apply plugin: 'com.android.library'\n$g";
    }
    if (hadKotlin) {
      final m = lib.firstMatch(g)!;
      g = '${g.substring(0, m.end)}\napply plugin: \'kotlin-android\'${g.substring(m.end)}';
    }
    if (!g.contains('namespace')) {
      final man = File('${d.path}/android/src/main/AndroidManifest.xml');
      final pkg = man.existsSync() ? RegExp(r'package="([^"]+)"').firstMatch(man.readAsStringSync())?.group(1) : null;
      if (pkg != null) g = g.replaceFirst(RegExp(r'android\s*\{'), "android {\n    namespace '$pkg'");
    }
    f.writeAsStringSync(g);
    print('✔ اتصلّح ${f.path}\n$g');
  }
}
