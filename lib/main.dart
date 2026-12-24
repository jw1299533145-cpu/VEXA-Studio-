import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'features/home/home_screen.dart';

void main() => runApp(const VexaApp());

class VexaApp extends StatelessWidget {
  const VexaApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'VEXA Studio',
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: ThemeData(
          brightness: Brightness.dark,
          colorSchemeSeed: const Color(0xFF8B3DFF),
          scaffoldBackgroundColor: const Color(0xFF090A14),
        ),
        home: const HomeScreen(),
      );
}
