// Administra servicios SLA, colas, áreas y el registro de colaboradores.
import 'package:flutter/material.dart';

import '../inbox/operations_api.dart';
import '../inbox/ticket_operations.dart';

const _kinds = {
  'service': 'Servicios',
  'queue': 'Colas',
  'area': 'Áreas',
  'status': 'Estados',
  'collaborator': 'Colaboradores',
};

class CatalogPage extends StatefulWidget {
  const CatalogPage({super.key});

  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  String _kind = 'service';
  late Future<Object?> _items = _load();
  bool _busy = false;

  Future<Object?> _load() => readOperations('admin/catalog');

  void _reload() => setState(() => _items = _load());

  Future<void> _edit(TicketData? entry, List<TicketData> areas) async {
    final kind = _kind;
    final changes = await showDialog<TicketData>(
      context: context,
      builder: (_) => _EntryDialog(kind: kind, entry: entry, areas: areas),
    );
    if (changes == null || !mounted) return;
    setState(() => _busy = true);
    try {
      const path = 'admin/catalog';
      await writeOperations(
        entry == null ? path : '$path/${entry['id']}',
        changes,
      );
      if (mounted) {
        _reload();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Catálogo actualizado.')));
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
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 900),
      child: FutureBuilder(
        future: _items,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: _reload,
                child: const Text('Reintentar consulta'),
              ),
            );
          }
          final items = records(snapshot.data);
          final areas = items.where((item) => item['kind'] == 'area').toList();
          final visible = items.where((item) => item['kind'] == _kind).toList();
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final kind in _kinds.entries)
                    ChoiceChip(
                      label: Text(kind.value),
                      selected: _kind == kind.key,
                      onSelected: (_) => setState(() => _kind = kind.key),
                    ),
                  FilledButton.icon(
                    onPressed: _busy ? null : () => _edit(null, areas),
                    icon: const Icon(Icons.add),
                    label: const Text('Nuevo registro'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (visible.isEmpty) const Text('Sin registros.'),
              for (final item in visible)
                Card(
                  child: ListTile(
                    title: Text(
                      [item['name'], item['surname']]
                          .where((part) => part is String && part.isNotEmpty)
                          .join(' '),
                    ),
                    subtitle: Text(
                      [
                        item['active'] == true ? 'Activo' : 'Inactivo',
                        if (_kind == 'collaborator') item['email'],
                        if (_kind == 'service')
                          '${item['solutionMinutes']} min de solución',
                      ].join(' · '),
                    ),
                    onTap: _busy ? null : () => _edit(item, areas),
                    trailing: IconButton(
                      tooltip: 'Historial',
                      onPressed: () => showOperationAudit(
                        context,
                        'admin/catalog/${item['id']}/audit',
                      ),
                      icon: const Icon(Icons.history),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}

class _EntryDialog extends StatefulWidget {
  const _EntryDialog({
    required this.kind,
    required this.entry,
    required this.areas,
  });

  final String kind;
  final TicketData? entry;
  final List<TicketData> areas;

  @override
  State<_EntryDialog> createState() => _EntryDialogState();
}

class _EntryDialogState extends State<_EntryDialog> {
  final _form = GlobalKey<FormState>();
  late final TicketData _input = {
    'kind': widget.kind,
    'active': true,
    ...?widget.entry,
  };

  Widget _text(
    String key,
    String label, {
    bool requiredValue = false,
    int max = 240,
    int lines = 1,
  }) => TextFormField(
    initialValue: textField(_input, key),
    maxLength: max,
    maxLines: lines,
    decoration: InputDecoration(labelText: label, counterText: ''),
    validator: requiredValue
        ? (value) =>
              (value ?? '').trim().isEmpty ? 'Completa este campo.' : null
        : null,
    onChanged: (value) => _input[key] = value,
  );

  Widget _minutes(String key, String label, int min, int max) => TextFormField(
    initialValue: textField(_input, key),
    decoration: InputDecoration(labelText: label),
    keyboardType: TextInputType.number,
    onChanged: (value) => _input[key] = int.tryParse(value),
    validator: (value) {
      final number = int.tryParse(value ?? '');
      return number == null || number < min || number > max
          ? 'Ingresa un entero entre $min y $max.'
          : null;
    },
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.entry == null ? 'Nuevo registro' : 'Editar registro'),
    content: SingleChildScrollView(
      child: SizedBox(
        width: 460,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _text('name', 'Nombre', requiredValue: true),
              if (widget.kind == 'service') ...[
                _text('category', 'Tipo de servicio', max: 160),
                _text('detail', 'Descripción', max: 4000, lines: 3),
                _minutes('contactMinutes', 'Contacto (minutos)', 0, 100000),
                _minutes(
                  'diagnosisMinutes',
                  'Diagnóstico (minutos)',
                  0,
                  100000,
                ),
                _minutes('solutionMinutes', 'Solución (minutos)', 1, 100000),
                _minutes('slaDays', 'SLA en días (referencia)', 0, 365),
              ],
              if (widget.kind == 'collaborator') ...[
                _text('surname', 'Apellido', max: 160),
                _text('rut', 'RUT', max: 30),
                _text(
                  'email',
                  'Correo corporativo',
                  requiredValue: true,
                  max: 254,
                ),
                DropdownButtonFormField<String>(
                  decoration: const InputDecoration(labelText: 'Área'),
                  initialValue: _input['areaId'] as String? ?? '',
                  isExpanded: true,
                  items: [
                    const DropdownMenuItem(value: '', child: Text('Sin área')),
                    for (final area in widget.areas.where(
                      (area) =>
                          area['active'] == true ||
                          area['id'] == _input['areaId'],
                    ))
                      DropdownMenuItem(
                        value: area['id'] as String,
                        child: Text(
                          textField(area, 'name'),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) =>
                      _input['areaId'] = value == '' ? null : value,
                ),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Activo'),
                value: _input['active'] as bool,
                onChanged: (value) => setState(() => _input['active'] = value),
              ),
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
          if (_form.currentState!.validate()) Navigator.pop(context, _input);
        },
        child: const Text('Guardar'),
      ),
    ],
  );
}
