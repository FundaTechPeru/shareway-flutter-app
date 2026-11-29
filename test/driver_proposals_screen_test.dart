import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shareway_flutter_app/driver/data/driver_api_repository.dart';
import 'package:shareway_flutter_app/driver/presentation/connected_driver_proposals_screen.dart';
import 'package:shareway_flutter_app/shared/data/shareway_api_client.dart';
import 'package:shareway_flutter_app/shared/theme/app_theme.dart';

void main() {
  testWidgets('renders an open driver group and its actions', (tester) async {
    final client = ShareWayApiClient(
      baseUrl: 'https://gateway.example',
      client: MockClient((request) async {
        if (request.url.path.endsWith('/match-proposals')) {
          return http.Response('[]', 200);
        }
        return http.Response(
          '[{"id":"group-1","availableDate":"2026-11-30",'
          '"startTime":"07:00:00","endTime":"09:00:00",'
          '"operationZone":"LIMA_METROPOLITANA",'
          '"availableSeats":4,"status":"OPEN"}]',
          200,
        );
      }),
    )..bearerToken = 'test-token';

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ConnectedDriverProposalsScreen(
            repository: DriverApiRepository(client: client),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.textContaining('2026-11-30'), findsOneWidget);
    expect(find.text('Aceptar grupo'), findsOneWidget);
    expect(find.text('Rechazar'), findsOneWidget);
    expect(find.textContaining('Todavía no hay solicitudes'), findsOneWidget);
    client.close();
  });
}
