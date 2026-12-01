import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shareway_flutter_app/account/presentation/change_password_screen.dart';
import 'package:shareway_flutter_app/app.dart';
import 'package:shareway_flutter_app/auth/application/session_controller.dart';
import 'package:shareway_flutter_app/auth/presentation/auth_entry_screens.dart';
import 'package:shareway_flutter_app/passenger/presentation/passenger_shell.dart';
import 'package:shareway_flutter_app/passenger/presentation/views/profile/edit_profile_screen.dart';
import 'package:shareway_flutter_app/passenger/presentation/views/profile/settings_screen.dart';
import 'package:shareway_flutter_app/shared/data/shareway_api_client.dart';
import 'package:shareway_flutter_app/shared/widgets/coming_soon.dart';

const _tokenKey = 'shareway.access_token';

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// Fake gateway with a signed-in passenger and the account routes.
class _FakeGateway {
  Map<String, Object?> user = {
    'id': 'user-1',
    'fullName': 'Lucía Ramos',
    'email': 'lucia@upc.edu.pe',
    'phone': '987654321',
    'role': 'PASSENGER',
  };

  /// Answer of `PUT /users/me/password` and `POST /users/me/deletion`.
  http.Response Function() passwordAnswer = () => http.Response('', 204);
  http.Response Function() deletionAnswer = () => http.Response('', 204);
  final requests = <http.Request>[];

  late final client = MockClient((request) async {
    requests.add(request);
    final path = request.url.path;
    if (path == '/api/v1/users/me' && request.method == 'GET') {
      return _json(user);
    }
    if (path == '/api/v1/users/me' && request.method == 'PATCH') {
      user = {...user, ...jsonDecode(request.body) as Map<String, dynamic>};
      return _json(user);
    }
    if (path == '/api/v1/users/me/password') return passwordAnswer();
    if (path == '/api/v1/users/me/deletion') return deletionAnswer();
    return http.Response('[]', 200);
  });

  http.Request lastTo(String path) =>
      requests.lastWhere((request) => request.url.path == path);
}

http.Response _error(int status, String code) =>
    _json({'status': status, 'message': 'Error', 'code': code}, status);

Future<SessionController> _pumpSignedIn(
  WidgetTester tester,
  _FakeGateway gateway,
) async {
  FlutterSecureStorage.setMockInitialValues({_tokenKey: 'token'});
  final session = SessionController.withClient(
    ShareWayApiClient(
      baseUrl: 'https://gateway.example',
      client: gateway.client,
    ),
  );
  addTearDown(session.dispose);
  await tester.pumpWidget(ShareWayApp(session: session));
  await tester.pump(const Duration(milliseconds: 1500));
  await tester.pump();
  await tester.pump();
  expect(find.byType(PassengerShell), findsOneWidget);
  return session;
}

Future<void> _open(WidgetTester tester, String routeName) async {
  tester
      .state<NavigatorState>(find.byType(Navigator).first)
      .pushNamed(routeName);
  await tester.pumpAndSettle();
}

Future<void> _fillPasswords(
  WidgetTester tester, {
  String current = 'Actual123',
  String next = 'Nueva1234',
  String? confirm,
}) async {
  await tester.enterText(
    find.descendant(
      of: find.byKey(const ValueKey('currentPassword')),
      matching: find.byType(TextFormField),
    ),
    current,
  );
  await tester.enterText(
    find.descendant(
      of: find.byKey(const ValueKey('newPassword')),
      matching: find.byType(TextFormField),
    ),
    next,
  );
  await tester.enterText(
    find.descendant(
      of: find.byKey(const ValueKey('confirmPassword')),
      matching: find.byType(TextFormField),
    ),
    confirm ?? next,
  );
}

Finder _field(String key) => find.descendant(
  of: find.byKey(ValueKey(key)),
  matching: find.byType(TextFormField),
);

