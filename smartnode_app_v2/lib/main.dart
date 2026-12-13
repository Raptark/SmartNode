import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app_state.dart';
import 'screens/home_shell.dart';

const kGreen = Color(0xFF2F9E6F);
const kBg = Color(0xFF0F1419);
const kCard = Color(0xFF1A212B);
const kCard2 = Color(0xFF212A36);
const kLine = Color(0xFF2A3441);
const kRed = Color(0xFFE05252);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await app.init();
  runApp(const SmartNodeApp());
}

class SmartNodeApp extends StatelessWidget {
  const SmartNodeApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(seedColor: kGreen, brightness: Brightness.dark, surface: kBg);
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
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: kBg,
        appBarTheme: const AppBarTheme(backgroundColor: kBg, centerTitle: false),
        inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder(), isDense: true),
      ),
      home: HomeShell(key: HomeShell.shellKey),
    );
  }
}
