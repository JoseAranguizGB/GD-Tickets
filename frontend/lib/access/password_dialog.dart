// Solicita y confirma la nueva contraseña sin mostrarla en pantalla.
import 'package:flutter/material.dart';

import 'access_api.dart';

class PasswordDialog extends StatefulWidget {
  const PasswordDialog({
    super.key,
    required this.api,
    required this.requiredChange,
  });

  final AccessApi api;
  final bool requiredChange;

  @override
  State<PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<PasswordDialog> {
  final _form = GlobalKey<FormState>();
  String _current = '';
  String _new = '';
  String? _error;
  bool _busy = false;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.changePassword(_current, _new);
      if (mounted) Navigator.pop(context, true);
    } on AccessError catch (error) {
      if (mounted) {
        setState(
          () => _error = error.status == 400
              ? 'Elige una contraseña distinta que cumpla los requisitos.'
              : 'Revisa la contraseña actual o vuelve a iniciar sesión.',
        );
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo cambiar la contraseña.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      title: Text(
        widget.requiredChange ? 'Crea tu contraseña' : 'Cambiar contraseña',
      ),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 380,
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Usa al menos 6 caracteres con mayúscula, minúscula, número y símbolo.',
                ),
                TextFormField(
                  decoration: InputDecoration(
                    labelText: widget.requiredChange
                        ? 'Contraseña temporal'
                        : 'Contraseña actual',
                  ),
                  enabled: !_busy,
                  obscureText: true,
                  onChanged: (value) => _current = value,
                  validator: (value) => (value ?? '').isEmpty
                      ? 'Ingresa la contraseña actual.'
                      : null,
                ),
                TextFormField(
                  decoration: const InputDecoration(
                    labelText: 'Nueva contraseña',
                  ),
                  enabled: !_busy,
                  obscureText: true,
                  onChanged: (value) => _new = value,
                  validator: (value) => (value ?? '').length < 6
                      ? 'Ingresa al menos 6 caracteres.'
                      : null,
                ),
                TextFormField(
                  decoration: const InputDecoration(
                    labelText: 'Confirmar nueva contraseña',
                  ),
                  enabled: !_busy,
                  obscureText: true,
                  validator: (value) =>
                      value != _new ? 'Las contraseñas deben coincidir.' : null,
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: const Text('Guardar'),
        ),
      ],
    ),
  );
}
