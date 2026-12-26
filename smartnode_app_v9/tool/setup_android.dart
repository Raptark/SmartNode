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
    'android.permission.NFC', // مفتاح البوابة NFC
    'android.permission.RECEIVE_BOOT_COMPLETED', // تذكير التقرير الأسبوعي بعد إعادة التشغيل
    'android.permission.CHANGE_NETWORK_STATE', // الكلام مع نقطة واي فاي البوابة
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
  // البوابة (DoorKit): صفحة البوردة http عادي، وخدمة NFC بترد على القارئ حتى والأبلكيشن مقفول
  if (!m.contains('usesCleartextTraffic')) m = m.replaceFirst('<application', '<application android:usesCleartextTraffic="true"');
  if (!m.contains('android.hardware.nfc.hce')) {
    final i = m.indexOf('<application');
    m = m.substring(0, i) + '<uses-feature android:name="android.hardware.nfc.hce" android:required="false"/>\n    ' + m.substring(i);
  }
  // الحرق من الموبايل بكابل OTG
  if (!m.contains('android.hardware.usb.host')) {
    final i = m.indexOf('<application');
    m = m.substring(0, i) + '<uses-feature android:name="android.hardware.usb.host" android:required="false"/>\n    ' + m.substring(i);
  }
  if (!m.contains('DoorHceService')) {
    const svc = '''
        <service android:name=".DoorHceService" android:exported="true" android:permission="android.permission.BIND_NFC_SERVICE">
            <intent-filter><action android:name="android.nfc.cardemulation.action.HOST_APDU_SERVICE"/></intent-filter>
            <meta-data android:name="android.nfc.cardemulation.host_apdu_service" android:resource="@xml/apduservice"/>
        </service>
    </application>''';
    m = m.replaceFirst('</application>', svc);
  }
  // v9: مفاتيح شاشة الموبايل، وتذكير التقرير الأسبوعي
  if (!m.contains('BaytiWidget')) {
    m = m.replaceFirst('</application>', '''
        <receiver android:name=".BaytiWidget" android:exported="false" android:label="بيتي">
            <intent-filter><action android:name="android.appwidget.action.APPWIDGET_UPDATE"/></intent-filter>
            <meta-data android:name="android.appwidget.provider" android:resource="@xml/bayti_widget_info"/>
        </receiver>
        <receiver android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" android:exported="false"/>
        <receiver android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver" android:exported="false">
            <intent-filter><action android:name="android.intent.action.BOOT_COMPLETED"/><action android:name="android.intent.action.MY_PACKAGE_REPLACED"/></intent-filter>
        </receiver>
    </application>''');
  }
  manifest.writeAsStringSync(m);
  print('✔ AndroidManifest.xml: الصلاحيات واسم الأبلكيشن وخدمة NFC');

  // ---------------------------------------------------------------- 1.5) ملفات أندرويد بتاعة مفتاح البوابة
  final main = Directory('android/app/src/main');
  final act = main.listSync(recursive: true).whereType<File>().firstWhere((f) => f.path.endsWith('MainActivity.kt'), orElse: () => File(''));
  if (act.path.isEmpty) {
    stderr.writeln('⚠ مش لاقي MainActivity.kt');
  } else {
    final pkg = RegExp(r'package\s+([\w.]+)').firstMatch(act.readAsStringSync())!.group(1)!;
    for (final n in ['MainActivity', 'DoorKey', 'DoorHceService', 'BaytiWidget']) {
      final src = File('tool/android_src/$n.kt').readAsStringSync().replaceFirst('__PKG__', pkg);
      File('${act.parent.path}/$n.kt').writeAsStringSync(src);
    }
    final jdir = Directory('${main.path}/java/${pkg.replaceAll('.', '/')}')..createSync(recursive: true);
    File('${jdir.path}/MqttLite.java').writeAsStringSync(File('tool/android_src/MqttLite.java').readAsStringSync().replaceFirst('__PKG__', pkg));
    const res = {'bayti_widget.xml': 'layout', 'bayti_widget_info.xml': 'xml', 'bayti_widget_bg.xml': 'drawable', 'bayti_key_bg.xml': 'drawable', 'bayti_styles.xml': 'values'};
    res.forEach((f, dir) {
      Directory('${main.path}/res/$dir').createSync(recursive: true);
      File('tool/android_src/$f').copySync('${main.path}/res/$dir/$f');
    });
    Directory('${main.path}/res/xml').createSync(recursive: true);
    File('tool/android_src/apduservice.xml').copySync('${main.path}/res/xml/apduservice.xml');
    File('tool/android_src/hce_strings.xml').copySync('${main.path}/res/values/hce_strings.xml');
    print('✔ مفتاح البوابة NFC ($pkg)');
  }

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
