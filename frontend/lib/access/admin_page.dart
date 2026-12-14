// Permite administrar operadores, permisos y consultar la auditoría de acceso.
import 'package:flutter/material.dart';

import 'access_api.dart';
import 'catalog_page.dart';
import 'calendar_page.dart';
import 'assignees_page.dart';

const _permissions = {
  'tickets.read': 'Ver tickets',
  'tickets.edit': 'Editar tickets',
  'tickets.close': 'Cerrar tickets',
  'tickets.edit_contact_time': 'Cambiar hora de contacto',
  'tickets.edit_diagnosis_time': 'Cambiar hora de diagnóstico',
  'tickets.edit_solution_time': 'Cambiar hora de solución',
  'tickets.edit_close_time': 'Cambiar hora de cierre',
};

const _eventNames = {
  'admin_bootstrapped': 'Creación del administrador inicial',
  'login_succeeded': 'Inicio de sesión',
  'login_failed': 'Intento de acceso fallido',
  'access_locked': 'Bloqueo de cuenta',
  'logout': 'Cierre de sesión',
  'operator_created': 'Creación de operador',
  'operator_updated': 'Edición de operador',
  'operator_password_reset': 'Restablecimiento de contraseña',
  'password_changed': 'Cambio de contraseña',
};

class AdminPage extends StatelessWidget {
  const AdminPage({super.key, required this.api});

  final AccessApi api;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 5,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Administración'),
        bottom: const TabBar(
          isScrollable: true,
          tabs: [
            Tab(text: 'Operadores'),
            Tab(text: 'Auditoría'),
            Tab(text: 'Catálogos'),
            Tab(text: 'Responsables'),
            Tab(text: 'Calendario'),
          ],
        ),
      ),
      body: TabBarView(
        children: [
          _Operators(api: api),
          _Audit(api: api),
          const CatalogPage(),
          const AssigneesPage(),
          const CalendarPage(),
        ],
      ),
    ),
  );
}

class _Operators extends StatefulWidget {
  const _Operators({required this.api});

  final AccessApi api;

  @override
  State<_Operators> createState() => _OperatorsState();
}

class _OperatorsState extends State<_Operators> {
  late Future<List<OperatorAccount>> _operators = widget.api.operators();
  bool _saving = false;

