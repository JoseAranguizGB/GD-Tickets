// Consume las operaciones de sesión y deja la cookie bajo control del navegador.
import 'dart:convert';

import 'package:http/http.dart' as http;

const _requestHeaders = {
  'Content-Type': 'application/json',
  'X-GD-Tickets': 'web',
};

class SessionAccount {
  const SessionAccount({required this.email, required this.role});

  final String email;
  final String role;
}

class AccessApi {
  static Uri _url(String endpoint) => Uri.base.resolve('/api/access/$endpoint');

  Future<SessionAccount?> session() async =>
      _readAccount(await http.get(_url('session')));

  Future<SessionAccount?> signIn(String email, String password) async =>
      _readAccount(
        await http.post(
          _url('login'),
          headers: _requestHeaders,
          body: jsonEncode({'email': email, 'password': password}),
        ),
      );

  Future<void> signOut() async {
    final response = await http.post(_url('logout'), headers: _requestHeaders);
    if (response.statusCode != 204) {
      throw const FormatException('No se pudo cerrar la sesión.');
    }
  }

  SessionAccount? _readAccount(http.Response response) {
    if (response.statusCode == 401) return null;
    if (response.statusCode != 200) {
      throw const FormatException('Respuesta de acceso inesperada.');
    }

    final data =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    return SessionAccount(
      email: data['email'] as String,
      role: data['role'] as String,
    );
  }
}
