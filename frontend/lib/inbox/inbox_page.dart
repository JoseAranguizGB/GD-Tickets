// Muestra los tickets recibidos y permite abrir sus adjuntos autorizados.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

import 'operations_api.dart';
import 'ticket_operations.dart';

class InboxPage extends StatefulWidget {
  const InboxPage({super.key, required this.permissions, required this.admin});

  final Set<String> permissions;
  final bool admin;

  @override
  State<InboxPage> createState() => _InboxPageState();
}

class _InboxPageState extends State<InboxPage> {
  int _offset = 0;
  String _query = '';
  final _search = TextEditingController();
  late Future<List<TicketData>> _tickets = _load();
  late Future<Object?> _sync = _read('/sync-status');

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _submitSearch() {
    _query = _search.text.trim();
    _page(0);
  }

  Future<List<TicketData>> _load() async => records(
    await _read('/?offset=$_offset&query=${Uri.encodeQueryComponent(_query)}'),
  );

  void _page(int offset) => setState(() {
    _offset = offset;
    _tickets = _load();
    _sync = _read('/sync-status');
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Tickets recibidos'),
      actions: [
        IconButton(
          tooltip: 'Actualizar bandeja y estado',
          onPressed: () => _page(0),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: _SyncStatus(future: _sync),
            ),
            Expanded(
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
                      TextField(
                        controller: _search,
                        decoration: InputDecoration(
                          labelText: 'Buscar título, cliente o ticket',
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            tooltip: 'Buscar',
                            onPressed: _submitSearch,
                            icon: const Icon(Icons.search),
                          ),
                        ),
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _submitSearch(),
                      ),
                      const SizedBox(height: 12),
                      if (tickets.isEmpty)
                        Text(
                          _offset == 0
                              ? 'Todavía no hay tickets recibidos.'
                              : 'No hay más tickets.',
                        ),
                      for (final ticket in tickets)
                        Card(
                          child: ListTile(
                            title: Text(
                              '${formatAnnual(ticket)} · ${_subject(ticket)}',
                            ),
                            subtitle: Text(
                              '${ticket['senderEmail']} · ${_received(context, ticket)}',
                            ),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => _TicketPage(
                                  ticket: ticket,
                                  permissions: widget.permissions,
                                  admin: widget.admin,
                                  onChanged: () => _page(_offset),
                                ),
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
          ],
        ),
      ),
    ),
  );
}

class _SyncStatus extends StatelessWidget {
  const _SyncStatus({required this.future});

  final Future<Object?> future;

  @override
  Widget build(BuildContext context) => FutureBuilder<Object?>(
    future: future,
    builder: (context, snapshot) {
      final data = snapshot.connectionState == ConnectionState.done &&
              !snapshot.hasError && snapshot.data is TicketData
          ? snapshot.data as TicketData
          : null;
      final (message, icon) = switch (data?['state']) {
        'disabled' => ('Sincronización Gmail desactivada', Icons.sync_disabled),
        'waiting' => ('Esperando el primer ciclo', Icons.schedule),
        'running' => ('Sincronizando Gmail', Icons.sync),
        'succeeded' => ('Último ciclo completado', Icons.check_circle_outline),
        'interrupted' => ('Sincronización interrumpida · reintento automático', Icons.error_outline),
        _ => snapshot.connectionState != ConnectionState.done
            ? ('Consultando estado de Gmail', Icons.hourglass_empty)
            : ('Estado de Gmail no disponible', Icons.info_outline),
      };
      String? detail;
      final rawDate = data?['lastSuccessfulAt'];
      final last = rawDate is String ? DateTime.tryParse(rawDate)?.toLocal() : null;
      if (last != null) {
        final local = MaterialLocalizations.of(context);
        detail = 'Último ciclo correcto: ${local.formatShortDate(last)} '
            '${local.formatTimeOfDay(TimeOfDay.fromDateTime(last))} · '
            '${data?['lastInserted'] ?? 0} nuevos';
      } else if (data?['state'] == 'disabled') {
        detail = 'Los tickets guardados siguen disponibles.';
      }
      return Card(
        margin: EdgeInsets.zero,
        child: ListTile(
          leading: Icon(icon),
          title: Text(message),
          subtitle: detail == null ? null : Text(detail),
        ),
      );
    },
  );
}

class _TicketPage extends StatefulWidget {
  const _TicketPage({
    required this.ticket,
    required this.permissions,
    required this.admin,
    required this.onChanged,
  });

  final TicketData ticket;
  final Set<String> permissions;
  final bool admin;
  final VoidCallback onChanged;

  @override
  State<_TicketPage> createState() => _TicketPageState();
}

class _TicketPageState extends State<_TicketPage> {
  late final String _id = widget.ticket['id'] as String;
  late final Future<Object?> _detail = _read('/$_id');
  String? _editedTitle;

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
    appBar: AppBar(title: Text('Ticket ${formatAnnual(widget.ticket)}')),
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
                  _editedTitle ?? _subject(ticket),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                SelectableText(
                  '${ticket['senderName']} <${ticket['senderEmail']}>',
                ),
                Text('Número: ${monthlyCode(ticket)}'),
                Text(
                  'Creado en cuenta Soporte TI: ${_received(context, ticket)}',
                ),
                const SizedBox(height: 24),
                TicketOperationsPanel(
                  ticket: ticket,
                  permissions: widget.permissions,
                  admin: widget.admin,
                  onChanged: (title) {
                    if (title != null) {
                      setState(
                        () => _editedTitle = title.isEmpty
                            ? '(Sin asunto)'
                            : title,
                      );
                    }
                    widget.onChanged();
                  },
                ),
                const Divider(),
                ExpansionTile(
                  title: const Text('Correo original'),
                  children: [
                    SelectableText(
                      '${(data['ticket'] as TicketData)['subject']}',
                    ),
                    SelectableText(data['body'] as String),
                  ],
                ),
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
