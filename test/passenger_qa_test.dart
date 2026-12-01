import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shareway_flutter_app/auth/application/session_controller.dart';
import 'package:shareway_flutter_app/passenger/models/booking_models.dart';
import 'package:shareway_flutter_app/passenger/models/trip_request_models.dart';
import 'package:shareway_flutter_app/passenger/presentation/passenger_shell.dart';
import 'package:shareway_flutter_app/passenger/presentation/views/home/home_screen.dart';
import 'package:shareway_flutter_app/passenger/presentation/views/profile/blocked_users_screen.dart';
import 'package:shareway_flutter_app/passenger/presentation/views/profile/edit_profile_screen.dart';
import 'package:shareway_flutter_app/passenger/presentation/views/profile/emergency_contacts_screen.dart';
import 'package:shareway_flutter_app/passenger/presentation/views/profile/location_permission_screen.dart';
import 'package:shareway_flutter_app/passenger/presentation/views/profile/settings_screen.dart';
import 'package:shareway_flutter_app/passenger/presentation/views/search/search_trip_screen.dart';
import 'package:shareway_flutter_app/passenger/repositories/my_trips_repository.dart';
import 'package:shareway_flutter_app/shared/data/location_permission_service.dart';
import 'package:shareway_flutter_app/shared/data/shareway_api_client.dart';
import 'package:shareway_flutter_app/shared/presentation/legal_text_screen.dart';
import 'package:shareway_flutter_app/shared/presentation/notifications_screen.dart'
    as shared;

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, Object?> _request(String id, String date, {String from = 'PUCP'}) =>
    {
      'id': id,
      'passengerId': 'user-1',
      'originLabel': from,
      'destinationLabel': 'UPC Monterrico',
      'operationZone': 'LIMA',
      'travelDate': date,
      'earliestDeparture': '07:00:00',
      'latestDeparture': '08:00:00',
      'seatsRequested': 1,
      'status': 'MATCHED',
    };

Map<String, Object?> _booking(String id, String requestId, String status) => {
  'bookingId': id,
  'requestId': requestId,
  'groupId': 'group-1',
  'status': status,
  'estimatedAmount': 8.5,
  'currency': 'PEN',
};

/// Fake gateway with editable bookings and trip requests.
class _Gateway {
  List<Map<String, Object?>> bookings = [];
  List<Map<String, Object?>> requests = [];
  final calls = <String>[];

  late final client = MockClient((request) async {
    final path = request.url.path;
    calls.add(path);
    return switch (path) {
      '/api/v1/bookings' => _json(bookings),
      '/api/v1/trip-requests' => _json(requests),
      '/api/v1/users/me' => _json({
        'id': 'user-1',
        'fullName': 'Lucía Ramos Díaz',
        'email': 'lucia@upc.edu.pe',
        'phone': '+51987654321',
        'role': 'PASSENGER',
      }),
      _ => _json(const []),
    };
  });

  int count(String path) => calls.where((c) => c == path).length;
}

