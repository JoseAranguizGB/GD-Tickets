// Habilita cuentas existentes como responsables sin afectar su inicio de sesión.
import 'package:flutter/material.dart';

import '../inbox/operations_api.dart';
import '../inbox/ticket_operations.dart';

class AssigneesPage extends StatefulWidget {
  const AssigneesPage({super.key});

  @override
  State<AssigneesPage> createState() => _AssigneesPageState();
}

class _AssigneesPageState extends State<AssigneesPage> {
  late Future<Object?> _accounts = readOperations('admin/assignees');
  bool _saving = false;

  Future<void> _save(String id, bool assignable) async {
    setState(() => _saving = true);
    try {
      await writeOperations('admin/assignees/$id', {'assignable': assignable});
      if (mounted) {
        setState(() => _accounts = readOperations('admin/assignees'));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(operationError(error))));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _accounts,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return Center(
          child: TextButton(
            onPressed: () =>
                setState(() => _accounts = readOperations('admin/assignees')),
            child: const Text('Reintentar carga'),
          ),
        );
      }
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Habilita qué cuentas pueden recibir asignaciones. Las cuentas nuevas se crean en Operadores.',
          ),
          for (final account in records(snapshot.data))
            Card(
              child: ListTile(
                title: Text(textField(account, 'email')),
                subtitle: account['active'] == true
                    ? null
                    : const Text('Cuenta inactiva'),
                leading: IconButton(
                  tooltip: 'Historial',
                  icon: const Icon(Icons.history),
                  onPressed: () => showOperationAudit(
                    context,
                    'admin/assignees/${account['id']}/audit',
                  ),
                ),
                trailing: Switch(
                  value: account['assignable'] == true,
                  onChanged: _saving
                      ? null
                      : (value) => _save(textField(account, 'id'), value),
                ),
              ),
            ),
        ],
      );
    },
  );
}
