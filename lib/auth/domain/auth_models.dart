import '../../driver/domain/driver_api_models.dart';

/// Why a verification code was sent.
enum VerificationPurpose {
  emailVerification('EMAIL_VERIFICATION'),
  login2fa('LOGIN_2FA');

  const VerificationPurpose(this.apiValue);

  final String apiValue;

  static VerificationPurpose? fromApi(String? value) {
    for (final purpose in values) {
      if (purpose.apiValue == value) return purpose;
    }
    return null;
  }
}

/// A pending code challenge. It only lives in memory (never persisted).
class VerificationChallenge {
  const VerificationChallenge({
    required this.challengeId,
    required this.purpose,
    required this.maskedEmail,
    required this.expiresIn,
    required this.resendAvailableIn,
  });

  final String challengeId;
  final VerificationPurpose purpose;

  /// e.g. `l***@upc.edu.pe`.
  final String maskedEmail;

  /// Seconds until the code expires.
  final int expiresIn;

  /// Seconds until a new code can be requested.
  final int resendAvailableIn;

  VerificationChallenge copyWith({int? expiresIn, int? resendAvailableIn}) =>
      VerificationChallenge(
        challengeId: challengeId,
        purpose: purpose,
        maskedEmail: maskedEmail,
        expiresIn: expiresIn ?? this.expiresIn,
        resendAvailableIn: resendAvailableIn ?? this.resendAvailableIn,
      );
}

/// Outcome of register / sign in.
sealed class AuthResult {
  const AuthResult();
}

/// The session is open.
final class AuthSuccess extends AuthResult {
  const AuthSuccess(this.account);

  final DriverAccountSnapshot account;
}

/// A code must be entered before the session opens.
final class VerificationRequired extends AuthResult {
  const VerificationRequired(this.challenge);

  final VerificationChallenge challenge;
}