  void _refresh() => setState(() => _operators = widget.api.operators());

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _saving = true);
    try {
      await action();
      if (mounted) _refresh();
    } on AccessError catch (error) {
      if (!mounted) return;
      final message = switch (error.status) {
        400 => 'Revisa los datos ingresados.',
        401 || 403 => 'Vuelve a iniciar sesión con una cuenta administradora.',
        409 => 'Ya existe una cuenta para ese correo.',
        _ => 'No se pudo guardar el cambio.',
      };
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo contactar a la API.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _showTemporary(String password) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Contraseña temporal'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Entrégala por un canal privado. Vence en 24 horas y se muestra una sola vez.',
            ),
            const SizedBox(height: 12),
            SelectableText(password),
          ],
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

  Future<void> _create() async {
    var email = '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nuevo operador'),
        content: TextField(
          autofocus: true,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'Correo'),
          onChanged: (value) => email = value.trim(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (email.isNotEmpty) Navigator.pop(context, true);
            },
            child: const Text('Crear'),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) {
      await _run(
        () async => _showTemporary(await widget.api.createOperator(email)),
      );
    }
  }

  Future<void> _edit(OperatorAccount operator) async {
    var active = operator.active;
    final permissions = {...operator.permissions};
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(operator.email),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Cuenta activa'),
                    value: active,
                    onChanged: (value) => setDialogState(() => active = value),
                  ),
                  for (final permission in _permissions.entries)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(permission.value),
                      value: permissions.contains(permission.key),
                      onChanged: (checked) => setDialogState(() {
                        if (checked == true) {
                          permissions.add(permission.key);
                        } else {
                          permissions.remove(permission.key);
                        }
                      }),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    if (mounted && confirmed == true) {
      await _run(
        () => widget.api.updateOperator(operator.id, active, permissions),
      );
    }
  }

  Future<void> _reset(OperatorAccount operator) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restablecer contraseña'),
        content: Text(
          'Se cerrarán las sesiones de ${operator.email} y se generará una contraseña temporal.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Restablecer'),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) {
      await _run(
        () async => _showTemporary(await widget.api.resetOperator(operator.id)),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 900),
      child: FutureBuilder(
        future: _operators,
        builder: (context, snapshot) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: _saving ? null : _create,
                icon: const Icon(Icons.person_add_outlined),
                label: const Text('Nuevo operador'),
              ),
            ),
            const SizedBox(height: 12),
            if (snapshot.hasError)
              TextButton(
                onPressed: _refresh,
                child: const Text('No se pudo cargar. Reintentar'),
              )
            else if (!snapshot.hasData)
              const Center(child: CircularProgressIndicator())
            else if (snapshot.data!.isEmpty)
              const Text('No hay operadores registrados.')
            else
              for (final operator in snapshot.data!)
                Card(
                  child: ListTile(
                    title: Text(operator.email),
                    subtitle: Text(
                      '${operator.active ? 'Activa' : 'Inactiva'} · ${operator.permissions.length} permisos',
                    ),
                    onTap: _saving ? null : () => _edit(operator),
                    trailing: PopupMenuButton<String>(
                      enabled: !_saving,
                      onSelected: (action) =>
                          action == 'edit' ? _edit(operator) : _reset(operator),
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'edit',
                          child: Text('Editar cuenta y permisos'),
                        ),
                        PopupMenuItem(
                          value: 'reset',
                          child: Text('Restablecer contraseña'),
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      ),
    ),
  );
}

class _Audit extends StatefulWidget {
  const _Audit({required this.api});

  final AccessApi api;

  @override
  State<_Audit> createState() => _AuditState();
}

class _AuditState extends State<_Audit> {
  final List<AuditEvent> _events = [];
  bool _busy = false;
  bool _more = true;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool refresh = false}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = false;
    });
    try {
      final next = await widget.api.audit(
        beforeId: refresh || _events.isEmpty ? null : _events.last.id,
      );
      if (!mounted) return;
      setState(() {
        if (refresh) _events.clear();
        _events.addAll(next);
        _more = next.length == 50;
      });
    } catch (_) {
      if (mounted) setState(() => _error = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _formatDate(BuildContext context, DateTime date) {
    final localizations = MaterialLocalizations.of(context);
    return '${localizations.formatCompactDate(date)} ${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(date), alwaysUse24HourFormat: true)}';
  }

  String _summary(OperatorAccount account) {
    final grants = account.permissions
        .map((value) => _permissions[value] ?? value)
        .join(', ');
    return '${account.active ? 'Activa' : 'Inactiva'} · ${grants.isEmpty ? 'Sin permisos' : grants}';
  }

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 900),
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _busy ? null : () => _load(refresh: true),
              icon: const Icon(Icons.refresh),
              label: const Text('Actualizar'),
            ),
          ),
          for (final event in _events)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _eventNames[event.action] ?? event.action,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      '${_formatDate(context, event.date)} · ${event.actor}',
                    ),
                    if (event.target != null) Text('Cuenta: ${event.target}'),
                    if (event.before != null)
                      Text('Antes: ${_summary(event.before!)}'),
                    if (event.after != null)
                      Text('Después: ${_summary(event.after!)}'),
                  ],
                ),
              ),
            ),
          if (_busy)
            const Center(child: CircularProgressIndicator())
          else if (_error)
            TextButton(
              onPressed: () => _load(),
              child: const Text('No se pudo cargar. Reintentar'),
            )
          else if (_events.isEmpty)
            const Text('No hay eventos registrados.')
          else if (_more)
            TextButton(
              onPressed: () => _load(),
              child: const Text('Cargar más'),
            ),
        ],
      ),
    ),
  );
}
