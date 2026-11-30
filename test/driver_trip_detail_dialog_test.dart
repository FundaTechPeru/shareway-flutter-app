import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shareway_flutter_app/driver/data/driver_api_repository.dart';
import 'package:shareway_flutter_app/driver/domain/driver_trip_api_models.dart';
import 'package:shareway_flutter_app/driver/presentation/connected_driver_trip_detail_screen.dart';
import 'package:shareway_flutter_app/shared/data/shareway_api_client.dart';
import 'package:shareway_flutter_app/shared/theme/app_theme.dart';

void main() {
  testWidgets('closes boarding PIN dialog after text input without errors', (
    tester,
  ) async {
    final client = ShareWayApiClient(
      baseUrl: 'https://gateway.example',
      client: MockClient((_) async => http.Response('{}', 200)),
    );
    final trip = DriverApiTrip.fromJson({
      'id': 'trip-1',
      'estado': 'Confirmado',
      'abordajes': [
        {'reservaId': 'booking-1', 'abordo': false},
      ],
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ConnectedDriverTripDetailScreen(
          trip: trip,
          repository: DriverApiRepository(client: client),
        ),
      ),
    );
    await tester.tap(find.text('Validar PIN'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '123456');
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Validar código de abordaje'), findsNothing);
    client.close();
  });
}
