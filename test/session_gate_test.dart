import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shareway_flutter_app/app.dart';
import 'package:shareway_flutter_app/app_routes.dart';
import 'package:shareway_flutter_app/auth/application/session_controller.dart';
import 'package:shareway_flutter_app/auth/presentation/driver_activation_screen.dart';
import 'package:shareway_flutter_app/auth/presentation/session_gate.dart';
import 'package:shareway_flutter_app/auth/presentation/verify_code_screen.dart';
import 'package:shareway_flutter_app/driver/data/demo_driver_repository.dart';
import 'package:shareway_flutter_app/driver/presentation/driver_controller.dart';
import 'package:shareway_flutter_app/driver/presentation/driver_shell.dart';
import 'package:shareway_flutter_app/passenger/presentation/passenger_shell.dart';
import 'package:shareway_flutter_app/shared/data/shareway_api_client.dart';

const _tokenKey = 'shareway.access_token';

/// How the fake gateway answers `POST /auth/login`.
enum _LoginMode { token, twoFactor, emailNotVerified, badCredentials }

const _validCode = '123456';

Map<String, Object?> _challenge(String purpose) => {
  'purpose': purpose,
  'challengeId': 'challenge-1',
  'maskedEmail': 'l***@upc.edu.pe',
  'expiresIn': 600,
  'resendAvailableIn': 60,
};

/// Fake gateway: `/users/me` answers with the current [role].
class _FakeGateway {
  _FakeGateway({
    required this.role,
    this.loginMode = _LoginMode.token,
    this.emailTaken = false,
  });

  String role;
  _LoginMode loginMode;

  /// `POST /auth/register` answers `409` (email already registered).
  bool emailTaken;
  final requests = <http.Request>[];
  bool rejectProtectedRoutes = false;

