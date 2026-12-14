// Muestra los tickets recibidos y permite abrir sus adjuntos autorizados.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

typedef TicketData = Map<String, dynamic>;

class InboxPage extends StatefulWidget {
  const InboxPage({super.key});

  @override
  State<InboxPage> createState() => _InboxPageState();
}

class _InboxPageState extends State<InboxPage> {
  int _offset = 0;
  late Future<List<TicketData>> _tickets = _load();

  Future<List<TicketData>> _load() async =>
      (await _read('/?offset=$_offset') as List).cast<TicketData>();

  void _page(int offset) => setState(() {
    _offset = offset;
    _tickets = _load();
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Tickets recibidos'),
      actions: [
        IconButton(
          tooltip: 'Actualizar',
          onPressed: () => _page(0),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: FutureBuilder<List<TicketData>>(
          future: _tickets,
          builder: (context, state) {
            if (state.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (state.hasError) {
              return const Center(
                child: Text(
                  'No se pudieron consultar los tickets. Revisa tu sesión.',
                ),
              );
            }
            final tickets = state.data!;
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (tickets.isEmpty)
                  Text(
                    _offset == 0
                        ? 'Todavía no hay tickets recibidos.'
                        : 'No hay más tickets.',
                  ),
                for (final ticket in tickets)
                  Card(
                    child: ListTile(
                      title: Text(_subject(ticket)),
                      subtitle: Text(
                        '${ticket['senderEmail']} · ${_received(context, ticket)}',
                      ),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => _TicketPage(ticket: ticket),
                        ),
                      ),
                    ),
                  ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: _offset == 0
                          ? null
                          : () => _page(_offset - 50),
                      child: const Text('Anterior'),
                    ),
                    TextButton(
                      onPressed: tickets.length < 50
                          ? null
                          : () => _page(_offset + 50),
                      child: const Text('Siguiente'),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}

class _TicketPage extends StatefulWidget {
  const _TicketPage({required this.ticket});

  final TicketData ticket;

  @override
  State<_TicketPage> createState() => _TicketPageState();
}

class _TicketPageState extends State<_TicketPage> {
  late final String _id = widget.ticket['id'] as String;
  late final Future<Object?> _detail = _read('/$_id');

  void _download(TicketData file) {
    final url = Uri.base.resolve(
      '/api/access/tickets/$_id/files/${file['id']}',
    );
    web.HTMLAnchorElement()
      ..href = url.toString()
      ..download = file['name'] as String
      ..click();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Correo recibido')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: FutureBuilder<Object?>(
          future: _detail,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return const Center(child: Text('No se pudo cargar el correo.'));
            }
            final data = snapshot.data! as TicketData;
            final ticket = widget.ticket;
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  _subject(ticket),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                SelectableText(
                  '${ticket['senderName']} <${ticket['senderEmail']}>',
                ),
                Text(_received(context, ticket)),
                const SizedBox(height: 24),
                SelectableText(data['body'] as String),
                for (final file in (data['files'] as List).cast<TicketData>())
                  ListTile(
                    leading: const Icon(Icons.attach_file),
                    title: Text(file['name'] as String),
                    trailing: const Icon(Icons.download),
                    onTap: () => _download(file),
                  ),
              ],
            );
          },
        ),
      ),
    ),
  );
}

Future<Object?> _read(String path) async {
  final response = await http.get(Uri.base.resolve('/api/access/tickets$path'));
  if (response.statusCode != 200) {
    throw StateError('Consulta de tickets: ${response.statusCode}');
  }
  return jsonDecode(utf8.decode(response.bodyBytes));
}

String _subject(TicketData ticket) {
  final subject = ticket['subject'] as String;
  return subject.isEmpty ? '(Sin asunto)' : subject;
}

String _received(BuildContext context, TicketData ticket) {
  final date = DateTime.parse(ticket['receivedAt'] as String).toLocal();
  final localizations = MaterialLocalizations.of(context);
  return '${localizations.formatCompactDate(date)} ${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(date), alwaysUse24HourFormat: true)}';
}
