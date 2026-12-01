import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shareway_flutter_app/auth/data/auth_repository.dart';
import 'package:shareway_flutter_app/auth/presentation/auth_feedback.dart';
import 'package:shareway_flutter_app/driver/domain/driver_api_models.dart';
import 'package:shareway_flutter_app/shared/data/shareway_api_client.dart';

const _tokenKey = 'shareway.access_token';

http.Response _json(Object body, int status) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

http.Response _error(int status, String code) => _json({
  'status': status,
  'error': 'Unprocessable Entity',
  'message': 'Error $code',
  'code': code,
}, status);

const _driver = DriverAccountSnapshot(
  id: 'user-1',
  fullName: 'Lucía Ramos',
  email: 'lucia@upc.edu.pe',
  phone: '987654321',
  role: 'DRIVER',
  driverStatus: 'VERIFIED',
  licenseNumber: 'Q12345678',
  emergencyContact: EmergencyContactData(
    name: 'Ana',
    phone: '912345678',
    relationship: 'Hermana',
  ),
);

void main() {
  late List<http.Request> requests;
  late int unauthorizedCalls;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({_tokenKey: 'token'});
    requests = [];
    unauthorizedCalls = 0;
  });

  AuthRepository repositoryFor(http.Response Function(http.Request) handler) {
    final client =
        ShareWayApiClient(
            baseUrl: 'https://gateway.example',
            client: MockClient((request) async {
              requests.add(request);
              return handler(request);
            }),
          )
          ..bearerToken = 'token'
          ..onUnauthorized = () => unauthorizedCalls++;
    addTearDown(client.close);
    return AuthRepository(client: client);
  }

  group('updateProfile', () {
    test('sends PATCH /users/me with only the given fields and keeps the '
        'driver data', () async {
      final repository = repositoryFor(
        (_) => _json({
          'id': 'user-1',
          'fullName': 'Lucía Ramos',
          'email': 'lucia@upc.edu.pe',
          'phone': '+51912345678',
          'role': 'DRIVER',
        }, 200),
      );

      final account = await repository.updateProfile(
        current: _driver,
        phone: '+51 912 345 678',
      );

      final request = requests.single;
      expect(request.method, 'PATCH');
      expect(request.url.path, '/api/v1/users/me');
      expect(request.headers['Authorization'], 'Bearer token');
      expect(jsonDecode(request.body), {'phone': '+51912345678'});
      expect(account.phone, '+51912345678');
      expect(account.fullName, 'Lucía Ramos');
      expect(account.licenseNumber, 'Q12345678');
      expect(account.driverStatus, 'VERIFIED');
      expect(account.emergencyContact?.name, 'Ana');
    });

    test('trims the name', () async {
      final repository = repositoryFor(
        (_) => _json({
          'id': 'user-1',
          'fullName': 'Lucía R.',
          'email': 'lucia@upc.edu.pe',
          'phone': '987654321',
          'role': 'PASSENGER',
        }, 200),
      );

      final account = await repository.updateProfile(
        current: _driver,
        fullName: '  Lucía R. ',
      );

      expect(jsonDecode(requests.single.body), {'fullName': 'Lucía R.'});
      expect(account.fullName, 'Lucía R.');
      expect(account.role, 'PASSENGER');
    });

    test('a 400 is reported as a validation message', () async {
      final repository = repositoryFor(
        (_) => _json({'message': 'Validation failed'}, 400),
      );

      final call = repository.updateProfile(current: _driver, fullName: 'X');

      await expectLater(
        call,
        throwsA(
          isA<ShareWayApiException>().having(
            friendlyAccountMessage,
            'message',
            'Revisa los datos ingresados e inténtalo de nuevo.',
          ),
        ),
      );
      expect(unauthorizedCalls, 0);
    });
  });

  group('changePassword', () {
    test('sends PUT /users/me/password and accepts a 204', () async {
      final repository = repositoryFor((_) => http.Response('', 204));

      await repository.changePassword(
        currentPassword: 'Actual123',
        newPassword: 'Nueva1234',
      );

      final request = requests.single;
      expect(request.method, 'PUT');
      expect(request.url.path, '/api/v1/users/me/password');
      expect(jsonDecode(request.body), {
        'currentPassword': 'Actual123',
        'newPassword': 'Nueva1234',
      });
    });

    for (final (code, message) in [
      ('INVALID_CURRENT_PASSWORD', 'La contraseña actual no es correcta.'),
      (
        'PASSWORD_UNCHANGED',
        'La nueva contraseña debe ser distinta de la actual.',
      ),
    ]) {
      test('a 422 $code keeps the session open', () async {
        final repository = repositoryFor((_) => _error(422, code));

        final call = repository.changePassword(
          currentPassword: 'Actual123',
          newPassword: 'Nueva1234',
        );

        await expectLater(
          call,
          throwsA(
            isA<ShareWayApiException>()
                .having((e) => e.statusCode, 'statusCode', 422)
                .having(friendlyAccountMessage, 'message', message),
          ),
        );
        expect(unauthorizedCalls, 0);
        expect(repository.client.bearerToken, 'token');
        expect(
          await const FlutterSecureStorage().read(key: _tokenKey),
          'token',
        );
      });
    }
  });

  group('deleteAccount', () {
    test('sends POST /users/me/deletion and drops the token', () async {
      final repository = repositoryFor((_) => http.Response('', 204));

      await repository.deleteAccount(password: 'Actual123');

      final request = requests.single;
      expect(request.method, 'POST');
      expect(request.url.path, '/api/v1/users/me/deletion');
      expect(jsonDecode(request.body), {'password': 'Actual123'});
      expect(repository.client.bearerToken, isNull);
      expect(await const FlutterSecureStorage().read(key: _tokenKey), isNull);
    });

    for (final (status, code, message) in [
      (422, 'INVALID_CURRENT_PASSWORD', 'La contraseña actual no es correcta.'),
      (403, 'ADMIN_ACCOUNT', 'Esta cuenta no se puede eliminar desde aquí.'),
    ]) {
      test('a $status $code keeps the session open', () async {
        final repository = repositoryFor((_) => _error(status, code));

        final call = repository.deleteAccount(password: 'Actual123');

        await expectLater(
          call,
          throwsA(
            isA<ShareWayApiException>().having(
              friendlyAccountMessage,
              'message',
              message,
            ),
          ),
        );
        expect(unauthorizedCalls, 0);
        expect(repository.client.bearerToken, 'token');
        expect(
          await const FlutterSecureStorage().read(key: _tokenKey),
          'token',
        );
      });
    }
  });
}
