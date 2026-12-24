// Presenta los indicadores y filtros por fecha de recepción del tablero administrativo.
import 'package:flutter/material.dart';

import '../branding/brand.dart';
import '../inbox/operations_api.dart';
import 'ticket_export_page.dart';

enum _PeriodMode { month, year, custom }

class DashboardPage extends StatefulWidget {
  const DashboardPage({
    super.key,
    required this.email,
    required this.openTickets,
    required this.openAdmin,
    required this.changePassword,
    required this.signOut,
    required this.busy,
    required this.error,
  });

  final String email;
  final Future<void> Function() openTickets;
  final Future<void> Function() openAdmin;
  final VoidCallback changePassword;
  final VoidCallback signOut;
  final bool busy;
  final String? error;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  _PeriodMode _mode = _PeriodMode.month;
  DateTime _month = DateTime.now();
  int _year = DateTime.now().year;
  DateTimeRange? _custom;
  late Future<Object?> _data = _load();

  DateTimeRange get _range => switch (_mode) {
    _PeriodMode.month => DateTimeRange(
      start: DateTime(_month.year, _month.month),
      end: DateTime(_month.year, _month.month + 1, 0),
    ),
    _PeriodMode.year => DateTimeRange(
      start: DateTime(_year),
      end: DateTime(_year, 12, 31),
    ),
    _PeriodMode.custom => _custom!,
  };

  static String _isoDate(DateTime date) =>
      date.toIso8601String().substring(0, 10);

  Future<Object?> _load() {
    final range = _range;
    return readOperations(
      'admin/dashboard?from=${_isoDate(range.start)}&until=${_isoDate(range.end)}',
    );
  }

  void _refresh() => setState(() => _data = _load());

  void _select(_PeriodMode mode) {
    if (mode == _PeriodMode.custom && _custom == null) {
      _choose(mode);
      return;
    }
    if (mode == _mode) return;
    setState(() {
      _mode = mode;
      _data = _load();
    });
  }

