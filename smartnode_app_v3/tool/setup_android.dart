// بيظبط مشروع أندرويد بعد `flutter create .`
// التشغيل (من فولدر smartnode_app):   dart run tool/setup_android.dart
//
// بيعمل 3 حاجات:
//  1) يضيف صلاحيات النت والإشعارات في AndroidManifest.xml ، ويغيّر اسم الأبلكيشن لـ "بيتي"
//  2) يفعّل desugaring في build.gradle (مكتبة الإشعارات محتاجاه)
//  3) يتأكد إن ملفات المصمم موجودة في assets/designer
import 'dart:io';

void main() {
  final manifest = File('android/app/src/main/AndroidManifest.xml');
  if (!manifest.existsSync()) {
    stderr.writeln('مش لاقي فولدر android. شغّل الأول:  flutter create --org com.smartnode --project-name smartnode_app --platforms android .');
    exit(1);
  }

  // ---------------------------------------------------------------- 1) Manifest
  var m = manifest.readAsStringSync();
  const perms = [
    'android.permission.INTERNET',
    'android.permission.ACCESS_NETWORK_STATE',
    'android.permission.POST_NOTIFICATIONS',
    'android.permission.VIBRATE',
    'android.permission.CAMERA', // مسح كود البيت واللوحة
    'android.permission.RECORD_AUDIO', // الأوامر الصوتية
  ];
  final missing = perms.where((p) => !m.contains('"$p"')).toList();
  if (missing.isNotEmpty) {
    final lines = missing.map((p) => '    <uses-permission android:name="$p"/>\n').join();
    final i = m.indexOf('<application');
    m = m.substring(0, i) + lines + '    ' + m.substring(i);
  }
  m = m.replaceFirst(RegExp(r'android:label="[^"]*"'), 'android:label="بيتي"');
  // أندرويد 11 وأحدث: لازم نعلن إننا بنستخدم خدمة التعرف على الكلام
  if (!m.contains('android.speech.RecognitionService')) {
    const q = '        <intent>\n            <action android:name="android.speech.RecognitionService"/>\n        </intent>\n';
    if (m.contains('<queries>')) {
      m = m.replaceFirst('<queries>', '<queries>\n$q');
    } else {
      m = m.replaceFirst('</manifest>', '    <queries>\n$q    </queries>\n</manifest>');
    }
  }
  manifest.writeAsStringSync(m);
  print('✔ AndroidManifest.xml: الصلاحيات واسم الأبلكيشن');

  // ---------------------------------------------------------------- 2) Gradle desugaring
  final kts = File('android/app/build.gradle.kts');
  final groovy = File('android/app/build.gradle');
  if (kts.existsSync()) {
    var g = kts.readAsStringSync();
    if (!g.contains('isCoreLibraryDesugaringEnabled')) {
      if (g.contains('compileOptions {')) {
        g = g.replaceFirst('compileOptions {', 'compileOptions {\n        isCoreLibraryDesugaringEnabled = true');
      } else {
        g = g.replaceFirst('android {', 'android {\n    compileOptions {\n        isCoreLibraryDesugaringEnabled = true\n    }');
      }
    }
    if (!g.contains('desugar_jdk_libs')) {
      g += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n';
    }
    // فحص lint بيوقع مع بعض إصدارات Java، ومش لازم للـ APK
    if (!g.contains('checkReleaseBuilds')) {
      g = g.replaceFirst('android {', 'android {\n    lint {\n        checkReleaseBuilds = false\n        abortOnError = false\n    }');
    }
    kts.writeAsStringSync(g);
    print('✔ build.gradle.kts: desugaring');
  } else if (groovy.existsSync()) {
    var g = groovy.readAsStringSync();
    if (!g.contains('coreLibraryDesugaringEnabled')) {
      if (g.contains('compileOptions {')) {
        g = g.replaceFirst('compileOptions {', 'compileOptions {\n        coreLibraryDesugaringEnabled true');
      } else {
        g = g.replaceFirst('android {', 'android {\n    compileOptions {\n        coreLibraryDesugaringEnabled true\n    }');
      }
    }
    if (!g.contains('desugar_jdk_libs')) {
      g += "\ndependencies {\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'\n}\n";
    }
    if (!g.contains('checkReleaseBuilds')) {
      g = g.replaceFirst('android {', 'android {\n    lint {\n        checkReleaseBuilds false\n        abortOnError false\n    }');
    }
    groovy.writeAsStringSync(g);
    print('✔ build.gradle: desugaring');
  } else {
    stderr.writeln('⚠ مش لاقي android/app/build.gradle. فعّل desugaring بإيدك (شوف README).');
  }

  // ---------------------------------------------------------------- 3) المصمم
  if (!File('assets/designer/index.html').existsSync()) {
    stderr.writeln('⚠ ملفات المصمم مش موجودة في assets/designer. انسخ فولدر designer كله جواه.');
  } else {
    print('✔ ملفات المصمم موجودة');
  }
  print('\nخلصت. دلوقتي:  flutter pub get  ثم  flutter run');
}
