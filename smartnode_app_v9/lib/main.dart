import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_state.dart';
import 'hub/hub_state.dart';
import 'screens/home_shell.dart';
import 'smart.dart';

// ألوان التصميم: زجاجي على خلفية كحلي، وأخضر وأزرق مبهجين
const kGreen = Color(0xFF16C062);
const kBlue = Color(0xFF0B5FD9);
const kOrange = Color(0xFFF2683C);
const kBg = Color(0xFF07111F);
const kSheet = Color(0xFF0F1D30);
const kCard = Color(0x14FFFFFF);
const kCard2 = Color(0x1CFFFFFF);
const kLine = Color(0x22FFFFFF);
const kRed = Color(0xFFFF5A5F);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false; // خط Cairo جوه الأبلكيشن نفسه: بيشتغل من غير نت
  await app.init();
  await hub.load();
  await smart.load();
  runApp(const SmartNodeApp());
}

/// الخلفية: كحلي فيه بقع ألوان ناعمة (أزرق فوق، وأخضر على الجنب، وبرتقالي تحت)
class GlassBackground extends StatelessWidget {
  final Widget child;
  const GlassBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: kBg,
      child: Stack(children: [
        Positioned(top: -160, right: -120, child: _blob(kBlue, 380, .45)),
        Positioned(top: 220, left: -170, child: _blob(kGreen, 340, .30)),
        Positioned(bottom: -180, left: 40, child: _blob(kOrange, 360, .20)),
        Positioned.fill(child: child),
      ]),
    );
  }

  Widget _blob(Color c, double size, double a) => IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [c.withValues(alpha: a), c.withValues(alpha: 0)])),
        ),
      );
}

class SmartNodeApp extends StatelessWidget {
  /// للاختبارات وصور الشرح: شاشة بدل الرئيسية
  final Widget? home;
  const SmartNodeApp({super.key, this.home});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(seedColor: kGreen, brightness: Brightness.dark, surface: kSheet, primary: kGreen, secondary: kBlue);
    final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: Brightness.dark);
    final radius = BorderRadius.circular(16);
    return MaterialApp(
      title: 'بيتي',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => GlassBackground(child: child ?? const SizedBox()),
      theme: base.copyWith(
        textTheme: GoogleFonts.cairoTextTheme(base.textTheme).apply(fontFamilyFallback: const ['NotoColorEmoji']),
        scaffoldBackgroundColor: Colors.transparent,
        canvasColor: kSheet,
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: false,
          titleTextStyle: GoogleFonts.cairo(fontSize: 21, fontWeight: FontWeight.w800, color: Colors.white),
        ),
        cardTheme: CardThemeData(color: kCard, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: kLine))),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: const Color(0xE00F1D30),
          indicatorColor: kGreen.withValues(alpha: .25),
          surfaceTintColor: Colors.transparent,
          labelTextStyle: WidgetStatePropertyAll(GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.w700)),
        ),
        bottomSheetTheme: const BottomSheetThemeData(backgroundColor: kSheet, surfaceTintColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26)))),
        dialogTheme: DialogThemeData(backgroundColor: kSheet, surfaceTintColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
        snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: kSheet, contentTextStyle: GoogleFonts.cairo(color: Colors.white), shape: RoundedRectangleBorder(borderRadius: radius)),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0x33000000),
          isDense: true,
          border: OutlineInputBorder(borderRadius: radius, borderSide: const BorderSide(color: kLine)),
          enabledBorder: OutlineInputBorder(borderRadius: radius, borderSide: const BorderSide(color: kLine)),
          focusedBorder: OutlineInputBorder(borderRadius: radius, borderSide: const BorderSide(color: kGreen, width: 1.6)),
        ),
        filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: radius), elevation: 5, shadowColor: const Color(0x9916C062), padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14), textStyle: GoogleFonts.cairo(fontWeight: FontWeight.w800))),
        outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: radius), side: const BorderSide(color: kLine), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13))),
        floatingActionButtonTheme: FloatingActionButtonThemeData(backgroundColor: kGreen, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
        switchTheme: SwitchThemeData(trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? kGreen : null)),
      ),
      home: home ?? HomeShell(key: HomeShell.shellKey),
    );
  }
}