  Future<void> _choose(_PeriodMode mode) async {
    final first = DateTime(1900);
    final last = DateTime(2200, 12, 31);
    switch (mode) {
      case _PeriodMode.month:
        final date = await showDatePicker(
          context: context,
          firstDate: first,
          lastDate: last,
          initialDate: _month,
          helpText: 'Selecciona un día del mes',
        );
        if (date == null || !mounted) return;
        _month = date;
      case _PeriodMode.year:
        final year = await showDialog<int>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Selecciona el año'),
            content: SizedBox(
              width: 300,
              height: 280,
              child: YearPicker(
                firstDate: first,
                lastDate: last,
                selectedDate: DateTime(_year),
                onChanged: (selected) => Navigator.pop(context, selected.year),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancelar'),
              ),
            ],
          ),
        );
        if (year == null || !mounted) return;
        _year = year;
      case _PeriodMode.custom:
        final custom = await showDateRangePicker(
          context: context,
          firstDate: first,
          lastDate: last,
          initialDateRange: _custom ?? _range,
          helpText: 'Rango de recepción',
        );
        if (custom == null || !mounted) return;
        if (custom.end.difference(custom.start) >= const Duration(days: 3660)) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Elige un intervalo menor de 10 años.'),
            ),
          );
          return;
        }
        _custom = custom;
    }
    setState(() {
      _mode = mode;
      _data = _load();
    });
  }

  Future<void> _open(Future<void> Function() route) async {
    await route();
    if (mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final range = _range;
    final labels = MaterialLocalizations.of(context);
    final periodText = switch (_mode) {
      _PeriodMode.month => labels.formatMonthYear(_month),
      _PeriodMode.year => '$_year',
      _PeriodMode.custom =>
        '${labels.formatCompactDate(range.start)} – ${labels.formatCompactDate(range.end)}',
    };

    return Scaffold(
      appBar: AppBar(
        title: const BrandTitle(),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Cuenta de ${widget.email}',
            enabled: !widget.busy,
            icon: const Icon(Icons.account_circle_outlined),
            onSelected: (action) => action == 'password'
                ? widget.changePassword()
                : widget.signOut(),
            itemBuilder: (_) => [
              PopupMenuItem(enabled: false, child: Text(widget.email)),
              const PopupMenuItem(
                value: 'password',
                child: Text('Cambiar contraseña'),
              ),
              const PopupMenuItem(value: 'exit', child: Text('Cerrar sesión')),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1060),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
              children: [
                Text(
                  'Tablero de tickets',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _open(widget.openTickets),
                      label: const Text('Tickets recibidos'),
                      icon: const Icon(Icons.inbox_outlined),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _open(widget.openAdmin),
                      label: const Text('Administración'),
                      icon: const Icon(Icons.settings_outlined),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => TicketExportPage(initialRange: range),
                        ),
                      ),
                      label: const Text('Exportar a Excel'),
                      icon: const Icon(Icons.download_outlined),
                    ),
                  ],
                ),
                if (widget.error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    widget.error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Text(
                  'Fecha de recepción',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ChoiceChip(
                      label: const Text('Mes'),
                      selected: _mode == _PeriodMode.month,
                      onSelected: (_) => _select(_PeriodMode.month),
                    ),
                    ChoiceChip(
                      label: const Text('Año'),
                      selected: _mode == _PeriodMode.year,
                      onSelected: (_) => _select(_PeriodMode.year),
                    ),
                    ChoiceChip(
                      label: const Text('Rango'),
                      selected: _mode == _PeriodMode.custom,
                      onSelected: (_) => _select(_PeriodMode.custom),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _choose(_mode),
                      label: Text(periodText),
                      icon: const Icon(Icons.date_range),
                    ),
                    IconButton(
                      onPressed: _refresh,
                      icon: const Icon(Icons.refresh),
                      tooltip: 'Actualizar indicadores',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FutureBuilder<Object?>(
                  future: _data,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const LinearProgressIndicator();
                    }
                    if (snapshot.hasError) {
                      return Card(
                        child: ListTile(
                          title: Text(operationError(snapshot.error!)),
                          trailing: TextButton(
                            onPressed: _refresh,
                            child: const Text('Reintentar'),
                          ),
                        ),
                      );
                    }
                    return _Indicators(data: snapshot.data! as TicketData);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Indicators extends StatelessWidget {
  const _Indicators({required this.data});
  final TicketData data;

  @override
  Widget build(BuildContext context) {
    final total = data['total'] as int;
    final met = data['metSla'] as int;
    final missed = data['missedSla'] as int;
    final evaluated = met + missed;
    final states = records(data['byState']);
    final labels = MaterialLocalizations.of(context);
    String count(String key) => labels.formatDecimal(data[key] as int);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 750 ? 3 : 2;
            final width = (constraints.maxWidth - 12 * (columns - 1)) / columns;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _Kpi(width: width, label: 'Recibidos', value: count('total')),
                _Kpi(width: width, label: 'Sin cerrar', value: count('open')),
                _Kpi(width: width, label: 'Cerrados', value: count('closed')),
                _Kpi(width: width, label: 'Cumple SLA', value: count('metSla')),
                _Kpi(
                  width: width,
                  label: 'No cumple SLA',
                  value: count('missedSla'),
                ),
                _Kpi(
                  width: width,
                  label: 'Cumplimiento',
                  value: evaluated == 0
                      ? '—'
                      : '${(met * 100 / evaluated).toStringAsFixed(1).replaceAll('.', ',')} %',
                  note: evaluated == 0
                      ? 'Sin cierres evaluados'
                      : evaluated == 1
                      ? 'De 1 cierre evaluado'
                      : 'De ${labels.formatDecimal(evaluated)} cierres evaluados',
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        Text(
          'Tickets por estado',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        if (states.isEmpty)
          const Text('No se recibieron tickets en el período seleccionado.'),
        for (final state in states)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        state['name'] == 'Cerrado' && state['closed'] == false
                            ? 'Cerrado (estado operativo)'
                            : textField(state, 'name'),
                      ),
                    ),
                    Text(labels.formatDecimal(state['count'] as int)),
                  ],
                ),
                const SizedBox(height: 5),
                LinearProgressIndicator(
                  value: (state['count'] as int) / total,
                  semanticsLabel: 'Proporción del total recibido',
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi({
    required this.width,
    required this.label,
    required this.value,
    this.note,
  });

  final double width;
  final String label, value;
  final String? note;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 4),
            Text(value, style: Theme.of(context).textTheme.headlineSmall),
            if (note != null)
              Text(note!, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    ),
  );
}
