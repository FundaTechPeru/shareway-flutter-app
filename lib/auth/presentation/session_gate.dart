import 'dart:async';

import 'package:flutter/material.dart';

import '../../driver/presentation/driver_controller.dart';
import '../../driver/presentation/driver_shell.dart';
import '../../passenger/presentation/passenger_shell.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/shareway_components.dart';
import '../application/session_controller.dart';
import '../domain/auth_models.dart';
import 'auth_entry_screens.dart';
import 'auth_feedback.dart';
import 'verify_code_screen.dart';

/// Single entry point of the app: restores the session, shows the login when
/// there is none and, once signed in, opens the app that matches the role
/// returned by `GET /users/me` (`PASSENGER` → [PassengerShell],
/// `DRIVER` → [DriverShell]).
class SessionGate extends StatefulWidget {
  const SessionGate({
    super.key,
    required this.driverController,
    this.showSplash = true,
    this.initialPassengerTab = 0,
  });

  final DriverController driverController;

  /// Shows the brand splash while the stored session is restored (cold start).
  final bool showSplash;

  /// Tab the [PassengerShell] opens on (0 Inicio, 1 Mis viajes, ...).
  final int initialPassengerTab;

  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  late bool _showSplash = widget.showSplash;
  bool _showWelcome = true;

  /// Why the user was sent back to the login (e.g. challenge locked).
  String? _flowMessage;
  Timer? _splashTimer;

  @override
  void initState() {
    super.initState();
    if (_showSplash) {
      _splashTimer = Timer(const Duration(milliseconds: 1400), () {
        if (mounted) setState(() => _showSplash = false);
      });
    }
  }

  @override
  void dispose() {
    _splashTimer?.cancel();
    super.dispose();
  }

  void _openRegistration() {
    final session = SessionScope.read(context);
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => AccountRegistrationScreen(
          onRegister: session.register,
          onVerificationRequired: _openVerification,
        ),
      ),
    );
  }

  Future<void> _signIn(String email, String password) async {
    setState(() => _flowMessage = null);
    final result = await SessionScope.read(context)
        .signIn(email: email, password: password);
    if (result is VerificationRequired && mounted) _openVerification(result);
  }

  /// Opens the code screen; the challenge only lives in that route.
  void _openVerification(VerificationRequired verification) {
    final session = SessionScope.read(context);
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => VerifyCodeScreen(
          challenge: verification.challenge,
          onVerify: session.verifyCode,
          onResend: session.resendCode,
          onRestartRequired: _returnToLogin,
        ),
      ),
    );
  }

  void _returnToLogin(String message) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    setState(() {
      _showWelcome = false;
      _flowMessage = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    if (_showSplash) return const ShareWaySplashScreen();
    if (session.status == SessionStatus.restoring) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final account = session.account;
    if (account == null) {
      // A notice (expired session, new driver profile) goes straight to the
      // login so the user reads it; a deleted account goes to the welcome.
      final welcomeNotice = session.welcomeNotice;
      if (welcomeNotice != null || (_showWelcome && session.notice == null)) {
        return ShareWayWelcomeScreen(
          notice: welcomeNotice,
          onCreateAccount: () {
            session.clearNotice();
            _openRegistration();
          },
          onSignIn: () {
            session.clearNotice();
            setState(() {
              _showWelcome = false;
              _flowMessage = null;
            });
          },
        );
      }
      return SignInScreen(
        onSignIn: _signIn,
        startupMessage: _flowMessage ?? _loginMessage(session),
        initialEmail: session.signInEmail,
        onCreateAccount: _openRegistration,
        onBackToWelcome: () {
          session.clearNotice();
          setState(() {
            _showWelcome = true;
            _flowMessage = null;
          });
        },
      );
    }
    if (account.isDriver) {
      return DriverShell(
        controller: widget.driverController,
        account: account,
        apiRepository: session.driverRepository,
        onSignOut: session.signOut,
      );
    }
    if (account.role == 'PASSENGER') {
      return PassengerShell(initialTab: widget.initialPassengerTab);
    }
    return _UnsupportedRoleScreen(onSignOut: session.signOut);
  }

  String? _loginMessage(SessionController session) {
    final startupError = session.startupError;
    return session.notice ??
        (startupError == null ? null : friendlyAuthMessage(startupError));
  }
}

class SignInScreen extends StatefulWidget {
  const SignInScreen({
    super.key,
    required this.onSignIn,
    required this.onCreateAccount,
    required this.onBackToWelcome,
    this.startupMessage,
    this.initialEmail,
  });

  final Future<void> Function(String email, String password) onSignIn;
  final VoidCallback onCreateAccount;
  final VoidCallback onBackToWelcome;
  final String? startupMessage;

  /// Prefilled email (e.g. after creating the driver profile).
  final String? initialEmail;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail);
  final _password = TextEditingController();
  bool _busy = false;
  bool _hidePassword = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSignIn(_email.text, _password.text);
    } catch (error) {
      if (mounted) setState(() => _error = friendlyAuthMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 54, 24, 32),
            shrinkWrap: true,
            children: [
              const Center(child: ShareWayWordmark()),
              const SizedBox(height: 38),
              Text(
                'Hola de nuevo',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 6),
              Text(
                'Ingresa con tu cuenta ShareWay para continuar.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 24),
              if (widget.startupMessage != null) ...[
                AuthMessageBanner(message: widget.startupMessage!),
                const SizedBox(height: 12),
              ],
              if (_error != null) ...[
                AuthMessageBanner(message: _error!),
                const SizedBox(height: 12),
              ],
              Form(
                key: _formKey,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.username],
                      decoration: const InputDecoration(
                        labelText: 'Correo',
                        prefixIcon: Icon(Icons.mail_outline_rounded),
                      ),
                      validator: (value) {
                        final email = value?.trim() ?? '';
                        if (!email.contains('@') || !email.contains('.')) {
                          return 'Ingresa un correo válido.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 13),
                    TextFormField(
                      controller: _password,
                      obscureText: _hidePassword,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      onFieldSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: 'Contraseña',
                        prefixIcon: const Icon(Icons.lock_outline_rounded),
                        suffixIcon: IconButton(
                          onPressed: () =>
                              setState(() => _hidePassword = !_hidePassword),
                          icon: Icon(
                            _hidePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                      validator: (value) => value == null || value.isEmpty
                          ? 'Ingresa tu contraseña.'
                          : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Iniciar sesión'),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: widget.onCreateAccount,
                child: const Text('Crear cuenta'),
              ),
              TextButton(
                onPressed: widget.onBackToWelcome,
                child: const Text('Volver a bienvenida'),
              ),
              const SizedBox(height: 14),
              const Text(
                'El acceso se valida con el API Gateway de ShareWay.',
                textAlign: TextAlign.center,
                style: TextStyle(color: ShareWayColors.muted, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _UnsupportedRoleScreen extends StatelessWidget {
  const _UnsupportedRoleScreen({required this.onSignOut});

  final Future<void> Function() onSignOut;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline_rounded, size: 40),
            const SizedBox(height: 12),
            const Text(
              'Esta cuenta no tiene un rol disponible en la app.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 14),
            OutlinedButton(onPressed: onSignOut, child: const Text('Salir')),
          ],
        ),
      ),
    ),
  );
}
