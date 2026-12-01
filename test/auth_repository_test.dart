import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shareway_flutter_app/auth/data/auth_repository.dart';
import 'package:shareway_flutter_app/auth/domain/auth_models.dart';
import 'package:shareway_flutter_app/shared/data/shareway_api_client.dart';

const _tokenKey = 'shareway.access_token';

http.Response _json(
  Object body,
  int status, {
  Map<String, String> headers = const {},
}) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8', ...headers},
);

const _user = {
  'id': 'user-1',
  'fullName': 'Lucía Ramos',
  'email': 'lucia@upc.edu.pe',
  'phone': '987654321',
  'role': 'PASSENGER',
};

const _emailChallenge = VerificationChallenge(
  challengeId: 'challenge-1',
  purpose: VerificationPurpose.emailVerification,
  maskedEmail: 'l***@upc.edu.pe',
  expiresIn: 600,
  resendAvailableIn: 60,
);

void main() {
  late List<http.Request> requests;
  late int unauthorizedCalls;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    requests = [];
    unauthorizedCalls = 0;
  });

  AuthRepository repositoryFor(
    Future<http.Response> Function(http.Request request) handler,
  ) {
    final client =
        ShareWayApiClient(
            baseUrl: 'https://gateway.example',
            client: MockClient((request) {
              requests.add(request);
              return handler(request);
            }),
          )
          ..bearerToken = 'old-token'
          ..onUnauthorized = () => unauthorizedCalls++;
    addTearDown(client.close);
    return AuthRepository(client: client);
  }

  test('register always returns an email verification challenge', () async {
    final repository = repositoryFor(
      (_) async => _json({
        'id': 'user-1',
        'email': 'lucia@upc.edu.pe',
        'purpose': 'EMAIL_VERIFICATION',
        'challengeId': 'challenge-1',
        'maskedEmail': 'l***@upc.edu.pe',
        'expiresIn': 600,
        'resendAvailableIn': 60,
      }, 201),
    );

    final result = await repository.register(
      fullName: 'Lucía Ramos',
      email: ' lucia@upc.edu.pe ',
      phone: '+51 987 654 321',
      password: 'Secreta123',
    );

    expect(result.challenge.purpose, VerificationPurpose.emailVerification);
    expect(result.challenge.challengeId, 'challenge-1');
    expect(result.challenge.maskedEmail, 'l***@upc.edu.pe');
    expect(result.challenge.expiresIn, 600);
    expect(result.challenge.resendAvailableIn, 60);
    expect(requests.single.url.path, '/api/v1/auth/register');
    expect(requests.single.headers.containsKey('Authorization'), isFalse);
    expect(jsonDecode(requests.single.body), {
      'fullName': 'Lucía Ramos',
      'email': 'lucia@upc.edu.pe',
      'phone': '+51987654321',
      'password': 'Secreta123',
    });
    expect(await const FlutterSecureStorage().read(key: _tokenKey), isNull);
  });

  test('register 409 resumes the email verification of an unverified '
      'account', () async {
    final repository = repositoryFor((request) async {
      if (request.url.path == '/api/v1/auth/register') {
        return _json({'message': 'Email already registered'}, 409);
      }
      return _json({
        'status': 403,
        'message': 'Email not verified',
        'code': 'EMAIL_NOT_VERIFIED',
        'purpose': 'EMAIL_VERIFICATION',
        'challengeId': 'challenge-email',
        'maskedEmail': 'l***@upc.edu.pe',
        'expiresIn': 600,
        'resendAvailableIn': 60,
      }, 403);
    });

    final result = await repository.register(
      fullName: 'Lucía Ramos',
      email: ' lucia@upc.edu.pe ',
      phone: '987654321',
      password: 'Secreta123',
    );

    expect(result.challenge.challengeId, 'challenge-email');
    expect(result.challenge.purpose, VerificationPurpose.emailVerification);
    expect(requests.map((r) => r.url.path), [
      '/api/v1/auth/register',
      '/api/v1/auth/login',
    ]);
    expect(jsonDecode(requests.last.body), {
      'email': 'lucia@upc.edu.pe',
      'password': 'Secreta123',
    });
    expect(requests.last.headers.containsKey('Authorization'), isFalse);
    expect(unauthorizedCalls, 0);
  });

  for (final (name, login) in [
    ('wrong credentials', _json({'message': 'Bad credentials'}, 401)),
    ('a verified account', _json({'accessToken': 'leaked-token'}, 200)),
    ('a 2FA challenge', _json({'challengeId': 'c-2fa'}, 202)),
  ]) {
    test('register 409 with $name says the email is registered', () async {
      final repository = repositoryFor(
        (request) async => request.url.path == '/api/v1/auth/register'
            ? _json({'message': 'Email already registered'}, 409)
            : login,
      );

      await expectLater(
        repository.register(
          fullName: 'Lucía Ramos',
          email: 'lucia@upc.edu.pe',
          phone: '987654321',
          password: 'Otra12345',
        ),
        throwsA(
          isA<ShareWayApiException>()
              .having((e) => e.statusCode, 'status', 409)
              .having(
                (e) => e.message,
                'message',
                'El correo ya está registrado. Inicia sesión.',
              ),
        ),
      );
      expect(await const FlutterSecureStorage().read(key: _tokenKey), isNull);
      expect(repository.client.bearerToken, 'old-token');
      expect(unauthorizedCalls, 0);
    });
  }

  test('other register errors are not retried as a login', () async {
    final repository = repositoryFor(
      (_) async => _json({'message': 'Bad request'}, 400),
    );

    await expectLater(
      repository.register(
        fullName: 'Lucía Ramos',
        email: 'lucia@upc.edu.pe',
        phone: '987654321',
        password: 'Secreta123',
      ),
      throwsA(
        isA<ShareWayApiException>().having((e) => e.statusCode, 'status', 400),
      ),
    );
    expect(requests, hasLength(1));
  });

  test('sign in with 200 saves the token and loads the account', () async {
    final repository = repositoryFor((request) async {
      if (request.url.path == '/api/v1/auth/login') {
        return _json({'accessToken': 'new-token'}, 200);
      }
      expect(request.headers['Authorization'], 'Bearer new-token');
      return _json(_user, 200);
    });

    final result = await repository.signIn(
      email: 'lucia@upc.edu.pe',
      password: 'Secreta123',
    );

    expect(result, isA<AuthSuccess>());
    expect((result as AuthSuccess).account.role, 'PASSENGER');
    expect(
      await const FlutterSecureStorage().read(key: _tokenKey),
      'new-token',
    );
  });

  test('sign in with 202 asks for the 2FA code', () async {
    final repository = repositoryFor(
      (_) async => _json({
        'twoFactorRequired': true,
        'purpose': 'LOGIN_2FA',
        'challengeId': 'challenge-2fa',
        'maskedEmail': 'l***@upc.edu.pe',
        'expiresIn': 300,
        'resendAvailableIn': 30,
      }, 202),
    );

    final result = await repository.signIn(
      email: 'lucia@upc.edu.pe',
      password: 'Secreta123',
    );

    expect(result, isA<VerificationRequired>());
    final challenge = (result as VerificationRequired).challenge;
    expect(challenge.purpose, VerificationPurpose.login2fa);
    expect(challenge.challengeId, 'challenge-2fa');
    expect(challenge.expiresIn, 300);
    expect(requests, hasLength(1));
    expect(await const FlutterSecureStorage().read(key: _tokenKey), isNull);
  });

  test(
    'sign in with 403 EMAIL_NOT_VERIFIED asks to verify the email',
    () async {
      final repository = repositoryFor(
        (_) async => _json({
          'status': 403,
          'error': 'Forbidden',
          'message': 'Email not verified',
          'path': '/api/v1/auth/login',
          'code': 'EMAIL_NOT_VERIFIED',
          'challengeId': 'challenge-email',
          'purpose': 'EMAIL_VERIFICATION',
          'maskedEmail': 'l***@upc.edu.pe',
          'expiresIn': 600,
          'resendAvailableIn': 60,
        }, 403),
      );

      final result = await repository.signIn(
        email: 'lucia@upc.edu.pe',
        password: 'Secreta123',
      );

      expect(result, isA<VerificationRequired>());
      final challenge = (result as VerificationRequired).challenge;
      expect(challenge.purpose, VerificationPurpose.emailVerification);
      expect(challenge.challengeId, 'challenge-email');
      expect(challenge.maskedEmail, 'l***@upc.edu.pe');
    },
  );

  test('wrong credentials still throw and do not close the session', () async {
    final repository = repositoryFor(
      (_) async => _json({'message': 'Bad credentials'}, 401),
    );

    await expectLater(
      repository.signIn(email: 'lucia@upc.edu.pe', password: 'x'),
      throwsA(
        isA<ShareWayApiException>().having((e) => e.statusCode, 'status', 401),
      ),
    );
    expect(unauthorizedCalls, 0);
  });

  test('verifyCode uses the route of the challenge purpose', () async {
    final repository = repositoryFor((request) async {
      if (request.url.path.startsWith('/api/v1/auth/')) {
        return _json({'accessToken': 'verified-token'}, 200);
      }
      return _json(_user, 200);
    });

    await repository.verifyCode(_emailChallenge, ' 123456 ');
    await repository.verifyCode(
      const VerificationChallenge(
        challengeId: 'challenge-2fa',
        purpose: VerificationPurpose.login2fa,
        maskedEmail: '',
        expiresIn: 0,
        resendAvailableIn: 0,
      ),
      '654321',
    );

    final verifyRequests = requests
        .where((r) => r.url.path.startsWith('/api/v1/auth/'))
        .toList();
    expect(verifyRequests.map((r) => r.url.path), [
      '/api/v1/auth/email/verify',
      '/api/v1/auth/2fa/verify',
    ]);
    expect(jsonDecode(verifyRequests.first.body), {
      'challengeId': 'challenge-1',
      'code': '123456',
    });
    expect(
      verifyRequests.every((r) => !r.headers.containsKey('Authorization')),
      isTrue,
    );
    expect(
      await const FlutterSecureStorage().read(key: _tokenKey),
      'verified-token',
    );
  });

  test('INVALID_CODE keeps the remaining attempts', () async {
    final repository = repositoryFor(
      (_) async => _json({
        'status': 400,
        'message': 'Invalid code',
        'code': 'INVALID_CODE',
        'remainingAttempts': 3,
        'challengeId': 'challenge-1',
      }, 400),
    );

    await expectLater(
      repository.verifyCode(_emailChallenge, '000000'),
      throwsA(
        isA<ShareWayApiException>()
            .having((e) => e.code, 'code', 'INVALID_CODE')
            .having((e) => e.remainingAttempts, 'remainingAttempts', 3)
            .having((e) => e.challengeId, 'challengeId', 'challenge-1'),
      ),
    );
  });

  test('a 401 from a code route does not close the session', () async {
    final repository = repositoryFor(
      (_) async => _json({'message': 'Unauthorized'}, 401),
    );

    await expectLater(
      repository.verifyCode(_emailChallenge, '123456'),
      throwsA(isA<ShareWayApiException>()),
    );
    await expectLater(
      repository.resendCode(_emailChallenge),
      throwsA(isA<ShareWayApiException>()),
    );
    expect(unauthorizedCalls, 0);
  });

  test('resendCode refreshes the timers of the same challenge', () async {
    final repository = repositoryFor(
      (_) async => _json({
        'expiresIn': 540,
        'resendAvailableIn': 90,
        'remainingResends': 2,
      }, 202),
    );

    final challenge = await repository.resendCode(_emailChallenge);

    expect(requests.single.url.path, '/api/v1/auth/challenges/resend');
    expect(jsonDecode(requests.single.body), {'challengeId': 'challenge-1'});
    expect(challenge.challengeId, 'challenge-1');
    expect(challenge.purpose, VerificationPurpose.emailVerification);
    expect(challenge.expiresIn, 540);
    expect(challenge.resendAvailableIn, 90);
  });

  test('RESEND_COOLDOWN exposes resendAvailableIn and Retry-After', () async {
    final repository = repositoryFor(
      (_) async => _json(
        {
          'status': 429,
          'message': 'Wait before requesting another code',
          'code': 'RESEND_COOLDOWN',
          'resendAvailableIn': 42,
        },
        429,
        headers: {'retry-after': '42'},
      ),
    );

    await expectLater(
      repository.resendCode(_emailChallenge),
      throwsA(
        isA<ShareWayApiException>()
            .having((e) => e.code, 'code', 'RESEND_COOLDOWN')
            .having((e) => e.resendAvailableIn, 'resendAvailableIn', 42)
            .having((e) => e.retryAfter, 'retryAfter', 42),
      ),
    );
  });
}
