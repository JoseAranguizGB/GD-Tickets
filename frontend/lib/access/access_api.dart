// Consume las operaciones de sesión y administración del mismo origen.
import 'dart:convert';

import 'package:http/http.dart' as http;

const _requestHeaders = {
  'Content-Type': 'application/json',
  'X-GD-Tickets': 'web',
};

class SessionAccount {
  const SessionAccount({
    required this.email,
    required this.role,
    required this.mustChangePassword,
    required this.permissions,
  });

  final String email;
  final String role;
  final bool mustChangePassword;
  final Set<String> permissions;
}

class OperatorAccount {
  OperatorAccount.fromJson(Map<String, dynamic> data)
    : id = data['id'] as String,
      email = data['email'] as String,
      active = data['isActive'] as bool,
      permissions = Set<String>.from(data['permissions'] as List);

  final String id;
  final String email;
  final bool active;
  final Set<String> permissions;
}

class AuditEvent {
  AuditEvent.fromJson(Map<String, dynamic> data)
    : id = data['id'] as int,
      date = DateTime.parse(data['occurredAt'] as String).toLocal(),
      actor = data['actor'] as String,
      action = data['action'] as String,
      target = data['target'] as String?,
      before = _snapshot(data['before']),
      after = _snapshot(data['after']);

  final int id;
  final DateTime date;
  final String actor;
  final String action;
  final String? target;
  final OperatorAccount? before;
  final OperatorAccount? after;

  static OperatorAccount? _snapshot(Object? data) =>
      data is Map<String, dynamic> ? OperatorAccount.fromJson(data) : null;
}

class AccessError implements Exception {
  const AccessError(this.status);
  final int status;
}

class AccessApi {
  Uri _url(String endpoint) => Uri.base.resolve('/api/access/$endpoint');

  Future<SessionAccount?> session() async =>
      _readAccount(await http.get(_url('session')));

  Future<SessionAccount?> signIn(String email, String password) async =>
      _readAccount(
        await _post('login', {'email': email, 'password': password}),
      );

  Future<void> signOut() async => _empty(await _post('logout'));

  Future<void> changePassword(String current, String replacement) async =>
      _empty(
        await _post('password', {
          'current': current,
          'replacement': replacement,
        }),
      );

  Future<List<OperatorAccount>> operators() async {
    final response = await http.get(_url('admin/operators'));
    return (_data(response, 200) as List)
        .cast<Map<String, dynamic>>()
        .map(OperatorAccount.fromJson)
        .toList();
  }

  Future<String> createOperator(String email) async {
    final response = await _post('admin/operators', {'email': email});
    return (_data(response, 201) as Map<String, dynamic>)['password'] as String;
  }

  Future<void> updateOperator(
    String id,
    bool active,
    Set<String> permissions,
  ) async {
    final response = await _post('admin/operators/$id', {
      'isActive': active,
      'permissions': permissions.toList(),
    });
    _data(response, 200);
  }

  Future<String> resetOperator(String id) async {
    final response = await _post('admin/operators/$id/reset');
    return (_data(response, 200) as Map<String, dynamic>)['password'] as String;
  }

  Future<List<AuditEvent>> audit({int? beforeId}) async {
    final uri = _url('admin/audit').replace(
      queryParameters: beforeId == null ? null : {'beforeId': '$beforeId'},
    );
    final response = await http.get(uri);
    return (_data(response, 200) as List)
        .cast<Map<String, dynamic>>()
        .map(AuditEvent.fromJson)
        .toList();
  }

  Future<http.Response> _post(String endpoint, [Map<String, Object>? body]) =>
      http.post(
        _url(endpoint),
        headers: _requestHeaders,
        body: body == null ? null : jsonEncode(body),
      );

  SessionAccount? _readAccount(http.Response response) {
    if (response.statusCode == 401) return null;
    final data = _data(response, 200) as Map<String, dynamic>;
    return SessionAccount(
      email: data['email'] as String,
      role: data['role'] as String,
      mustChangePassword: data['mustChangePassword'] as bool,
      permissions: Set<String>.from(data['permissions'] as List? ?? []),
    );
  }

  Object? _data(http.Response response, int expected) {
    if (response.statusCode != expected) throw AccessError(response.statusCode);
    return jsonDecode(utf8.decode(response.bodyBytes));
  }

  void _empty(http.Response response) {
    if (response.statusCode != 204) throw AccessError(response.statusCode);
  }
}