  late final client = MockClient((request) async {
    requests.add(request);
    final path = request.url.path;
    if (path == '/api/v1/auth/register') {
      if (emailTaken) {
        return _json({'message': 'Email already registered'}, 409);
      }
      return _json(_challenge('EMAIL_VERIFICATION'), 201);
    }
    if (path == '/api/v1/auth/login' && request.method == 'POST') {
      return switch (loginMode) {
        _LoginMode.token => _json({'accessToken': 'fresh-token'}),
        _LoginMode.twoFactor => _json({
          'twoFactorRequired': true,
          ..._challenge('LOGIN_2FA'),
        }, 202),
        _LoginMode.badCredentials => _json({
          'message': 'Bad credentials',
        }, 401),
        _LoginMode.emailNotVerified => _json({
          'status': 403,
          'error': 'Forbidden',
          'message': 'Email not verified',
          'code': 'EMAIL_NOT_VERIFIED',
          ..._challenge('EMAIL_VERIFICATION'),
        }, 403),
      };
    }
    if (path == '/api/v1/auth/email/verify' ||
        path == '/api/v1/auth/2fa/verify') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      if (body['code'] != _validCode) {
        return _json({
          'message': 'Invalid code',
          'code': 'INVALID_CODE',
          'remainingAttempts': 2,
        }, 400);
      }
      return _json({'accessToken': 'verified-token'});
    }
    if (rejectProtectedRoutes) {
      return _json({'message': 'Token expirado'}, 401);
    }
    if (path == '/api/v1/users/me') {
      return _json({
        'id': 'user-1',
        'fullName': 'Lucía Ramos',
        'email': 'lucia@upc.edu.pe',
        'phone': '987654321',
        'role': role,
      });
    }
    if (path == '/api/v1/users/me/driver-profile') {
      if (request.method == 'POST') role = 'DRIVER';
      return _json({
        'userId': 'user-1',
        'status': 'PENDING',
        'licenseNumber': 'Q12345678',
      });
    }
    return http.Response('[]', 200);
  });

  static http.Response _json(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

Future<SessionController> _pumpApp(
  WidgetTester tester, {
  required _FakeGateway gateway,
  String? storedToken,
}) async {
  FlutterSecureStorage.setMockInitialValues({_tokenKey: ?storedToken});
  final session = SessionController.withClient(
    ShareWayApiClient(
      baseUrl: 'https://gateway.example',
      client: gateway.client,
    ),
  );
  addTearDown(session.dispose);
  await tester.pumpWidget(ShareWayApp(session: session));
  // Splash (1.4 s) + session restore.
  await tester.pump(const Duration(milliseconds: 1500));
  await tester.pump();
  await tester.pump();
  return session;
}

void main() {
  testWidgets('a PASSENGER session opens the passenger app', (tester) async {
    final gateway = _FakeGateway(role: 'PASSENGER');
    await _pumpApp(tester, gateway: gateway, storedToken: 'stored-token');

    expect(find.byType(PassengerShell), findsOneWidget);
    expect(find.byType(DriverShell), findsNothing);
    expect(find.byType(DriverActivationScreen), findsNothing);
    expect(find.text('Hola, Lucía'), findsOneWidget);
    final me = gateway.requests.firstWhere(
      (r) => r.url.path == '/api/v1/users/me',
    );
    expect(me.headers['Authorization'], 'Bearer stored-token');
  });

  testWidgets('a DRIVER session opens the driver app', (tester) async {
    final gateway = _FakeGateway(role: 'DRIVER');
    await _pumpApp(tester, gateway: gateway, storedToken: 'stored-token');

    expect(find.byType(DriverShell), findsOneWidget);
    expect(find.byType(PassengerShell), findsNothing);
  });

  testWidgets('without a stored token the single login is shown', (
    tester,
  ) async {
    final gateway = _FakeGateway(role: 'PASSENGER');
    await _pumpApp(tester, gateway: gateway);

    expect(find.byType(PassengerShell), findsNothing);
    expect(find.byType(DriverShell), findsNothing);

    await tester.scrollUntilVisible(find.text('Ya tengo cuenta'), 200);
    await tester.tap(find.text('Ya tengo cuenta'));
    await tester.pump();
    expect(find.byType(SignInScreen), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'lucia@upc.edu.pe',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'Secreta123');
    final submit = find.widgetWithText(FilledButton, 'Iniciar sesión');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pump();
    await tester.pump();

    expect(find.byType(PassengerShell), findsOneWidget);
    expect(
      await const FlutterSecureStorage().read(key: _tokenKey),
      'fresh-token',
    );
  });

  testWidgets('a driver signing in lands on the driver app', (tester) async {
    final gateway = _FakeGateway(role: 'DRIVER');
    final session = await _pumpApp(tester, gateway: gateway);

    await session.signIn(email: 'lucia@upc.edu.pe', password: 'Secreta123');
    await tester.pump();

    expect(find.byType(DriverShell), findsOneWidget);
    expect(find.byType(PassengerShell), findsNothing);
  });

  testWidgets('"Quiero ser conductor" creates the profile and asks to '
      'sign in again', (tester) async {
    final gateway = _FakeGateway(role: 'PASSENGER');
    await _pumpApp(tester, gateway: gateway, storedToken: 'stored-token');

    await tester.tap(find.text('Perfil'));
    await tester.pump();
    await tester.tap(find.text('Quiero ser conductor'));
    await tester.pumpAndSettle();
    expect(find.byType(DriverActivationScreen), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Q12345678');
    await tester.enterText(fields.at(1), 'Ana Ramos');
    await tester.enterText(fields.at(2), '987654321');
    await tester.enterText(fields.at(3), 'Madre');
    await tester.ensureVisible(find.text('Crear perfil de conductor'));
    await tester.tap(find.text('Crear perfil de conductor'));
    await tester.pumpAndSettle();

    final create = gateway.requests.lastWhere(
      (r) => r.url.path == '/api/v1/users/me/driver-profile',
    );
    expect(create.method, 'POST');
    expect(create.headers['Authorization'], 'Bearer stored-token');

    // The PASSENGER token cannot call driver routes: back to the login.
    expect(find.byType(DriverActivationScreen), findsNothing);
    expect(find.byType(PassengerShell), findsNothing);
    expect(find.byType(DriverShell), findsNothing);
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(
      find.text(
        'Tu perfil de conductor fue creado. Inicia sesión de nuevo para '
        'continuar.',
      ),
      findsOneWidget,
    );
    final emailField = tester.widget<TextFormField>(
      find.byType(TextFormField).at(0),
    );
    expect(emailField.controller!.text, 'lucia@upc.edu.pe');
    expect(await const FlutterSecureStorage().read(key: _tokenKey), isNull);

    // Signing in again gets a DRIVER token and opens the driver app.
    await tester.enterText(find.byType(TextFormField).at(1), 'Secreta123');
    final submit = find.widgetWithText(FilledButton, 'Iniciar sesión');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(find.byType(DriverShell), findsOneWidget);
    expect(
      await const FlutterSecureStorage().read(key: _tokenKey),
      'fresh-token',
    );
  });

  testWidgets('a 401 on a protected route closes the session', (tester) async {
    final gateway = _FakeGateway(role: 'PASSENGER');
    final session = await _pumpApp(
      tester,
      gateway: gateway,
      storedToken: 'stored-token',
    );
    expect(find.byType(PassengerShell), findsOneWidget);

    // A pushed passenger route must be dropped as well.
    final context = tester.element(find.byType(PassengerShell));
    Navigator.of(context).pushNamed('/passenger/settings');
    await tester.pumpAndSettle();

    gateway.rejectProtectedRoutes = true;
    await expectLater(
      session.client.getList('/api/v1/trip-requests'),
      throwsA(isA<ShareWayApiException>()),
    );
    await tester.pumpAndSettle();

    expect(session.account, isNull);
    expect(session.notice, SessionController.expiredSessionMessage);
    expect(find.byType(PassengerShell), findsNothing);
    expect(find.byType(SessionGate), findsOneWidget);
    expect(await const FlutterSecureStorage().read(key: _tokenKey), isNull);
  });

  testWidgets('a 401 from the login route does not close anything', (
    tester,
  ) async {
    final client = ShareWayApiClient(
      baseUrl: 'https://gateway.example',
      client: MockClient((_) async => http.Response('{}', 401)),
    )..bearerToken = 'token';
    var unauthorized = 0;
    client.onUnauthorized = () => unauthorized++;

    await expectLater(
      client.postMap('/api/v1/auth/login', const {}, authenticated: false),
      throwsA(isA<ShareWayApiException>()),
    );
    expect(unauthorized, 0);

    await expectLater(
      client.getMap('/api/v1/users/me'),
      throwsA(isA<ShareWayApiException>()),
    );
    expect(unauthorized, 1);
  });

  testWidgets('registering opens the email code and then the passenger app', (
    tester,
  ) async {
    final gateway = _FakeGateway(role: 'PASSENGER');
    await _pumpApp(tester, gateway: gateway);

    await tester.scrollUntilVisible(find.text('Crear cuenta'), 200);
    await tester.tap(find.text('Crear cuenta'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Lucía Ramos');
    await tester.enterText(fields.at(1), 'lucia@upc.edu.pe');
    await tester.enterText(fields.at(2), '987654321');
    await tester.enterText(fields.at(3), 'Secreta123');
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    final submit = find.widgetWithText(FilledButton, 'Continuar');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(find.byType(VerifyCodeScreen), findsOneWidget);
    expect(find.text('Verifica tu correo'), findsOneWidget);
    expect(find.textContaining('l***@upc.edu.pe'), findsOneWidget);
    expect(find.textContaining('SMS'), findsNothing);

    await _enterCode(tester, _validCode);

    expect(find.byType(VerifyCodeScreen), findsNothing);
    expect(find.byType(PassengerShell), findsOneWidget);
    final verify = gateway.requests.lastWhere(
      (r) => r.url.path == '/api/v1/auth/email/verify',
    );
    expect(jsonDecode(verify.body), {
      'challengeId': 'challenge-1',
      'code': _validCode,
    });
    expect(
      await const FlutterSecureStorage().read(key: _tokenKey),
      'verified-token',
    );
  });

  testWidgets('a 409 of an unverified account resumes its email code and '
      'going back keeps the challenge', (tester) async {
    final gateway = _FakeGateway(
      role: 'PASSENGER',
      loginMode: _LoginMode.emailNotVerified,
      emailTaken: true,
    );
    await _pumpApp(tester, gateway: gateway);
    await _fillRegistration(tester);

    expect(find.byType(VerifyCodeScreen), findsOneWidget);
    expect(find.text('Verifica tu correo'), findsOneWidget);
    expect(find.text('El correo ya está registrado'), findsNothing);
    final login = gateway.requests.singleWhere(
      (r) => r.url.path == '/api/v1/auth/login',
    );
    expect(jsonDecode(login.body), {
      'email': 'lucia@upc.edu.pe',
      'password': 'Secreta123',
    });

    // Back to the form: "Continuar" reopens the code without registering.
    await tester.tap(find.text('Volver'));
    await tester.pumpAndSettle();
    expect(find.byType(VerifyCodeScreen), findsNothing);
    final calls = gateway.requests.length;
    final submit = find.widgetWithText(FilledButton, 'Continuar');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(find.byType(VerifyCodeScreen), findsOneWidget);
    expect(gateway.requests.length, calls);

    await _enterCode(tester, _validCode);
    expect(find.byType(PassengerShell), findsOneWidget);
  });

  for (final mode in [_LoginMode.badCredentials, _LoginMode.token]) {
    testWidgets('a 409 whose login answers ${mode.name} asks to sign in', (
      tester,
    ) async {
      final gateway = _FakeGateway(
        role: 'PASSENGER',
        loginMode: mode,
        emailTaken: true,
      );
      await _pumpApp(tester, gateway: gateway);
      await _fillRegistration(tester);

      expect(find.byType(VerifyCodeScreen), findsNothing);
      expect(
        find.text('El correo ya está registrado. Inicia sesión.'),
        findsOneWidget,
      );
      expect(find.byType(PassengerShell), findsNothing);
      expect(await const FlutterSecureStorage().read(key: _tokenKey), isNull);
    });
  }

  testWidgets('changing the email after going back registers again', (
    tester,
  ) async {
    final gateway = _FakeGateway(role: 'PASSENGER');
    await _pumpApp(tester, gateway: gateway);
    await _fillRegistration(tester);
    await tester.tap(find.text('Volver'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).at(1),
      'otra@upc.edu.pe',
    );
    final submit = find.widgetWithText(FilledButton, 'Continuar');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    final registers = gateway.requests
        .where((r) => r.url.path == '/api/v1/auth/register')
        .map((r) => (jsonDecode(r.body) as Map)['email'])
        .toList();
    expect(registers, ['lucia@upc.edu.pe', 'otra@upc.edu.pe']);
    expect(find.byType(VerifyCodeScreen), findsOneWidget);
  });

  testWidgets('a 2FA login asks for the code and then routes by role', (
    tester,
  ) async {
    final gateway = _FakeGateway(
      role: 'DRIVER',
      loginMode: _LoginMode.twoFactor,
    );
    await _pumpApp(tester, gateway: gateway);
    await _signInFromWelcome(tester);

    expect(find.text('Verificación en dos pasos'), findsOneWidget);
    expect(find.byType(DriverShell), findsNothing);

    await _enterCode(tester, _validCode);

    expect(find.byType(VerifyCodeScreen), findsNothing);
    expect(find.byType(DriverShell), findsOneWidget);
    expect(
      gateway.requests.any((r) => r.url.path == '/api/v1/auth/2fa/verify'),
      isTrue,
    );
  });

  testWidgets('an unverified account is sent to verify its email', (
    tester,
  ) async {
    final gateway = _FakeGateway(
      role: 'PASSENGER',
      loginMode: _LoginMode.emailNotVerified,
    );
    await _pumpApp(tester, gateway: gateway);
    await _signInFromWelcome(tester);

    expect(find.byType(VerifyCodeScreen), findsOneWidget);
    expect(find.text('Verifica tu correo'), findsOneWidget);

    await _enterCode(tester, _validCode);
    expect(find.byType(PassengerShell), findsOneWidget);
  });

  test('every passenger route used with pushNamed is registered', () {
    final routes = buildAppRoutes(
      driverController: DriverController(DemoDriverRepository()),
    ).keys;
    for (final name in const [
      '/passenger',
      '/passenger/search',
      '/passenger/search/results',
      '/passenger/trip',
      '/passenger/booking',
      '/passenger/booking/confirm',
      '/passenger/booking/success',
      '/passenger/booking/cancel',
      '/passenger/boarding-code',
      '/passenger/payment-methods',
      '/passenger/rate-trip',
      '/passenger/receipt',
      '/passenger/driver',
      '/passenger/live-trip',
      '/passenger/share-location',
      '/passenger/trips/past',
      '/passenger/blocked-users',
      '/passenger/emergency-contacts',
      '/passenger/profile/edit',
      '/passenger/settings',
      '/passenger/emergency/alert',
      '/passenger/emergency/link-expired',
      '/passenger/emergency/live-tracking',
    ]) {
      expect(routes, contains(name));
    }
  });
}

/// Opens "Crear cuenta" from the welcome screen and submits the form.
Future<void> _fillRegistration(WidgetTester tester) async {
  await tester.scrollUntilVisible(find.text('Crear cuenta'), 200);
  await tester.tap(find.text('Crear cuenta'));
  await tester.pumpAndSettle();

  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), 'Lucía Ramos');
  await tester.enterText(fields.at(1), 'lucia@upc.edu.pe');
  await tester.enterText(fields.at(2), '987654321');
  await tester.enterText(fields.at(3), 'Secreta123');
  await tester.ensureVisible(find.byType(Checkbox));
  await tester.tap(find.byType(Checkbox));
  final submit = find.widgetWithText(FilledButton, 'Continuar');
  await tester.ensureVisible(submit);
  await tester.tap(submit);
  await tester.pumpAndSettle();
}

Future<void> _signInFromWelcome(WidgetTester tester) async {
  await tester.scrollUntilVisible(find.text('Ya tengo cuenta'), 200);
  await tester.tap(find.text('Ya tengo cuenta'));
  await tester.pump();
  await tester.enterText(find.byType(TextFormField).at(0), 'lucia@upc.edu.pe');
  await tester.enterText(find.byType(TextFormField).at(1), 'Secreta123');
  final submit = find.widgetWithText(FilledButton, 'Iniciar sesión');
  await tester.ensureVisible(submit);
  await tester.tap(submit);
  await tester.pumpAndSettle();
}

/// Pastes the whole code in the first box (auto-submits when complete).
Future<void> _enterCode(WidgetTester tester, String code) async {
  await tester.enterText(find.byKey(const ValueKey('otp-0')), code);
  await tester.pumpAndSettle();
}
