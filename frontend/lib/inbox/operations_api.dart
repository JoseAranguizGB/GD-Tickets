// Centraliza las solicitudes de ficha y catálogos al backend del mismo origen.
import 'dart:convert';

import 'package:http/http.dart' as http;

typedef TicketData = Map<String, dynamic>;

class OperationsError implements Exception {
  const OperationsError(this.code, [this.reason]);
  final String? reason;

  final int code;
}

Future<Object?> readOperations(String path) async {
  final response = await http.get(Uri.base.resolve('/api/access/$path'));
  if (response.statusCode != 200) throw OperationsError(response.statusCode);
  return jsonDecode(utf8.decode(response.bodyBytes));
}

Future<void> writeOperations(String path, TicketData data) async {
  final response = await http.post(
    Uri.base.resolve('/api/access/$path'),
    headers: {'Content-Type': 'application/json', 'X-GD-Tickets': 'web'},
    body: jsonEncode(data),
  );
  if (![200, 201, 204].contains(response.statusCode)) {
    String? reason;
    if (response.body.isNotEmpty &&
        (response.headers['content-type'] ?? '').contains('application/json')) {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is Map<String, dynamic> && data['error'] is String) {
        reason = data['error'] as String;
      }
    }
    throw OperationsError(response.statusCode, reason);
  }
}

List<TicketData> records(Object? value) => (value as List).cast<TicketData>();
String textField(TicketData item, String key) => item[key]?.toString() ?? '';

String operationError(Object error) => switch (error) {
  OperationsError(reason: 'missing_service') =>
    'Selecciona un portafolio con tiempo de solución para cerrar.',
  OperationsError(reason: 'missing_calendar') =>
    'Configura al menos una jornada activa para cerrar.',
  OperationsError(reason: 'invalid_close') => 'La fecha de cierre debe estar entre la última fecha registrada y el momento actual.',
  OperationsError(code: 400) =>
    'Revisa los campos, las fechas y el estado de las opciones seleccionadas.',
  OperationsError(code: 401) || OperationsError(code: 403) =>
    'La sesión venció o tu cuenta no tiene el permiso necesario.',
  OperationsError(code: 409) => 'Ya existe ese registro o alguien guardó cambios antes. Actualiza e inténtalo nuevamente.',
  _ => 'No se pudo completar la operación.',
};
