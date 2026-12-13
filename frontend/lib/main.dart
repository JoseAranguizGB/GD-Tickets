// Muestra la página inicial y comprueba la conexión con la API del mismo origen.
import 'dart:js_interop';

import 'package:flutter/material.dart';

@JS('fetch')
external JSPromise<_Response> _fetch(JSString url);

extension type _Response(JSObject _) implements JSObject {
  external bool get ok;
  external JSPromise<JSString> text();
}

Future<bool> _checkApi() async {
  final response = await _fetch('/api/health'.toJS).toDart;
  if (!response.ok) return false;
  final body = await response.text().toDart;
  return body.toDart == '{"status":"ok"}';
}

void main() => runApp(const GdTicketsApp());

class GdTicketsApp extends StatefulWidget {
  const GdTicketsApp({super.key});

  @override
  State<GdTicketsApp> createState() => _GdTicketsAppState();
}

class _GdTicketsAppState extends State<GdTicketsApp> {
  late Future<bool> _connection = _checkApi();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GD-Tickets',
      theme: ThemeData(colorSchemeSeed: const Color(0xFF006B91)),
      home: Scaffold(
        appBar: AppBar(title: const Text('GD-Tickets')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: FutureBuilder<bool>(
              future: _connection,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const CircularProgressIndicator(
                    semanticsLabel: 'Comprobando conexión',
                  );
                }

                final connected = snapshot.data == true;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      connected ? 'API conectada' : 'API no disponible',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    if (!connected)
                      TextButton(
                        onPressed: () {
                          setState(() => _connection = _checkApi());
                        },
                        child: const Text('Reintentar'),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
