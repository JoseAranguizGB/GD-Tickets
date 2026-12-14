// Edita la ficha, conserva el correo original y administra relaciones entre tickets.
import 'dart:convert';

import 'package:flutter/material.dart';

import 'operations_api.dart';
import 'ticket_close_dialog.dart';

const _statuses = {
  'open': 'Sin asignar',
  'pending': 'Pendiente',
  'in_progress': 'En atención',
};

class TicketOperationsPanel extends StatefulWidget {
  const TicketOperationsPanel({
    super.key,
    required this.ticket,
    required this.permissions,
    required this.admin,
    required this.onChanged,
  });

  final TicketData ticket;
  final Set<String> permissions;
  final bool admin;
  final ValueChanged<String?> onChanged;

  @override
  State<TicketOperationsPanel> createState() => _TicketOperationsPanelState();
}

class _TicketOperationsPanelState extends State<TicketOperationsPanel> {
  late final String _id = textField(widget.ticket, 'id');
  late Future<List<Object?>> _state = _load();
  bool _busy = false;

  Future<List<Object?>> _load() => Future.wait([
    readOperations('tickets/$_id/operations'),
    readOperations('tickets/lookups'),
  ]);

  bool _can(String grant) => widget.admin || widget.permissions.contains(grant);

  Future<void> _save(String action, TicketData data) async {
    setState(() => _busy = true);
    try {
      await writeOperations('tickets/$_id/$action', data);
      if (!mounted) return;
      setState(() => _state = _load());
      widget.onChanged(action == 'operations' ? data['title'] as String : null);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Cambios guardados.')));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(operationError(error))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _state,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const LinearProgressIndicator();
      }
      if (snapshot.hasError) {
        return TextButton(
          onPressed: () => setState(() => _state = _load()),
          child: const Text('No se pudo cargar la ficha. Reintentar'),
        );
      }
      final detail = snapshot.data![0] as TicketData;
      final options = snapshot.data![1] as TicketData;
      final fields = detail['fields'] as TicketData;
      final closure = detail['closure'] as TicketData?;
      final canClose = _can(
        closure == null ? 'tickets.close' : 'tickets.edit_close_time',
      );
      final canSolve = _can('tickets.edit_solution_time');
      final catalog = records(options['catalog']);
      final assignees = records(options['assignees']);
      final portfolio = _entry(catalog, fields['portfolioId']);
      final queue = _entry(catalog, fields['queueId']);
      final owner = _entry(assignees, fields['assigneeId']);
      final status = _entry(catalog, fields['statusId']);
      final canEdit = _can('tickets.edit');
      final contact = _can('tickets.edit_contact_time');
      final start = _can('tickets.edit_diagnosis_time');
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ficha operativa',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'Estado: ${closure != null ? 'Cerrado' : status?['name'] ?? _statuses[fields['status']] ?? 'Sin asignar'}',
          ),
          Text('Portafolio: ${portfolio?['name'] ?? 'Sin asignar'}'),
          if (portfolio != null && closure == null)
            Text(
              'Contacto: ${portfolio['contactMinutes']} min · Diagnóstico: ${portfolio['diagnosisMinutes']} min · '
              'Solución: ${portfolio['solutionMinutes']} min · ${portfolio['slaDays']} días referenciales',
            ),
          Text('Responsable: ${owner?['email'] ?? 'Sin asignar'}'),
          Text('Cola: ${queue?['name'] ?? 'Sin asignar'}'),
          Text('Área: ${detail['area'] ?? 'Sin área registrada'}'),
          Text(
            'Fecha de contacto: ${_dateLabel(context, fields['contactedAt'])}',
          ),
          Text('Fecha de inicio: ${_dateLabel(context, fields['startedAt'])}'),
          if (fields['solvedAt'] != null)
            Text(
              'Fecha de solución: ${_dateLabel(context, fields['solvedAt'])}',
            ),
          if (fields['breakStart'] != null)
            Text(
              'Colación: ${_dateLabel(context, fields['breakStart'])} a ${_dateLabel(context, fields['breakEnd'])}',
            ),
          if (textField(fields, 'breakNote').isNotEmpty)
            Text('Observación de colación: ${fields['breakNote']}'),
          if (closure != null) ...[
            Text(
              'Fecha de cierre: ${_dateLabel(context, closure['closedAt'])}',
            ),
            Text('Confirmado: ${_dateLabel(context, closure['confirmedAt'])}'),
            const SizedBox(height: 12),
            Text('Horas', style: Theme.of(context).textTheme.titleMedium),
            Text(
              'Tiempo de atención: ${_duration(closure['elapsedSeconds'] as num)}',
            ),
            Text(
              'SLA: ${_duration((closure['targetMinutes'] as num) * 60)} · ${closure['serviceName']}',
            ),
            Text(
              'Cumplimiento: ${closure['metSla'] == true ? 'Cumple' : 'No cumple'}',
            ),
          ],
          const SizedBox(height: 12),
          Text('Requerimientos', style: Theme.of(context).textTheme.titleSmall),
          SelectableText(textField(fields, 'requirements')),
          const SizedBox(height: 12),
          Text('Observaciones', style: Theme.of(context).textTheme.titleSmall),
          SelectableText(
            textField(fields, 'notes').isEmpty
                ? 'Sin observaciones'
                : textField(fields, 'notes'),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              if (canEdit || contact || start || canSolve)
                FilledButton(
                  onPressed: _busy
                      ? null
                      : () async {
                          final result = await showDialog<TicketData>(
                            context: context,
                            builder: (_) => _TicketEditor(
                              fields: fields,
                              catalog: catalog,
                              assignees: assignees,
                              canEdit: canEdit,
                              canContact: contact,
                              canStart: start,
                              canSolve: canSolve,
                              closed: closure != null,
                            ),
                          );
                          if (result != null && mounted) {
                            await _save('operations', result);
                          }
                        },
                  child: const Text('Editar ficha'),
                ),
              if (canClose)
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () async {
                          final closedAt = await showDialog<String>(
                            context: context,
                            builder: (_) => TicketCloseDialog(
                              previous: closure?['closedAt'] as String?,
                            ),
                          );
                          if (mounted && closedAt != null) {
                            await _save('closure', {
                              'revision': fields['revision'],
                              'closedAt': closedAt,
                            });
                          }
                        },
                  child: Text(
                    closure == null ? 'Cerrar ticket' : 'Corregir cierre',
                  ),
                ),
              if (widget.admin)
                OutlinedButton(
                  onPressed: () =>
                      showOperationAudit(context, 'tickets/$_id/audit'),
                  child: const Text('Historial de cambios'),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Tickets relacionados',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          for (final item in records(detail['related']))
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${formatAnnual(item)} · ${item['subject']}'),
              trailing: canEdit
                  ? IconButton(
                      tooltip: 'Quitar vínculo',
                      onPressed: _busy
                          ? null
                          : () => _save('links', {
                              'other': item['id'],
                              'add': false,
                            }),
                      icon: const Icon(Icons.link_off),
                    )
                  : null,
            ),
          if (canEdit)
            TextButton.icon(
              onPressed: _busy
                  ? null
                  : () async {
                      final other = await showDialog<String>(
                        context: context,
                        builder: (_) => _LinkDialog(current: _id),
                      );
                      if (other != null && mounted) {
                        await _save('links', {'other': other, 'add': true});
                      }
                    },
              icon: const Icon(Icons.add_link),
              label: const Text('Vincular ticket'),
            ),
        ],
      );
    },
  );
}

