import 'package:flutter/widgets.dart';

import '../../driver/data/driver_api_repository.dart';
import '../../driver/domain/driver_api_models.dart';
import '../../shared/data/shareway_api_client.dart';
import '../data/auth_repository.dart';
import '../domain/auth_models.dart';

enum SessionStatus { restoring, signedOut, signedIn }

/// Single source of truth for the signed-in account.
///
/// Both repositories share the only [ShareWayApiClient] of the app (the token
/// lives in `SecureSessionStore`). An authenticated request answering `401`
/// closes the session; the public auth routes never do.
class SessionController extends ChangeNotifier {
  SessionController({required this.auth, required this.driverRepository})
    : assert(
        identical(auth.client, driverRepository.client),
        'Auth and driver repositories must share the same client.',
      ) {
    auth.client.onUnauthorized = _handleUnauthorized;
  }

  /// Builds both repositories on top of a single [client].
  factory SessionController.withClient(ShareWayApiClient client) =>
      SessionController(
        auth: AuthRepository(client: client),
        driverRepository: DriverApiRepository(client: client),
      );

  static const expiredSessionMessage =
      'Tu sesión expiró. Vuelve a iniciar sesión.';

  static const driverProfileCreatedMessage =
      'Tu perfil de conductor fue creado. Inicia sesión de nuevo para '
      'continuar.';

  final AuthRepository auth;
  final DriverApiRepository driverRepository;

  SessionStatus _status = SessionStatus.restoring;
  DriverAccountSnapshot? _account;
  Object? _startupError;
  String? _notice;
  String? _signInEmail;

  ShareWayApiClient get client => auth.client;
  SessionStatus get status => _status;
  DriverAccountSnapshot? get account => _account;

  /// Error raised while restoring the stored session, if any.
  Object? get startupError => _startupError;

  /// Informative message for the login screen (e.g. expired session).
  String? get notice => _notice;

  /// Email to prefill in the login after a forced sign out.
  String? get signInEmail => _signInEmail;

  /// Id of the signed-in user, or an empty string when signed out.
  String get userId => _account?.id ?? '';

  Future<void> restore() async {
    try {
      final account = await auth.restoreSession();
      _setAccount(account);
    } catch (error) {
      _startupError = error;
      _setAccount(null);
    }
  }

  /// Opens the session, or returns the code challenge to complete first.
  Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async {
    final result = await auth.signIn(email: email, password: password);
    if (result is AuthSuccess) _open(result.account);
    return result;
  }

  /// Creates the account; the email must be verified with the returned code.
  Future<VerificationRequired> register({
    required String fullName,
    required String email,
    required String phone,
    required String password,
  }) => auth.register(
    fullName: fullName,
    email: email,
    phone: phone,
    password: password,
  );

  /// Verifies the email / 2FA code and opens the session.
  Future<DriverAccountSnapshot> verifyCode(
    VerificationChallenge challenge,
    String code,
  ) async {
    final result = await auth.verifyCode(challenge, code);
    _open(result.account);
    return result.account;
  }

  Future<VerificationChallenge> resendCode(VerificationChallenge challenge) =>
      auth.resendCode(challenge);

  /// "Quiero ser conductor": creates the driver profile and closes the
  /// session, like the web. The current token still carries the PASSENGER
  /// role, so driver calls would answer "This operation requires the role
  /// DRIVER" until the user signs in again and gets a DRIVER token.
  Future<void> activateDriver({
    required String licenseNumber,
    required EmergencyContactData emergencyContact,
  }) async {
    final email = _account?.email;
    await driverRepository.registerDriverProfile(
      licenseNumber: licenseNumber,
      emergencyContact: emergencyContact,
    );
    await signOut(notice: driverProfileCreatedMessage, email: email);
  }

  Future<void> signOut({String? notice, String? email}) async {
    _startupError = null;
    _notice = notice;
    _signInEmail = email;
    _setAccount(null);
    await auth.signOut();
  }

  /// Hides the login notice (e.g. when going back to the welcome screen).
  void clearNotice() {
    if (_notice == null && _startupError == null) return;
    _notice = null;
    _startupError = null;
    notifyListeners();
  }

  void _handleUnauthorized() {
    if (_account == null) return;
    signOut(notice: expiredSessionMessage);
  }

  void _open(DriverAccountSnapshot account) {
    _startupError = null;
    _notice = null;
    _signInEmail = null;
    _setAccount(account);
  }

  void _setAccount(DriverAccountSnapshot? account) {
    _account = account;
    _status = account == null
        ? SessionStatus.signedOut
        : SessionStatus.signedIn;
    notifyListeners();
  }

  @override
  void dispose() {
    if (client.onUnauthorized == _handleUnauthorized) {
      client.onUnauthorized = null;
    }
    super.dispose();
  }
}

/// Exposes the [SessionController] to every route of the app.
class SessionScope extends InheritedNotifier<SessionController> {
  const SessionScope({
    super.key,
    required SessionController controller,
    required super.child,
  }) : super(notifier: controller);

  /// Reads the session and rebuilds [context] when it changes.
  static SessionController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SessionScope>();
    assert(scope != null, 'SessionScope is missing above this context.');
    return scope!.notifier!;
  }

  /// Reads the session without subscribing to changes (safe in `initState`).
  static SessionController read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<SessionScope>();
    assert(scope != null, 'SessionScope is missing above this context.');
    return scope!.notifier!;
  }
}
