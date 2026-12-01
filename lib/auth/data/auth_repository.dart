import '../../driver/domain/driver_api_models.dart';
import '../../shared/data/secure_session_store.dart';
import '../../shared/data/shareway_api_client.dart';
import '../domain/auth_models.dart';

/// Auth contract of Driver Management through the gateway.
///
/// The public routes (`/auth/...`) never send the token and a `401` from
/// them never closes the session.
class AuthRepository {
  AuthRepository({required this.client, SecureSessionStore? sessionStore})
    : _sessionStore = sessionStore ?? SecureSessionStore();

  final ShareWayApiClient client;
  final SecureSessionStore _sessionStore;

  static const emailAlreadyRegisteredMessage =
      'El correo ya está registrado. Inicia sesión.';

  /// `POST /auth/register` → always a code to verify the email.
  ///
  /// A `409` (email already registered) may be an account that never
  /// verified its email: the same credentials are tried on `/auth/login` and
  /// a `403 EMAIL_NOT_VERIFIED` resumes the verification with its challenge.
  /// Any other answer throws `409` with [emailAlreadyRegisteredMessage].
  Future<VerificationRequired> register({
    required String fullName,
    required String email,
    required String phone,
    required String password,
  }) async {
    final ShareWayResponse response;
    try {
      response = await client.postPublic('/api/v1/auth/register', {
        'fullName': fullName.trim(),
        'email': email.trim(),
        'phone': phone.replaceAll(RegExp(r'[^+0-9]'), ''),
        'password': password,
      });
    } on ShareWayApiException catch (error) {
      if (error.statusCode != 409) rethrow;
      final pending = await _pendingEmailVerification(email, password);
      if (pending != null) return pending;
      throw ShareWayApiException(
        409,
        emailAlreadyRegisteredMessage,
        code: error.code,
      );
    }
    return VerificationRequired(
      _challengeFrom(
        response.body,
        fallbackPurpose: VerificationPurpose.emailVerification,
      ),
    );
  }

  /// Tries `/auth/login` without opening a session and returns the email
  /// challenge only when the account is waiting for its verification.
  Future<VerificationRequired?> _pendingEmailVerification(
    String email,
    String password,
  ) async {
    try {
      await client.postPublic('/api/v1/auth/login', {
        'email': email.trim(),
        'password': password,
      });
    } on ShareWayApiException catch (error) {
      final challenge = _emailNotVerifiedChallenge(error);
      if (challenge != null) return VerificationRequired(challenge);
    } catch (_) {
      // Network problems fall back to the "already registered" message.
    }
    return null;
  }

  VerificationChallenge? _emailNotVerifiedChallenge(
    ShareWayApiException error,
  ) {
    final challengeId = error.challengeId;
    if (error.statusCode != 403 ||
        error.code != 'EMAIL_NOT_VERIFIED' ||
        challengeId == null) {
      return null;
    }
    return VerificationChallenge(
      challengeId: challengeId,
      purpose:
          VerificationPurpose.fromApi(error.purpose) ??
          VerificationPurpose.emailVerification,
      maskedEmail: error.maskedEmail ?? '',
      expiresIn: error.expiresIn ?? 0,
      resendAvailableIn: error.resendAvailableIn ?? 0,
    );
  }

  /// `POST /auth/login`: `200` opens the session, `202` asks for the 2FA code
  /// and `403 EMAIL_NOT_VERIFIED` asks to verify the email first.
  Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async {
    final ShareWayResponse response;
    try {
      response = await client.postPublic('/api/v1/auth/login', {
        'email': email.trim(),
        'password': password,
      });
    } on ShareWayApiException catch (error) {
      final challenge = _emailNotVerifiedChallenge(error);
      if (challenge != null) return VerificationRequired(challenge);
      rethrow;
    }
    if (response.statusCode == 202) {
      return VerificationRequired(
        _challengeFrom(
          response.body,
          fallbackPurpose: VerificationPurpose.login2fa,
        ),
      );
    }
    return AuthSuccess(await _openSession(response.body));
  }

  /// Sends the code to `/auth/email/verify` or `/auth/2fa/verify` depending
  /// on the challenge purpose and opens the session.
  Future<AuthSuccess> verifyCode(
    VerificationChallenge challenge,
    String code,
  ) async {
    final path = switch (challenge.purpose) {
      VerificationPurpose.emailVerification => '/api/v1/auth/email/verify',
      VerificationPurpose.login2fa => '/api/v1/auth/2fa/verify',
    };
    final response = await client.postPublic(path, {
      'challengeId': challenge.challengeId,
      'code': code.trim(),
    });
    return AuthSuccess(await _openSession(response.body));
  }

  /// `POST /auth/challenges/resend` → same challenge with fresh timers.
  Future<VerificationChallenge> resendCode(
    VerificationChallenge challenge,
  ) async {
    final response = await client.postPublic('/api/v1/auth/challenges/resend', {
      'challengeId': challenge.challengeId,
    });
    return challenge.copyWith(
      expiresIn: _int(response.body['expiresIn']),
      resendAvailableIn: _int(response.body['resendAvailableIn']),
    );
  }

  Future<DriverAccountSnapshot?> restoreSession() async {
    final token = await _sessionStore.readToken();
    if (token == null || token.isEmpty) return null;
    client.bearerToken = token;
    try {
      return await loadAccount();
    } on ShareWayApiException catch (error) {
      if (error.statusCode == 401) {
        await signOut();
        return null;
      }
      rethrow;
    }
  }

  /// `GET /users/me` (+ driver profile for drivers).
  Future<DriverAccountSnapshot> loadAccount() async {
    final user = await client.getMap('/api/v1/users/me');
    final driverProfile = user['role'] == 'DRIVER'
        ? await client.getMap('/api/v1/users/me/driver-profile')
        : null;
    return DriverAccountSnapshot.fromJson(user, driverProfile);
  }

  Future<void> signOut() async {
    client.bearerToken = null;
    await _sessionStore.clearToken();
  }

  Future<DriverAccountSnapshot> _openSession(Map<String, dynamic> body) async {
    final token = body['accessToken'];
    if (token is! String || token.isEmpty) {
      throw const ShareWayApiException(
        502,
        'El inicio de sesión no devolvió un token válido.',
      );
    }
    await _sessionStore.saveToken(token);
    client.bearerToken = token;
    try {
      return await loadAccount();
    } catch (_) {
      await signOut();
      rethrow;
    }
  }

  VerificationChallenge _challengeFrom(
    Map<String, dynamic> body, {
    required VerificationPurpose fallbackPurpose,
  }) {
    final challengeId = body['challengeId'];
    if (challengeId is! String || challengeId.isEmpty) {
      throw const ShareWayApiException(
        502,
        'El servidor no devolvió el código de verificación.',
      );
    }
    return VerificationChallenge(
      challengeId: challengeId,
      purpose:
          VerificationPurpose.fromApi(
            body['purpose'] is String ? body['purpose'] as String : null,
          ) ??
          fallbackPurpose,
      maskedEmail: body['maskedEmail'] is String
          ? body['maskedEmail'] as String
          : '',
      expiresIn: _int(body['expiresIn']) ?? 0,
      resendAvailableIn: _int(body['resendAvailableIn']) ?? 0,
    );
  }
}

int? _int(Object? value) => switch (value) {
  final num number => number.round(),
  final String text => int.tryParse(text),
  _ => null,
};