void main() {
  group('Editar perfil', () {
    testWidgets('shows editable fields and no "Próximamente"', (tester) async {
      await _pumpSignedIn(tester, _FakeGateway());
      await _open(tester, EditProfileScreen.routeName);

      expect(find.text(comingSoonLabel), findsNothing);
      expect(find.text('Lucía Ramos'), findsOneWidget);
      expect(find.text('lucia@upc.edu.pe'), findsOneWidget);
      expect(find.text('Cambiar contraseña'), findsOneWidget);
      expect(find.text('Eliminar mi cuenta'), findsOneWidget);
      final save = tester.widget<ElevatedButton>(
        find.ancestor(
          of: find.text('Guardar cambios'),
          matching: find.byType(ElevatedButton),
        ),
      );
      expect(save.onPressed, isNull);
    });

    testWidgets('saves the changes with PATCH /users/me and refreshes the '
        'session', (tester) async {
      final gateway = _FakeGateway();
      final session = await _pumpSignedIn(tester, gateway);
      await _open(tester, EditProfileScreen.routeName);

      await tester.enterText(_field('fullName'), 'Lucía Ramos Vega');
      await tester.enterText(_field('phone'), '+51 912 345 678');
      await tester.pump();
      await tester.tap(find.text('Guardar cambios'));
      await tester.pumpAndSettle();

      expect(jsonDecode(gateway.lastTo('/api/v1/users/me').body), {
        'fullName': 'Lucía Ramos Vega',
        'phone': '+51912345678',
      });
      expect(session.account?.fullName, 'Lucía Ramos Vega');
      expect(session.account?.phone, '+51912345678');
      expect(find.text(EditProfileScreen.savedMessage), findsOneWidget);
    });

    testWidgets('validates the phone before sending', (tester) async {
      final gateway = _FakeGateway();
      await _pumpSignedIn(tester, gateway);
      await _open(tester, EditProfileScreen.routeName);

      await tester.enterText(_field('phone'), '123');
      await tester.pump();
      await tester.tap(find.text('Guardar cambios'));
      await tester.pumpAndSettle();

      expect(find.text('Ingresa un número de 9 a 15 dígitos.'), findsOneWidget);
      expect(gateway.requests.where((r) => r.method == 'PATCH'), isEmpty);
    });
  });

  group('Cambiar contraseña', () {
    testWidgets('settings opens the real screen', (tester) async {
      await _pumpSignedIn(tester, _FakeGateway());
      await _open(tester, SettingsScreen.routeName);

      // The password row is a real link now (no "Próximamente" next to it).
      final row = find.ancestor(
        of: find.text('Cambiar contraseña'),
        matching: find.byType(InkWell),
      );
      expect(
        find.descendant(of: row, matching: find.byType(ComingSoonBadge)),
        findsNothing,
      );
      await tester.ensureVisible(find.text('Cambiar contraseña'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cambiar contraseña'));
      await tester.pumpAndSettle();

      expect(find.byType(ChangePasswordScreen), findsOneWidget);
    });

    testWidgets('changes the password and goes back', (tester) async {
      final gateway = _FakeGateway();
      await _pumpSignedIn(tester, gateway);
      await _open(tester, ChangePasswordScreen.routeName);

      await _fillPasswords(tester);
      await tester.tap(
        find.widgetWithText(ElevatedButton, 'Cambiar contraseña'),
      );
      await tester.pumpAndSettle();

      expect(jsonDecode(gateway.lastTo('/api/v1/users/me/password').body), {
        'currentPassword': 'Actual123',
        'newPassword': 'Nueva1234',
      });
      expect(find.byType(ChangePasswordScreen), findsNothing);
      expect(find.text(ChangePasswordScreen.successMessage), findsOneWidget);
    });

    testWidgets('the confirmation must match', (tester) async {
      final gateway = _FakeGateway();
      await _pumpSignedIn(tester, gateway);
      await _open(tester, ChangePasswordScreen.routeName);

      await _fillPasswords(tester, confirm: 'Otra1234');
      await tester.tap(
        find.widgetWithText(ElevatedButton, 'Cambiar contraseña'),
      );
      await tester.pumpAndSettle();

      expect(find.text('Las contraseñas no coinciden.'), findsOneWidget);
      expect(
        gateway.requests.where(
          (r) => r.url.path == '/api/v1/users/me/password',
        ),
        isEmpty,
      );
    });

    for (final (code, message) in [
      ('INVALID_CURRENT_PASSWORD', 'La contraseña actual no es correcta.'),
      (
        'PASSWORD_UNCHANGED',
        'La nueva contraseña debe ser distinta de la actual.',
      ),
    ]) {
      testWidgets('a 422 $code shows the message and keeps the session', (
        tester,
      ) async {
        final gateway = _FakeGateway()
          ..passwordAnswer = () => _error(422, code);
        final session = await _pumpSignedIn(tester, gateway);
        await _open(tester, ChangePasswordScreen.routeName);

        await _fillPasswords(tester);
        await tester.tap(
          find.widgetWithText(ElevatedButton, 'Cambiar contraseña'),
        );
        await tester.pumpAndSettle();

        expect(find.text(message), findsOneWidget);
        expect(find.byType(ChangePasswordScreen), findsOneWidget);
        expect(session.status, SessionStatus.signedIn);
        expect(session.notice, isNull);
      });
    }
  });

  group('Eliminar mi cuenta', () {
    Future<void> confirmDeletion(WidgetTester tester) async {
      await tester.ensureVisible(find.text('Eliminar mi cuenta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Eliminar mi cuenta'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.enterText(_field('deletePassword'), 'Actual123');
      await tester.tap(find.text('Eliminar cuenta'));
      await tester.pumpAndSettle();
    }

    testWidgets('deletes the account and goes back to the welcome with the '
        'notice', (tester) async {
      final gateway = _FakeGateway();
      final session = await _pumpSignedIn(tester, gateway);
      await _open(tester, EditProfileScreen.routeName);

      await confirmDeletion(tester);

      expect(jsonDecode(gateway.lastTo('/api/v1/users/me/deletion').body), {
        'password': 'Actual123',
      });
      expect(session.status, SessionStatus.signedOut);
      expect(await const FlutterSecureStorage().read(key: _tokenKey), isNull);
      expect(find.byType(ShareWayWelcomeScreen), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(
        find.text(SessionController.accountDeletedMessage),
        findsOneWidget,
      );

      // The notice goes away once the user moves on.
      await tester.scrollUntilVisible(
        find.text('Ya tengo cuenta'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Ya tengo cuenta'));
      await tester.pumpAndSettle();
      expect(find.text(SessionController.accountDeletedMessage), findsNothing);
    });

    testWidgets('cancel keeps everything as it was', (tester) async {
      final gateway = _FakeGateway();
      final session = await _pumpSignedIn(tester, gateway);
      await _open(tester, EditProfileScreen.routeName);

      await tester.ensureVisible(find.text('Eliminar mi cuenta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Eliminar mi cuenta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(session.status, SessionStatus.signedIn);
      expect(
        gateway.requests.where(
          (r) => r.url.path == '/api/v1/users/me/deletion',
        ),
        isEmpty,
      );
    });

    for (final (status, code, message) in [
      (422, 'INVALID_CURRENT_PASSWORD', 'La contraseña actual no es correcta.'),
      (403, 'ADMIN_ACCOUNT', 'Esta cuenta no se puede eliminar desde aquí.'),
    ]) {
      testWidgets('a $status $code shows the message and keeps the session', (
        tester,
      ) async {
        final gateway = _FakeGateway()
          ..deletionAnswer = () => _error(status, code);
        final session = await _pumpSignedIn(tester, gateway);
        await _open(tester, EditProfileScreen.routeName);

        await confirmDeletion(tester);

        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text(message), findsOneWidget);
        expect(session.status, SessionStatus.signedIn);
        expect(
          await const FlutterSecureStorage().read(key: _tokenKey),
          'token',
        );
      });
    }
  });
}
