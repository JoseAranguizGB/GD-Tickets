// Presenta el formulario responsivo y la sesión activa.
import 'package:flutter/material.dart';

import 'access_api.dart';

class AccessPage extends StatefulWidget {
  const AccessPage({super.key});

  @override
  State<AccessPage> createState() => _AccessPageState();
}

class _AccessPageState extends State<AccessPage> {
  final _api = AccessApi();
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  SessionAccount? _account;
  String? _error;
  bool _busy = false;
  bool _checkingSession = true;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _restore() async {
    try {
      final account = await _api.session();
      if (mounted) setState(() => _account = account);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No pude consultar la sesión. Revisa la conexión e inténtalo otra vez.',
        );
      }
    } finally {
      if (mounted) setState(() => _checkingSession = false);
    }
  }

  Future<void> _signIn() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _error = null;
      _busy = true;
    });

    try {
      final account = await _api.signIn(_email.text.trim(), _password.text);
      if (!mounted) return;
      _password.clear();
      setState(() {
        _account = account;
        if (account == null) {
          _error =
              'No pude iniciar sesión. Revisa tus datos o inténtalo más tarde.';
        }
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No pude contactar al servicio. Inténtalo otra vez.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      await _api.signOut();
      if (mounted) setState(() => _account = null);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No pude cerrar la sesión. Inténtalo otra vez.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = _account;
    return Scaffold(
      appBar: AppBar(title: const Text('GD-Tickets')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - 48)
                    .clamp(0, double.infinity)
                    .toDouble(),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: _checkingSession
                      ? const CircularProgressIndicator(
                          semanticsLabel: 'Consultando sesión',
                        )
                      : Card(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: account == null
                                ? _loginForm(context)
                                : _sessionCard(context, account),
                          ),
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _loginForm(BuildContext context) {
    return AutofillGroup(
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Iniciar sesión',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _email,
              enabled: !_busy,
              decoration: const InputDecoration(labelText: 'Correo'),
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.username],
              textInputAction: TextInputAction.next,
              validator: (value) =>
                  (value ?? '').trim().isEmpty ? 'Ingresa tu correo.' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _password,
              enabled: !_busy,
              decoration: const InputDecoration(labelText: 'Contraseña'),
              obscureText: true,
              autofillHints: const [AutofillHints.password],
              onFieldSubmitted: (_) => _signIn(),
              validator: (value) =>
                  (value ?? '').isEmpty ? 'Ingresa tu contraseña.' : null,
            ),
            _notice(context),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _signIn,
              child: Text(_busy ? 'Ingresando…' : 'Ingresar'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sessionCard(BuildContext context, SessionAccount account) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Sesión iniciada',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 12),
        Text(account.email),
        if (account.role == 'admin') const Text('Administrador'),
        _notice(context),
        const SizedBox(height: 24),
        OutlinedButton(
          onPressed: _busy ? null : _signOut,
          child: const Text('Cerrar sesión'),
        ),
      ],
    );
  }

  Widget _notice(BuildContext context) {
    final error = _error;
    if (error == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Semantics(
        liveRegion: true,
        child: Text(
          error,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ),
    );
  }
}
