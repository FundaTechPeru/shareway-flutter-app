import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shareway_flutter_app/driver/data/driver_api_repository.dart';
import 'package:shareway_flutter_app/shared/data/shareway_api_client.dart';

void main() {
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
        operationZone: 'LIMA_METROPOLITANA',
        date: DateTime(2026, 12, 1),
        startTime: '07:00:00',
        endTime: '09:00:00',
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