Future<void> _pump(WidgetTester tester, _Gateway gateway, Widget home) async {
  final session = SessionController.withClient(
    ShareWayApiClient(
      baseUrl: 'https://gateway.example',
      client: gateway.client,
    ),
  );
  addTearDown(session.dispose);
  await tester.pumpWidget(
    SessionScope(
      controller: session,
      child: MaterialApp(
        home: home,
        routes: {
          SearchTripScreen.routeName: (_) =>
              const Scaffold(body: Text('Pantalla de búsqueda')),
        },
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _inHome(Finder finder) =>
    find.descendant(of: find.byType(HomeScreen), matching: finder);

void main() {
  group('MyTrips', () {
    test('nextBooking is the soonest booking that is not finished', () {
      final trips = MyTrips(
        bookings: [
          BookingResponse.fromJson(_booking('b-late', 'r-late', 'CONFIRMED')),
          BookingResponse.fromJson(_booking('b-done', 'r-done', 'COMPLETED')),
          BookingResponse.fromJson(_booking('b-soon', 'r-soon', 'REQUESTED')),
          BookingResponse.fromJson(_booking('b-off', 'r-off', 'CANCELLED')),
        ],
        requests: [
          TripRequest.fromJson(_request('r-late', '2026-12-10')),
          TripRequest.fromJson(_request('r-done', '2026-11-01')),
          TripRequest.fromJson(_request('r-soon', '2026-12-02')),
          TripRequest.fromJson(_request('r-off', '2026-12-01')),
        ],
        today: DateTime(2026, 11, 30),
      );

      expect(trips.upcoming.map((b) => b.bookingId), ['b-soon', 'b-late']);
      expect(trips.past.map((b) => b.bookingId), ['b-off', 'b-done']);
      expect(trips.nextBooking?.bookingId, 'b-soon');
    });

    test('without bookings there is no next trip', () {
      expect(MyTrips.empty.nextBooking, isNull);
    });
  });

  group('Inicio', () {
    testWidgets('without bookings shows the empty state and opens search', (
      tester,
    ) async {
      final gateway = _Gateway();
      await _pump(tester, gateway, const PassengerShell());

      expect(
        _inHome(find.text('Aún no tienes viajes próximos')),
        findsOneWidget,
      );
      expect(_inHome(find.text('Aún no hay rutas populares')), findsOneWidget);
      // No invented data: location, demo routes or demo trip.
      expect(find.textContaining('Cerca de'), findsNothing);
      expect(find.textContaining('Lince'), findsNothing);
      expect(find.textContaining('San Isidro'), findsNothing);

      await tester.tap(_inHome(find.text('Buscar viaje')));
      await tester.pumpAndSettle();
      expect(find.text('Pantalla de búsqueda'), findsOneWidget);
    });

    testWidgets('shows the next real booking, like Mis viajes → Próximos', (
      tester,
    ) async {
      final gateway = _Gateway()
        ..requests = [_request('r-1', '2026-12-02')]
        ..bookings = [_booking('b-1', 'r-1', 'CONFIRMED')];
      await _pump(tester, gateway, const PassengerShell());

      expect(_inHome(find.text('PUCP → UPC Monterrico')), findsOneWidget);
      expect(_inHome(find.text('Confirmada')), findsOneWidget);
      expect(_inHome(find.textContaining('8.50')), findsOneWidget);
      expect(_inHome(find.text('Aún no tienes viajes próximos')), findsNothing);
    });

    testWidgets('reloads when the user comes back to Inicio', (tester) async {
      final gateway = _Gateway();
      await _pump(tester, gateway, const PassengerShell());
      expect(
        _inHome(find.text('Aún no tienes viajes próximos')),
        findsOneWidget,
      );
      final loads = gateway.count('/api/v1/bookings');

      gateway
        ..requests = [_request('r-1', '2026-12-02', from: 'Barranco')]
        ..bookings = [_booking('b-1', 'r-1', 'GROUPED')];
      await tester.tap(find.text('Perfil'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Inicio'));
      await tester.pumpAndSettle();

      expect(gateway.count('/api/v1/bookings'), greaterThan(loads));
      expect(_inHome(find.text('Barranco → UPC Monterrico')), findsOneWidget);
      expect(_inHome(find.text('Agrupada')), findsOneWidget);
    });
  });

  group('screens without endpoint show an empty state', () {
    testWidgets('Avisos, Recurrentes and the profile lists', (tester) async {
      final gateway = _Gateway();
      await _pump(tester, gateway, const PassengerShell());

      await tester.tap(find.text('Avisos'));
      await tester.pumpAndSettle();
      expect(find.text('Aún no tienes avisos'), findsOneWidget);

      await tester.tap(find.text('Mis viajes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Recurrentes'));
      await tester.pumpAndSettle();
      expect(find.text('Aún no tienes viajes recurrentes'), findsOneWidget);
    });

    testWidgets('blocked users', (tester) async {
      await _pump(tester, _Gateway(), const BlockedUsersScreen());
      expect(find.text('Aún no tienes usuarios bloqueados'), findsOneWidget);
      expect(find.textContaining('Luis'), findsNothing);
    });

    testWidgets('emergency contacts', (tester) async {
      await _pump(tester, _Gateway(), const EmergencyContactsScreen());
      expect(
        find.text('Aún no tienes contactos de emergencia'),
        findsOneWidget,
      );
      expect(find.text('Guardar contacto'), findsNothing);
    });

    testWidgets('driver notices only show samples in the offline demo', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: shared.NotificationsScreen()),
      );
      expect(find.text('Aún no tienes avisos.'), findsOneWidget);
      expect(find.text('Tu auto llega en 10 minutos'), findsNothing);

      await tester.pumpWidget(
        const MaterialApp(
          home: shared.NotificationsScreen(
            key: ValueKey('demo'),
            showDemoData: true,
          ),
        ),
      );
      expect(find.text('Tu auto llega en 10 minutos'), findsOneWidget);
    });
  });

  group('Perfil', () {
    testWidgets('"Editar perfil" edits the data of GET /users/me', (
      tester,
    ) async {
      final gateway = _Gateway();
      await _pump(tester, gateway, const EditProfileScreen());

      expect(gateway.count('/api/v1/users/me'), 1);
      expect(find.text('Lucía Ramos Díaz'), findsOneWidget);
      expect(find.text('lucia@upc.edu.pe'), findsOneWidget);
      expect(find.text('+51987654321'), findsOneWidget);
      // Name and phone are editable; the email is read-only.
      expect(find.byType(TextField), findsNWidgets(2));
      expect(find.text('Guardar cambios'), findsOneWidget);
      expect(find.text('Próximamente'), findsNothing);
      expect(find.text('Cambiar contraseña'), findsOneWidget);
      expect(find.text('Eliminar mi cuenta'), findsOneWidget);
    });

    testWidgets('Configuración opens the terms inside the app', (tester) async {
      await _pump(tester, _Gateway(), const SettingsScreen());

      expect(find.text('Próximamente'), findsWidgets);
      final terms = find.text('Términos y condiciones');
      await tester.ensureVisible(terms);
      await tester.pumpAndSettle();
      await tester.tap(terms);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(LegalTextScreen), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Términos y condiciones'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Términos shows the registration terms document', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(home: LegalTextScreen.terms(bundle: _TermsBundle())),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Términos y condiciones de uso de ShareWay'),
        findsOneWidget,
      );
    });

    testWidgets('Privacidad only shows the data and location sections', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(home: LegalTextScreen.privacy(bundle: _TermsBundle())),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('13. Datos personales'), findsOneWidget);
      expect(find.textContaining('7. Uso como conductor'), findsNothing);
    });

    test('extractSections keeps only the requested sections', () {
      const text =
          '# Título\n\n## 1. Uno\nA\n\n## 2. Dos\nB\n\n## 3. Tres\nC\n\n'
          '## Marco normativo\nD';
      expect(extractSections(text, {1, 3}), '## 1. Uno\nA\n\n## 3. Tres\nC');
    });
  });

  group('Permisos de ubicación', () {
    testWidgets('asks for the permission and shows the new state', (
      tester,
    ) async {
      final service = _FakeLocation(LocationAccess.denied);
      await tester.pumpWidget(
        MaterialApp(home: LocationPermissionScreen(service: service)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sin permiso'), findsOneWidget);

      service.next = LocationAccess.granted;
      await tester.tap(find.text('Permitir ubicación'));
      await tester.pumpAndSettle();

      expect(service.requests, 1);
      expect(find.text('Permitido'), findsOneWidget);
      expect(find.text('Permitir ubicación'), findsNothing);
      expect(find.text('Abrir ajustes'), findsNothing);
    });

    testWidgets('denied for good offers the phone settings', (tester) async {
      final service = _FakeLocation(LocationAccess.deniedForever);
      await tester.pumpWidget(
        MaterialApp(home: LocationPermissionScreen(service: service)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Denegado'), findsOneWidget);
      expect(find.text('Permitir ubicación'), findsNothing);
      await tester.tap(find.text('Abrir ajustes'));
      await tester.pumpAndSettle();
      expect(service.openedSettings, [LocationAccess.deniedForever]);
    });
  });
}

/// Serves the real terms file without the platform asset channel.
class _TermsBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    expect(key, termsAssetPath);
    final bytes = File(key).readAsBytesSync();
    return ByteData.sublistView(bytes);
  }
}

class _FakeLocation extends LocationPermissionService {
  _FakeLocation(this.next);

  LocationAccess next;
  int requests = 0;
  final openedSettings = <LocationAccess>[];

  @override
  Future<LocationAccess> check() async => next;

  @override
  Future<LocationAccess> request() async {
    requests++;
    return next;
  }

  @override
  Future<bool> openSettings(LocationAccess access) async {
    openedSettings.add(access);
    return true;
  }
}