class _TicketEditor extends StatefulWidget {
  const _TicketEditor({
    required this.fields,
    required this.catalog,
    required this.assignees,
    required this.canEdit,
    required this.canContact,
    required this.canStart,
    required this.canSolve,
    required this.closed,
  });

  final TicketData fields;
  final List<TicketData> catalog;
  final List<TicketData> assignees;
  final bool canEdit, canContact, canStart, canSolve, closed;

  @override
  State<_TicketEditor> createState() => _TicketEditorState();
}

class _TicketEditorState extends State<_TicketEditor> {
  final _form = GlobalKey<FormState>();
  late final TicketData _data = {...widget.fields};

  Future<void> _pick(String key) async {
    final original =
        DateTime.tryParse(textField(_data, key))?.toLocal() ?? DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: original,
      firstDate: DateTime(1970),
      lastDate: DateTime(2200),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(original),
    );
    if (time == null || !mounted) return;
    setState(() {
      _data[key] = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      ).toUtc().toIso8601String();
    });
  }

  Widget _time(String label, String key, bool editable) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    subtitle: Text(_dateLabel(context, _data[key])),
    onTap: editable ? () => _pick(key) : null,
    trailing: editable && _data[key] != null
        ? IconButton(
            tooltip: 'Borrar $label',
            onPressed: () => setState(() => _data[key] = null),
            icon: const Icon(Icons.clear),
          )
        : null,
  );

  Widget _select(
    String label,
    String key,
    List<TicketData> items,
    String name,
  ) {
    final current = _data[key] as String?;
    final values = items.where(
      (item) => item['active'] == true || item['id'] == current,
    );
    return DropdownButtonFormField<String>(
      initialValue: _entry(items, current) == null ? '' : current,
      decoration: InputDecoration(labelText: label),
      isExpanded: true,
      items: [
        const DropdownMenuItem(value: '', child: Text('Sin asignar')),
        for (final item in values)
          DropdownMenuItem(
            value: item['id'] as String,
            child: Text(textField(item, name), overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (value) => _data[key] = value == '' ? null : value,
    );
  }

  Widget _field(String label, String key, int lines) => TextFormField(
    initialValue: textField(_data, key),
    decoration: InputDecoration(labelText: label),
    minLines: lines,
    maxLines: lines,
    onChanged: (value) => _data[key] = value,
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Editar ficha'),
    content: SingleChildScrollView(
      child: SizedBox(
        width: 480,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.canEdit) ...[
                _field('Título', 'title', 1),
                _field('Requerimientos', 'requirements', 3),
                _field('Observaciones', 'notes', 3),
                if (!widget.closed)
                  _select(
                    'Estado',
                    'statusId',
                    widget.catalog
                        .where((entry) => entry['kind'] == 'status')
                        .toList(),
                    'name',
                  ),
                if (!widget.closed)
                  _select(
                    'Portafolio',
                    'portfolioId',
                    widget.catalog
                        .where((entry) => entry['kind'] == 'service')
                        .toList(),
                    'name',
                  ),
                _select(
                  'Cola',
                  'queueId',
                  widget.catalog
                      .where((entry) => entry['kind'] == 'queue')
                      .toList(),
                  'name',
                ),
                _select('Responsable', 'assigneeId', [
                  for (final account in widget.assignees)
                    {
                      ...account,
                      'active':
                          account['active'] == true &&
                          account['assignable'] == true,
                    },
                ], 'email'),
              ],
              _time('Fecha de contacto', 'contactedAt', widget.canContact),
              _time('Fecha de inicio', 'startedAt', widget.canStart),
              _time('Fecha de solución', 'solvedAt', widget.canSolve),
              if (widget.canEdit) ...[
                _time('Inicio de colación', 'breakStart', true),
                _time('Fin de colación', 'breakEnd', true),
                _field('Observación de colación', 'breakNote', 2),
              ],
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState!.validate()) Navigator.pop(context, _data);
        },
        child: const Text('Guardar'),
      ),
    ],
  );
}

