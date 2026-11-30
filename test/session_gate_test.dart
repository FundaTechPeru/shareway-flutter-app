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
import 'package:shareway_flutter_app/driver/data/demo_driver_repository.dart';
import 'package:shareway_flutter_app/driver/data/driver_api_repository.dart';
import 'package:shareway_flutter_app/driver/presentation/driver_controller.dart';
import 'package:shareway_flutter_app/driver/presentation/driver_shell.dart';
import 'package:shareway_flutter_app/passenger/presentation/passenger_shell.dart';
import 'package:shareway_flutter_app/shared/data/secure_session_store.dart';
import 'package:shareway_flutter_app/shared/data/shareway_api_client.dart';

const _tokenKey = 'shareway.access_token';

/// Fake gateway: `/users/me` answers with the current [role].
class _FakeGateway {
  _FakeGateway({required this.role});

  String role;
  final requests = <http.Request>[];
  bool rejectProtectedRoutes = false;

  late final client = MockClient((request) async {
    requests.add(request);
    final path = request.url.path;
    if (path == '/api/v1/auth/login' && request.method == 'POST') {
      return _json({'accessToken': 'fresh-token'});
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
  final session = SessionController(
    repository: DriverApiRepository(
      client: ShareWayApiClient(
        baseUrl: 'https://gateway.example',
        client: gateway.client,
      ),
      sessionStore: SecureSessionStore(),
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

  testWidgets('"Quiero ser conductor" is an optional profile action', (
    tester,
  ) async {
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

    expect(find.byType(DriverActivationScreen), findsNothing);
    expect(find.byType(DriverShell), findsOneWidget);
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
      '/passenger/recurring/new',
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
