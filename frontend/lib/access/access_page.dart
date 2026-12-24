// Presenta el formulario responsivo y la sesión activa.
import 'package:flutter/material.dart';

import '../branding/brand.dart';
import '../inbox/inbox_page.dart';
import '../reports/dashboard_page.dart';

import 'access_api.dart';
import 'admin_page.dart';
import 'password_dialog.dart';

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
  bool _showPassword = false;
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
        _showPassword = false;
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
    if (account != null &&
        account.role == 'admin' &&
        !account.mustChangePassword) {
      return DashboardPage(
        email: account.email,
        openTickets: () => Navigator.push<void>(
          context,
          MaterialPageRoute<void>(
            builder: (_) =>
                InboxPage(permissions: account.permissions, admin: true),
          ),
        ),
        openAdmin: () => Navigator.push<void>(
          context,
          MaterialPageRoute<void>(builder: (_) => AdminPage(api: _api)),
        ),
        changePassword: () => _changePassword(account),
        signOut: _signOut,
        busy: _busy,
        error: _error,
      );
    }
    return Scaffold(
      appBar: AppBar(title: const BrandTitle()),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 900 && account == null;
            final padding = constraints.maxWidth < 480 ? 16.0 : 24.0;
            return SingleChildScrollView(
              padding: EdgeInsets.all(padding),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - padding * 2)
                      .clamp(0, double.infinity)
                      .toDouble(),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: wide ? 860 : 440),
                    child: _checkingSession
                        ? const CircularProgressIndicator(
                            semanticsLabel: 'Consultando sesión',
                          )
                        : Card(
                            color: Colors.white,
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: account == null
                                  ? _loginContent(context, wide)
                                  : _sessionCard(context, account),
                            ),
                          ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _loginContent(BuildContext context, bool wide) {
    final form = _loginForm(context);
    if (wide) {
      return Row(
        children: [
          const Expanded(child: BrandPanel(wide: true)),
          const SizedBox(width: 32),
          Expanded(child: form),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const BrandPanel(wide: false),
        const SizedBox(height: 24),
        form,
      ],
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
              decoration: const InputDecoration(
                labelText: 'Correo',
                prefixIcon: Icon(Icons.mail_outline),
                border: OutlineInputBorder(),
              ),
              autocorrect: false,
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
              decoration: InputDecoration(
                labelText: 'Contraseña',
                prefixIcon: const Icon(Icons.lock_outline),
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  tooltip: _showPassword
                      ? 'Ocultar contraseña'
                      : 'Mostrar contraseña',
                  onPressed: _busy
                      ? null
                      : () => setState(() => _showPassword = !_showPassword),
                  icon: Icon(
                    _showPassword ? Icons.visibility_off : Icons.visibility,
                  ),
                ),
              ),
              obscureText: !_showPassword,
              autofillHints: const [AutofillHints.password],
              onFieldSubmitted: (_) => _signIn(),
              validator: (value) =>
                  (value ?? '').isEmpty ? 'Ingresa tu contraseña.' : null,
            ),
            _notice(context),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _signIn,
              child: Text(_busy ? 'Ingresando…' : 'Iniciar sesión'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _changePassword(SessionAccount account) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (context) =>
          PasswordDialog(api: _api, requiredChange: account.mustChangePassword),
    );
    if (mounted && changed == true) {
      setState(() {
        _account = null;
        _error = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Contraseña actualizada. Inicia sesión nuevamente.'),
        ),
      );
    }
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
        const SizedBox(height: 12),
        if (account.mustChangePassword)
          const Text('Cambia tu contraseña temporal para continuar.'),
        if (!account.mustChangePassword &&
            (account.role == 'admin' ||
                account.permissions.contains('tickets.read')))
          FilledButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => InboxPage(
                  permissions: account.permissions,
                  admin: account.role == 'admin',
                ),
              ),
            ),
            child: const Text('Tickets recibidos'),
          ),
        if (account.role == 'admin' && !account.mustChangePassword)
          FilledButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => AdminPage(api: _api)),
            ),
            child: const Text('Administración'),
          ),
        TextButton(
          onPressed: _busy ? null : () => _changePassword(account),
          child: Text(
            account.mustChangePassword
                ? 'Establecer contraseña'
                : 'Cambiar contraseña',
          ),
        ),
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
