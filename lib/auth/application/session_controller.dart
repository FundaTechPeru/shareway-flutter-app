import 'package:flutter/widgets.dart';

import '../../driver/data/driver_api_repository.dart';
import '../../driver/domain/driver_api_models.dart';
import '../../shared/data/shareway_api_client.dart';

enum SessionStatus { restoring, signedOut, signedIn }

/// Single source of truth for the signed-in account.
///
/// It owns the only [ShareWayApiClient] of the app (the token lives in
/// `SecureSessionStore`) and closes the session when an authenticated request
/// answers `401`.
class SessionController extends ChangeNotifier {
  SessionController({required this.repository}) {
    repository.client.onUnauthorized = _handleUnauthorized;
  }

  static const expiredSessionMessage =
      'Tu sesión expiró. Vuelve a iniciar sesión.';

  final DriverApiRepository repository;

  SessionStatus _status = SessionStatus.restoring;
  DriverAccountSnapshot? _account;
  Object? _startupError;
  String? _notice;

  ShareWayApiClient get client => repository.client;
  SessionStatus get status => _status;
  DriverAccountSnapshot? get account => _account;

  /// Error raised while restoring the stored session, if any.
  Object? get startupError => _startupError;

  /// Informative message for the login screen (e.g. expired session).
  String? get notice => _notice;

  /// Id of the signed-in user, or an empty string when signed out.
  String get userId => _account?.id ?? '';

  Future<void> restore() async {
    try {
      final account = await repository.restoreSession();
      _setAccount(account);
    } catch (error) {
      _startupError = error;
      _setAccount(null);
    }
  }

  Future<DriverAccountSnapshot> signIn({
    required String email,
    required String password,
  }) async {
    final account = await repository.signIn(email: email, password: password);
    _startupError = null;
    _notice = null;
    _setAccount(account);
    return account;
  }

  Future<void> register({
    required String fullName,
    required String email,
    required String phone,
    required String password,
  }) => repository.registerAccount(
    fullName: fullName,
    email: email,
    phone: phone,
    password: password,
  );

  Future<DriverAccountSnapshot> activateDriver({
    required String licenseNumber,
    required EmergencyContactData emergencyContact,
  }) async {
    final account = await repository.registerDriverProfile(
      licenseNumber: licenseNumber,
      emergencyContact: emergencyContact,
    );
    _setAccount(account);
    return account;
  }

  Future<void> signOut({String? notice}) async {
    _startupError = null;
    _notice = notice;
    _setAccount(null);
    await repository.signOut();
  }

  void _handleUnauthorized() {
    if (_account == null) return;
    signOut(notice: expiredSessionMessage);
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
    if (repository.client.onUnauthorized == _handleUnauthorized) {
      repository.client.onUnauthorized = null;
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
