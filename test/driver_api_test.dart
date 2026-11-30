import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shareway_flutter_app/driver/data/driver_api_repository.dart';
import 'package:shareway_flutter_app/shared/data/shareway_api_client.dart';

void main() {
  test('completed driver trip uses accepted proposal coordinates', () async {
    final requests = <String>[];
    final client = ShareWayApiClient(
      baseUrl: 'https://gateway.example',
      client: MockClient((request) async {
        requests.add(request.url.path);
        if (request.url.path == '/api/v1/trips/mine') {
          return http.Response(
            '[{"id":"trip-1","grupoId":"group-1","estado":"Finalizado"}]',
            200,
          );
        }
        return http.Response(
          jsonEncode([
            {
              'status': 'ACCEPTED',
              'originLabel': 'Lince',
              'destinationLabel': 'San Isidro',
              'originLat': -12.088,
              'originLng': -77.043,
              'destinationLat': -12.105,
              'destinationLng': -77.023,
              'travelDate': '2026-12-01',
              'earliestDeparture': '07:00:00',
            },
          ]),
          200,
        );
      }),
    )..bearerToken = 'test-token';
    final trips = await DriverApiRepository(client: client).listMyTrips();
    expect(trips.single.statusLabel, 'Finalizado');
    expect(trips.single.route?.origin, 'Lince');
    expect(trips.single.route?.destination, 'San Isidro');
    expect(trips.single.route?.dateLabel, '01/12/2026');
    expect(trips.single.route?.timeLabel, '07:00');
    expect(trips.single.route?.points.length, 2);
    expect(requests, [
      '/api/v1/trips/mine',
      '/api/v1/driver-availabilities/group-1/match-proposals',
    ]);
    client.close();
  });

  test(
    'Driver API sends trip group and trip commands to the gateway',
    () async {
      final requests = <http.Request>[];
      final client = ShareWayApiClient(
        baseUrl: 'https://gateway.example',
        client: MockClient((request) async {
          requests.add(request);
          if (request.method == 'GET') {
            return http.Response('[]', 200);
          }
          return http.Response('{}', 200);
        }),
      )..bearerToken = 'test-token';
      final repository = DriverApiRepository(client: client);

      await repository.listTripGroups();
      await repository.listGroupProposals('group-id');
      await repository.createTripGroup(
        operationZone: 'SAN_ISIDRO',
        date: DateTime(2026, 12, 1),
        startTime: '07:00',
        endTime: '09:00',
        seats: 4,
      );
      await repository.respondToTripGroup('group-id', accept: true);
      await repository.validateBoarding(
        tripId: 'trip-id',
        bookingId: 'booking-id',
        pin: '123456',
      );
      await repository.startTrip('trip-id');
      await repository.finishTrip('trip-id');

      expect(jsonDecode(requests[2].body), {
        'operationZone': 'SAN_ISIDRO',
        'availableDate': '2026-12-01',
        'startTime': '07:00',
        'endTime': '09:00',
        'availableSeats': 4,
      });
      expect(requests.map((request) => request.url.path), [
        '/api/v1/driver-availabilities',
        '/api/v1/driver-availabilities/group-id/match-proposals',
        '/api/v1/driver-availabilities',
        '/api/v1/driver-availabilities/group-id/accept',
        '/api/v1/trips/trip-id/abordajes',
        '/api/v1/trips/trip-id/iniciar',
        '/api/v1/trips/trip-id/finalizar',
      ]);
      expect(
        requests.every(
          (request) => request.headers['Authorization'] == 'Bearer test-token',
        ),
        isTrue,
      );
      expect(jsonDecode(requests[2].body)['availableDate'], '2026-12-01');
      expect(jsonDecode(requests[4].body), {
        'reservaId': 'booking-id',
        'codigo': '123456',
        'metodo': 'Pin',
      });
      client.close();
    },
  );
}
