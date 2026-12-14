// Administra jornadas, excepciones y la vista previa del tiempo hábil.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../inbox/operations_api.dart';
import '../inbox/ticket_operations.dart';

const _days = [
  'Lunes',
  'Martes',
  'Miércoles',
  'Jueves',
  'Viernes',
  'Sábado',
  'Domingo',
];
const _path = 'admin/calendar';

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  late Future<Object?> _rules = readOperations('$_path/');
  bool _saving = false;

  Future<void> _edit({required bool exception, TicketData? rule}) async {
    final data = await showDialog<TicketData>(
      context: context,
      builder: (_) => _RuleEditor(exception: exception, rule: rule),
    );
    if (!mounted || data == null) return;
    setState(() => _saving = true);
    try {
      await writeOperations(
        rule == null ? '$_path/' : '$_path/${rule['id']}',
        data,
      );
      if (mounted) _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(operationError(error))));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _reload() => setState(() => _rules = readOperations('$_path/'));

  Widget _row(TicketData rule) {
    final day = rule['weekday'] as int?;
    final hours = rule['closed'] == true
        ? 'Sin jornada'
        : '${textField(rule, 'opensAt').substring(0, 5)}–${textField(rule, 'closesAt').substring(0, 5)}';
    final description = textField(rule, 'description');
    return Card(
      child: ListTile(
        title: Text(
          day == null ? textField(rule, 'localDate') : _days[day - 1],
        ),
        subtitle: Text(
          [
            hours,
            if (rule['active'] != true) 'Inactiva',
            if (description.isNotEmpty) description,
          ].join(' · '),
        ),
        onTap: _saving ? null : () => _edit(exception: day == null, rule: rule),
        trailing: IconButton(
          tooltip: 'Historial',
          icon: const Icon(Icons.history),
          onPressed: () =>
              showOperationAudit(context, '$_path/${rule['id']}/audit'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 900),
      child: FutureBuilder(
        future: _rules,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: _reload,
                child: const Text('Reintentar carga'),
              ),
            );
          }
          final rules = records(snapshot.data);
          final weekly = rules.where((rule) => rule['weekday'] != null);
          final exceptions = rules.where((rule) => rule['localDate'] != null);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton(
                    onPressed: _saving ? null : () => _edit(exception: false),
                    child: const Text('Añadir jornada'),
                  ),
                  OutlinedButton(
                    onPressed: _saving ? null : () => _edit(exception: true),
                    child: const Text('Añadir excepción'),
                  ),
                  OutlinedButton(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => const _PreviewDialog(),
                    ),
                    child: const Text('Probar intervalo'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Jornadas semanales · hora de Santiago',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (weekly.isEmpty) const Text('Sin jornadas configuradas.'),
              for (final rule in weekly) _row(rule),
              const SizedBox(height: 16),
              Text(
                'Excepciones por fecha',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (exceptions.isEmpty)
                const Text('Sin excepciones configuradas.'),
              for (final rule in exceptions) _row(rule),
            ],
          );
        },
      ),
    ),
  );
}

class _RuleEditor extends StatefulWidget {
  const _RuleEditor({required this.exception, required this.rule});
  final bool exception;
  final TicketData? rule;

  @override
  State<_RuleEditor> createState() => _RuleEditorState();
}

class _RuleEditorState extends State<_RuleEditor> {
  final _form = GlobalKey<FormState>();
  late int? _weekday = widget.rule?['weekday'] as int?;
  late String _date = textField(widget.rule ?? {}, 'localDate');
  late bool _active = widget.rule?['active'] != false;
  late bool _closed = widget.rule?['closed'] == true;
  late String _opens = _shortTime(textField(widget.rule ?? {}, 'opensAt'));
  late String _closes = _shortTime(textField(widget.rule ?? {}, 'closesAt'));
  late String _description = textField(widget.rule ?? {}, 'description');

