// Selecciona el período, las columnas y el orden antes de descargar el respaldo.
import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

import '../inbox/operations_api.dart';

class TicketExportPage extends StatefulWidget {
  const TicketExportPage({super.key, required this.initialRange});

  final DateTimeRange initialRange;

  @override
  State<TicketExportPage> createState() => _TicketExportPageState();
}

class _TicketExportPageState extends State<TicketExportPage> {
  late DateTimeRange _range = widget.initialRange;
  List<TicketData> _columns = [];
  final Set<String> _selected = {};
  bool _loading = true;
  bool _busy = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _loadColumns();
  }

  Future<void> _loadColumns() async {
    try {
      final columns = records(await readOperations('admin/export/columns'));
      if (!mounted) return;
      setState(() {
        _columns = columns;
        _selected.addAll(columns.map((column) => textField(column, 'key')));
        _error = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  static String _date(DateTime date) => date.toIso8601String().substring(0, 10);

  Future<void> _chooseRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200, 12, 31),
      initialDateRange: _range,
      helpText: 'Fecha de recepción',
    );
    if (picked == null || !mounted) return;
    final start = DateTime.utc(
      picked.start.year,
      picked.start.month,
      picked.start.day,
    );
    final end = DateTime.utc(picked.end.year, picked.end.month, picked.end.day);
    if (end.difference(start).inDays >= 3660) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Elige un intervalo de menos de 3660 días entre sus extremos.',
          ),
        ),
      );
      return;
    }
    setState(() => _range = picked);
  }

  void _move(int index, int change) => setState(() {
    final column = _columns.removeAt(index);
    _columns.insert(index + change, column);
  });

  Future<void> _export() async {
    setState(() => _busy = true);
    try {
      final from = _date(_range.start);
      final until = _date(_range.end);
      final response = await http.post(
        Uri.base.resolve('/api/access/admin/export'),
        headers: {'Content-Type': 'application/json', 'X-GD-Tickets': 'web'},
        body: jsonEncode({
          'from': from,
          'until': until,
          'columns': [
            for (final column in _columns)
              if (_selected.contains(column['key'])) column['key'],
          ],
        }),
      );
      if (!mounted) return;
      if (response.statusCode != 200) {
        throw OperationsError(response.statusCode);
      }
      final blob = web.Blob(
        [response.bodyBytes.toJS].toJS,
        web.BlobPropertyBag(
          type: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        ),
      );
      final url = web.URL.createObjectURL(blob);
      try {
        web.HTMLAnchorElement()
          ..href = url
          ..download = 'GD-Tickets_${from}_$until.xlsx'
          ..click();
      } finally {
        Future<void>.delayed(
          const Duration(seconds: 2),
          () => web.URL.revokeObjectURL(url),
        );
      }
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
  Widget build(BuildContext context) {
    final local = MaterialLocalizations.of(context);
    final from = local.formatCompactDate(_range.start);
    final until = local.formatCompactDate(_range.end);
    return Scaffold(
      appBar: AppBar(title: const Text('Exportar a Excel')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: _loading
                ? const CircularProgressIndicator()
                : _error != null
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(operationError(_error!)),
                      TextButton(
                        onPressed: () {
                          setState(() => _loading = true);
                          _loadColumns();
                        },
                        child: const Text('Reintentar'),
                      ),
                    ],
                  )
                : Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton.icon(
                                onPressed: _busy ? null : _chooseRange,
                                icon: const Icon(Icons.date_range),
                                label: Text('$from – $until'),
                              ),
                              TextButton(
                                onPressed: _busy
                                    ? null
                                    : () => setState(
                                        () => _selected.addAll(
                                          _columns.map(
                                            (column) =>
                                                textField(column, 'key'),
                                          ),
                                        ),
                                      ),
                                child: const Text('Seleccionar todas'),
                              ),
                              TextButton(
                                onPressed: _busy || _selected.isEmpty
                                    ? null
                                    : () => setState(_selected.clear),
                                child: const Text('Quitar selección'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Expanded(
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: _columns.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final column = _columns[index];
                            final key = textField(column, 'key');
                            final label = textField(column, 'label');
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Checkbox(
                                semanticLabel: 'Incluir $label',
                                value: _selected.contains(key),
                                onChanged: _busy
                                    ? null
                                    : (checked) => setState(() {
                                        if (checked == true) {
                                          _selected.add(key);
                                        } else {
                                          _selected.remove(key);
                                        }
                                      }),
                              ),
                              title: Text(label),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Subir $label',
                                    onPressed: _busy || index == 0
                                        ? null
                                        : () => _move(index, -1),
                                    icon: const Icon(Icons.arrow_upward),
                                  ),
                                  IconButton(
                                    tooltip: 'Bajar $label',
                                    onPressed:
                                        _busy || index == _columns.length - 1
                                        ? null
                                        : () => _move(index, 1),
                                    icon: const Icon(Icons.arrow_downward),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: FilledButton.icon(
                          onPressed: _busy || _selected.isEmpty
                              ? null
                              : _export,
                          icon: const Icon(Icons.download_outlined),
                          label: Text(
                            _busy
                                ? 'Generando…'
                                : 'Descargar XLSX (${_selected.length} columnas)',
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