class _LinkDialog extends StatefulWidget {
  const _LinkDialog({required this.current});

  final String current;

  @override
  State<_LinkDialog> createState() => _LinkDialogState();
}

class _LinkDialogState extends State<_LinkDialog> {
  String _query = '';
  Future<Object?>? _results;

  void _search() => setState(
    () => _results = readOperations(
      'tickets/?query=${Uri.encodeQueryComponent(_query)}',
    ),
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Vincular ticket'),
    content: SizedBox(
      width: 450,
      height: 360,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            decoration: InputDecoration(
              labelText: 'Buscar por título, cliente o ticket',
              suffixIcon: IconButton(
                onPressed: _search,
                icon: const Icon(Icons.search),
                tooltip: 'Buscar',
              ),
            ),
            onChanged: (value) => _query = value,
            onSubmitted: (_) => _search(),
          ),
          if (_results != null)
            Flexible(
              child: FutureBuilder(
                future: _results,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const LinearProgressIndicator();
                  }
                  if (snapshot.hasError) {
                    return const Text('No se pudo buscar.');
                  }
                  final found = records(snapshot.data)
                      .where((item) => item['id'] != widget.current)
                      .toList();
                  if (found.isEmpty) return const Text('Sin resultados.');
                  return ListView(
                    shrinkWrap: true,
                    children: [
                      for (final item in found)
                        ListTile(
                          title: Text(
                            '${formatAnnual(item)} · ${item['subject']}',
                          ),
                          subtitle: Text(
                            _dateLabel(context, item['receivedAt']),
                          ),
                          onTap: () => Navigator.pop(context, item['id']),
                        ),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
    ],
  );
}

TicketData? _entry(List<TicketData> list, Object? id) {
  for (final item in list) {
    if (item['id'] == id) return item;
  }
  return null;
}

String formatAnnual(TicketData ticket) =>
    textField(ticket, 'annualNumber').padLeft(5, '0');

String monthlyCode(TicketData ticket) {
  const months = [
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic',
  ];
  return '${months[(ticket['month'] as int) - 1]}${textField(ticket, 'monthlyNumber').padLeft(3, '0')}';
}

String _duration(num value) {
  final seconds = value.ceil();
  final remainder = seconds % 60;
  return '${seconds ~/ 3600} h ${(seconds ~/ 60) % 60} min${remainder == 0 ? '' : ' $remainder s'}';
}

String _dateLabel(BuildContext context, Object? value) {
  if (value is! String) return 'Sin registrar';
  final date = DateTime.parse(value).toLocal();
  final local = MaterialLocalizations.of(context);
  return '${local.formatCompactDate(date)} ${local.formatTimeOfDay(TimeOfDay.fromDateTime(date), alwaysUse24HourFormat: true)}';
}

Future<void> showOperationAudit(BuildContext context, String path) {
  final data = readOperations(path);
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Historial de cambios'),
      content: SizedBox(
        width: 480,
        height: 420,
        child: FutureBuilder(
          future: data,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const LinearProgressIndicator();
            }
            if (snapshot.hasError) {
              return const Text('No se pudo consultar el historial.');
            }
            final events = records(snapshot.data);
            if (events.isEmpty) return const Text('Sin cambios registrados.');
            const labels = {
              'create': 'Creación',
              'update': 'Edición',
              'link': 'Vinculación',
              'unlink': 'Vínculo quitado',
              'closed': 'Cierre de ticket',
              'close_corrected': 'Corrección de cierre',
            };
            return ListView(
              shrinkWrap: true,
              children: [
                for (final item in events)
                  ExpansionTile(
                    title: Text(
                      labels[item['action']] ?? textField(item, 'action'),
                    ),
                    subtitle: Text(
                      '${item['actor']} · ${_dateLabel(context, item['date'])}',
                    ),
                    children: [
                      if (item['before'] != null)
                        SelectableText(
                          'Antes\n${const JsonEncoder.withIndent('  ').convert(item['before'])}',
                        ),
                      if (item['after'] != null)
                        SelectableText(
                          'Después\n${const JsonEncoder.withIndent('  ').convert(item['after'])}',
                        ),
                    ],
                  ),
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cerrar'),
        ),
      ],
    ),
  );
}
