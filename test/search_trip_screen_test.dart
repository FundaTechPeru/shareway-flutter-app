import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shareway_flutter_app/auth/application/session_controller.dart';
import 'package:shareway_flutter_app/passenger/models/trip_request_models.dart';
import 'package:shareway_flutter_app/passenger/presentation/views/search/search_results_screen.dart';
import 'package:shareway_flutter_app/passenger/presentation/views/search/search_trip_screen.dart';
import 'package:shareway_flutter_app/shared/data/shareway_api_client.dart';
import 'package:shareway_flutter_app/shared/theme/app_theme.dart';

void main() {
  late List<http.Request> requests;

  Future<void> pumpSearch(WidgetTester tester) async {
    requests = [];
    final client = ShareWayApiClient(
      baseUrl: 'https://gateway.example',
      client: MockClient((request) async {
        requests.add(request);
        if (request.method == 'POST' &&
            request.url.path == '/api/v1/trip-requests') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              ...body,
              'id': 'req-1',
              'passengerId': 'u-1',
              'status': 'PENDING_MATCH',
            }),
            201,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('[]', 200);
      }),
    )..bearerToken = 'token';
    final session = SessionController.withClient(client);
    addTearDown(session.dispose);
    await tester.pumpWidget(
      SessionScope(
        controller: session,
        child: MaterialApp(
          theme: AppTheme.light,
          home: SearchTripScreen(today: DateTime(2026, 12, 1, 6, 30)),
          onGenerateRoute: (settings) => MaterialPageRoute(
            settings: settings,
            builder: (_) => const Scaffold(body: Text('results')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pick(WidgetTester tester, String key, String label) async {
    await tester.tap(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
    final option = find.widgetWithText(ListTile, label);
    await tester.scrollUntilVisible(
      option,
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(option);
    await tester.pumpAndSettle();
  }

  Future<void> search(WidgetTester tester) async {
    final button = find.text('Buscar viajes');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  testWidgets('shows real dates from today instead of fixed days', (
    tester,
  ) async {
    await pumpSearch(tester);

    expect(find.text('Hoy'), findsOneWidget);
    expect(find.text('Mañana'), findsOneWidget);
    // 2026-12-01 is a Tuesday.
    expect(find.text('Jue 3'), findsOneWidget);
    expect(find.text('Vie 4'), findsOneWidget);
    expect(find.text('Jue 8'), findsNothing);
  });

  testWidgets('asks for different origin and destination', (tester) async {
    await pumpSearch(tester);

    await search(tester);
    expect(find.text('Elige el origen.'), findsOneWidget);

    await pick(tester, 'pick-origin', 'PUCP');
    await pick(tester, 'pick-destination', 'PUCP');
    await search(tester);

    expect(
      find.text('El origen y el destino deben ser distintos.'),
      findsOneWidget,
    );
    expect(
      requests.where(
        (r) => r.url.path == '/api/v1/trip-requests' && r.method == 'POST',
      ),
      isEmpty,
    );
  });

  testWidgets('sends the chosen places, date and time range', (tester) async {
    await pumpSearch(tester);

    await pick(tester, 'pick-origin', 'PUCP');
    expect(find.text('Zona de búsqueda: San Miguel'), findsOneWidget);
    await pick(tester, 'pick-destination', 'UPC Monterrico');
    await tester.tap(find.text('Mañana'));
    await tester.pump();
    await search(tester);

    final create = requests.firstWhere(
      (r) => r.method == 'POST' && r.url.path == '/api/v1/trip-requests',
    );
    expect(jsonDecode(create.body), {
      'originLabel': 'PUCP',
      'destinationLabel': 'UPC Monterrico',
      'operationZone': 'SAN_MIGUEL',
      'originLat': -12.0691,
      'originLng': -77.0796,
      'destinationLat': -12.104,
      'destinationLng': -76.9631,
      'travelDate': '2026-12-02',
      'earliestDeparture': '07:00',
      'latestDeparture': '09:00',
      'seatsRequested': 1,
    });
    expect(
      requests.any(
        (r) =>
            r.method == 'POST' &&
            r.url.path == '/api/v1/trip-requests/req-1/match-proposals',
      ),
      isTrue,
    );
    expect(find.text('results'), findsOneWidget);
  });

  testWidgets('results show the backend proposals, not demo trips', (
    tester,
  ) async {
    final session = SessionController.withClient(
      ShareWayApiClient(
        baseUrl: 'https://gateway.example',
        client: MockClient((_) async => http.Response('[]', 200)),
      ),
    );
    addTearDown(session.dispose);
    final request = TripRequest.fromJson(const {
      'id': 'req-1',
      'originLabel': 'PUCP',
      'destinationLabel': 'UPC Monterrico',
      'operationZone': 'SAN_MIGUEL',
      'travelDate': '2026-12-02',
      'earliestDeparture': '07:00:00',
      'latestDeparture': '09:00:00',
      'seatsRequested': 1,
      'status': 'PROPOSED',
    });
    final proposals = [
      MatchProposal.fromJson(const {
        'id': 'p-1',
        'groupId': 'g-1',
        'driverId': 'd-1',
        'availableDate': '2026-12-02',
        'startTime': '07:15:00',
        'endTime': '08:45:00',
        'estimatedFare': 8.4,
        'estimatedDurationMinutes': 35,
        'status': 'PROPOSED',
      }),
      MatchProposal.fromJson(const {
        'id': 'p-2',
        'groupId': null,
        'driverId': 'd-2',
        'estimatedFare': 6,
        'estimatedDurationMinutes': 20,
        'status': 'EXPIRED',
      }),
    ];

    await tester.pumpWidget(
      SessionScope(
        controller: session,
        child: MaterialApp(
          theme: AppTheme.light,
          home: SearchResultsScreen(
            args: SearchResultsArgs(request: request, proposals: proposals),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('2 viajes disponibles'), findsOneWidget);
    expect(find.text('07:15 – 08:45'), findsOneWidget);
    expect(find.text('S/ 8.40'), findsOneWidget);
    expect(find.text('Vencida'), findsOneWidget);
    // Only the bookable proposal offers "Reservar".
    expect(find.text('Reservar'), findsOneWidget);
    expect(find.text('Conductor'), findsNothing);
    expect(find.text('4.8'), findsNothing);
  });
}