  static String _shortTime(String value) =>
      value.length >= 5 ? value.substring(0, 5) : '';
  static bool _time(String value) =>
      RegExp(r'^(?:[01][0-9]|2[0-3]):[0-5][0-9]$').hasMatch(value);

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_date) ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2200, 12, 31),
    );
    if (date != null && mounted) {
      setState(() => _date = date.toIso8601String().substring(0, 10));
    }
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    if (widget.exception && _date.isEmpty) {
      setState(() {});
      return;
    }
    Navigator.pop(context, {
      'weekday': widget.exception ? null : _weekday,
      'localDate': widget.exception ? _date : null,
      'active': _active,
      'closed': _closed,
      'opensAt': _closed ? null : '$_opens:00',
      'closesAt': _closed ? null : '$_closes:00',
      'description': _description,
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.exception ? 'Excepción del calendario' : 'Jornada semanal',
    ),
    content: SingleChildScrollView(
      child: SizedBox(
        width: 400,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.exception)
                FormField<String>(
                  validator: (_) =>
                      _date.isEmpty ? 'Selecciona una fecha.' : null,
                  builder: (state) => ListTile(
                    title: Text(_date.isEmpty ? 'Seleccionar fecha' : _date),
                    subtitle: state.errorText == null
                        ? null
                        : Text(state.errorText!),
                    onTap: _pickDate,
                    trailing: const Icon(Icons.calendar_today),
                  ),
                )
              else
                DropdownButtonFormField<int>(
                  initialValue: _weekday,
                  decoration: const InputDecoration(labelText: 'Día'),
                  items: [
                    for (var i = 0; i < _days.length; i++)
                      DropdownMenuItem(value: i + 1, child: Text(_days[i])),
                  ],
                  validator: (value) =>
                      value == null ? 'Selecciona un día.' : null,
                  onChanged: (value) => _weekday = value,
                ),
              TextFormField(
                initialValue: _description,
                maxLength: 240,
                decoration: const InputDecoration(labelText: 'Descripción'),
                onChanged: (value) => _description = value,
              ),
              SwitchListTile(
                title: const Text('Regla activa'),
                value: _active,
                onChanged: (value) => setState(() => _active = value),
              ),
              SwitchListTile(
                title: const Text('Sin jornada'),
                value: _closed,
                onChanged: (value) => setState(() => _closed = value),
              ),
              if (!_closed) ...[
                TextFormField(
                  initialValue: _opens,
                  decoration: const InputDecoration(
                    labelText: 'Apertura (HH:mm)',
                  ),
                  onChanged: (value) => _opens = value.trim(),
                  validator: (_) =>
                      _time(_opens) ? null : 'Ingresa una hora válida.',
                ),
                TextFormField(
                  initialValue: _closes,
                  decoration: const InputDecoration(
                    labelText: 'Cierre (HH:mm)',
                  ),
                  onChanged: (value) => _closes = value.trim(),
                  validator: (_) =>
                      _time(_closes) && _closes.compareTo(_opens) > 0
                      ? null
                      : 'El cierre debe ser posterior a la apertura.',
                ),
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
      FilledButton(onPressed: _save, child: const Text('Guardar')),
    ],
  );
}

class _PreviewDialog extends StatefulWidget {
  const _PreviewDialog();

  @override
  State<_PreviewDialog> createState() => _PreviewDialogState();
}

class _PreviewDialogState extends State<_PreviewDialog> {
  DateTime? _start;
  DateTime? _end;
  String? _result;
  bool _busy = false;

  Future<void> _pick(bool start) async {
    final current = (start ? _start : _end) ?? DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200, 12, 31),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (time == null || !mounted) return;
    final picked = DateTime(
      day.year,
      day.month,
      day.day,
      time.hour,
      time.minute,
    );
    setState(() {
      if (start) {
        _start = picked;
      } else {
        _end = picked;
      }
      _result = null;
    });
  }

  Future<void> _check() async {
    setState(() {
      _busy = true;
      _result = null;
    });
    try {
      final response = await http.post(
        Uri.base.resolve('/api/access/$_path/preview'),
        headers: {'Content-Type': 'application/json', 'X-GD-Tickets': 'web'},
        body: jsonEncode({
          'from': _start!.toUtc().toIso8601String(),
          'until': _end!.toUtc().toIso8601String(),
        }),
      );
      if (response.statusCode != 200) {
        throw OperationsError(response.statusCode);
      }
      final minutes = (jsonDecode(response.body)['minutes'] as num).round();
      if (mounted) {
        setState(
          () => _result = '${minutes ~/ 60} h ${minutes % 60} min hábiles',
        );
      }
    } catch (error) {
      if (mounted) setState(() => _result = operationError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _label(DateTime? date) {
    if (date == null) return 'Seleccionar fecha y hora';
    final local = MaterialLocalizations.of(context);
    final hour = local.formatTimeOfDay(
      TimeOfDay.fromDateTime(date),
      alwaysUse24HourFormat: true,
    );
    return '${local.formatCompactDate(date)} $hour';
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Probar intervalo'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('Selecciona fechas en la hora local de este dispositivo.'),
        ListTile(
          title: const Text('Desde'),
          subtitle: Text(_label(_start)),
          onTap: _busy ? null : () => _pick(true),
        ),
        ListTile(
          title: const Text('Hasta'),
          subtitle: Text(_label(_end)),
          onTap: _busy ? null : () => _pick(false),
        ),
        if (_result != null) Text(_result!),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cerrar'),
      ),
      FilledButton(
        onPressed: _busy || _start == null || _end == null ? null : _check,
        child: const Text('Calcular'),
      ),
    ],
  );
}
