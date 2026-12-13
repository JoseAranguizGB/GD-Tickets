// Configura el tema y abre el flujo de inicio de sesión.
import 'package:flutter/material.dart';

import 'access/access_page.dart';

void main() => runApp(const GdTicketsApp());

class GdTicketsApp extends StatelessWidget {
  const GdTicketsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GD-Tickets',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF006B91)),
      home: const AccessPage(),
    );
  }
}
