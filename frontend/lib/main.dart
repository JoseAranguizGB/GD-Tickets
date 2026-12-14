// Configura el tema y abre el flujo de inicio de sesión.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'access/access_page.dart';

void main() => runApp(const GdTicketsApp());

class GdTicketsApp extends StatelessWidget {
  const GdTicketsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GD-Tickets',
      debugShowCheckedModeBanner: false,
      locale: const Locale('es', 'CL'),
      supportedLocales: const [Locale('es', 'CL')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF006B91)),
      home: const AccessPage(),
    );
  }
}
