import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shareway_flutter_app/passenger/models/booking_models.dart';
import 'package:shareway_flutter_app/passenger/models/trip_request_models.dart';
import 'package:shareway_flutter_app/passenger/repositories/booking_repository.dart';
import 'package:shareway_flutter_app/passenger/repositories/fare_repository.dart';
import 'package:shareway_flutter_app/passenger/repositories/payment_method_repository.dart';
import 'package:shareway_flutter_app/passenger/repositories/payment_repository.dart';
import 'package:shareway_flutter_app/passenger/repositories/trip_request_repository.dart';
import 'package:shareway_flutter_app/shared/data/places.dart';
import 'package:shareway_flutter_app/shared/data/shareway_api_client.dart';

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// TripRequestResponse as Trip Planning returns it (LocalTime with seconds).
const _tripRequestJson = {
  'id': '11111111-1111-1111-1111-111111111111',
  'passengerId': '99999999-9999-9999-9999-999999999999',
  'originLabel': 'PUCP',
  'destinationLabel': 'UPC Monterrico',
  'operationZone': 'SAN_MIGUEL',
  'travelDate': '2026-12-02',
  'earliestDeparture': '07:00:00',
  'latestDeparture': '09:00:00',
  'seatsRequested': 2,
  'status': 'PENDING_MATCH',
  'createdAt': '2026-11-30T12:00:00Z',
};

void main() {
  late List<http.Request> requests;

  setUp(() => requests = []);

  ShareWayApiClient clientFor(
    Future<http.Response> Function(http.Request request) handler,
  ) {
    final client = ShareWayApiClient(
      baseUrl: 'https://gateway.example',
      client: MockClient((request) {
        requests.add(request);
        return handler(request);
      }),
    )..bearerToken = 'token';
    addTearDown(client.close);
    return client;
  }

  group('TripRequestRepository', () {
    test('sends the catalog coordinates and the origin zone', () async {
      final repository = TripRequestRepository(
        client: clientFor((_) async => _json(_tripRequestJson, 201)),
      );

      final request = await repository.createTripRequest(
        origin: findPlace('pucp')!,
        destination: findPlace('upc-monterrico')!,
        travelDate: DateTime(2026, 12, 2),
        earliestDeparture: '07:00',
        latestDeparture: '09:00',
        seatsRequested: 2,
      );

      final sent = requests.single;
      expect(sent.method, 'POST');
      expect(sent.url.path, '/api/v1/trip-requests');
      expect(jsonDecode(sent.body), {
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
        'seatsRequested': 2,
      });
      expect(request.id, '11111111-1111-1111-1111-111111111111');
      expect(request.status, TripRequestStatus.pendingMatch);
    });

    test('rejects the same place as origin and destination', () async {
      final repository = TripRequestRepository(
        client: clientFor((_) async => _json(_tripRequestJson, 201)),
      );

      await expectLater(
        repository.createTripRequest(
          origin: findPlace('pucp')!,
          destination: findPlace('pucp')!,
          travelDate: DateTime(2026, 12, 2),
          earliestDeparture: '07:00',
          latestDeparture: '09:00',
        ),
        throwsArgumentError,
      );
      expect(requests, isEmpty);
    });

    test('parses TripRequestResponse with HH:mm times', () async {
      final repository = TripRequestRepository(
        client: clientFor((_) async => _json([_tripRequestJson])),
      );

      final request = (await repository.getMyTripRequests()).single;

      expect(request.originLabel, 'PUCP');
      expect(request.destinationLabel, 'UPC Monterrico');
      expect(request.operationZone, 'SAN_MIGUEL');
      expect(request.travelDate, '2026-12-02');
      expect(request.earliestDeparture, '07:00');
      expect(request.latestDeparture, '09:00');
      expect(request.seatsRequested, 2);
      expect(request.route, 'PUCP → UPC Monterrico');
    });

    test('parses MatchProposalResponse without invented data', () async {
      final repository = TripRequestRepository(
        client: clientFor(
          (_) async => _json([
            {
              'id': 'p-1',
              'groupId': 'g-1',
              'driverId': 'd-1',
              'availableDate': '2026-12-02',
              'startTime': '07:15:00',
              'endTime': '08:45:00',
              'estimatedFare': 8.4,
              'estimatedDurationMinutes': 35,
              'status': 'PROPOSED',
              'createdAt': '2026-11-30T12:00:01Z',
            },
            {
              'id': 'p-legacy',
              'groupId': null,
              'driverId': 'd-2',
              'availableDate': null,
              'startTime': null,
              'endTime': null,
              'estimatedFare': '6.50',
              'estimatedDurationMinutes': 20,
              'status': 'PROPOSED',
            },
          ]),
        ),
      );

      final proposals = await repository.generateMatchProposals('req-1');

      expect(requests.single.method, 'POST');
      expect(
        requests.single.url.path,
        '/api/v1/trip-requests/req-1/match-proposals',
      );
      final first = proposals.first;
      expect(first.groupId, 'g-1');
      expect(first.window, '07:15 – 08:45');
      expect(first.estimatedFare, 8.4);
      expect(first.estimatedDurationMinutes, 35);
      expect(first.canBeBooked, isTrue);
      expect(proposals.last.estimatedFare, 6.5);
      expect(proposals.last.canBeBooked, isFalse);
    });
  });

  group('BookingRepository', () {
    const bookingJson = {
      'bookingId': 'b-1',
      'groupId': 'g-1',
      'requestId': 'req-1',
      'status': 'CONFIRMED',
      'estimatedAmount': 8.4,
      'currency': 'PEN',
      'boardingPin': '004271',
      'qrToken': '9f86d081884c7d659a2feaa0c55ad015',
    };

    test('creates the booking with the Idempotency-Key header', () async {
      final repository = BookingRepository(
        client: clientFor(
          (_) async => _json({
            'bookingId': 'b-1',
            'groupId': 'g-1',
            'requestId': 'req-1',
            'status': 'REQUESTED',
            'estimatedAmount': 8.4,
            'currency': 'PEN',
          }, 202),
        ),
      );

      final booking = await repository.createBooking(
        requestId: 'req-1',
        groupId: 'g-1',
        idempotencyKey: 'key-1',
        paymentMethodId: 'pm-1',
      );
      await repository.createBooking(
        requestId: 'req-1',
        groupId: 'g-1',
        idempotencyKey: 'key-1',
      );

      expect(requests.first.url.path, '/api/v1/bookings');
      expect(requests.first.headers['Idempotency-Key'], 'key-1');
      expect(requests.first.headers.containsKey('X-User-Id'), isFalse);
      expect(jsonDecode(requests.first.body), {
        'requestId': 'req-1',
        'groupId': 'g-1',
        'paymentMethodId': 'pm-1',
      });
      expect(jsonDecode(requests.last.body), {
        'requestId': 'req-1',
        'groupId': 'g-1',
      });
      expect(requests.last.headers['Idempotency-Key'], 'key-1');
      expect(booking.status, BookingStatus.requested);
      expect(booking.formattedAmount, 'S/ 8.40');
    });

    test('lists my bookings with their boarding codes', () async {
      final repository = BookingRepository(
        client: clientFor((_) async => _json([bookingJson])),
      );

      final booking = (await repository.getMyBookings()).single;

      expect(requests.single.method, 'GET');
      expect(requests.single.url.path, '/api/v1/bookings');
      expect(booking.bookingId, 'b-1');
      expect(booking.requestId, 'req-1');
      expect(booking.status, BookingStatus.confirmed);
      expect(booking.boardingPin, '004271');
      expect(booking.qrToken, isNotNull);
      expect(booking.status.isCancellable, isTrue);
    });

    test('reads GROUPED and IN_PROGRESS statuses', () {
      expect(BookingStatus.fromString('GROUPED'), BookingStatus.grouped);
      expect(BookingStatus.fromString('IN_PROGRESS'), BookingStatus.inProgress);
      expect(BookingStatus.inProgress.isCancellable, isFalse);
    });

    test('cancels and reads the penalty', () async {
      final repository = BookingRepository(
        client: clientFor(
          (_) async => _json({
            'bookingId': 'b-1',
            'status': 'CANCELLED',
            'penaltyAmount': 2.5,
            'currency': 'PEN',
          }),
        ),
      );

      final result = await repository.cancelBooking('b-1');

      expect(requests.single.url.path, '/api/v1/bookings/b-1/cancel');
      expect(requests.single.headers.containsKey('X-User-Id'), isFalse);
      expect(result.status, BookingStatus.cancelled);
      expect(result.formattedPenalty, 'S/ 2.50');
    });
  });

  test('FareRepository asks the estimate of the group', () async {
    final repository = FareRepository(
      client: clientFor(
        (_) async =>
            _json({'amount': 8.4, 'currency': 'PEN', 'ruleVersion': 3}),
      ),
    );

    final fare = await repository.getFareEstimate('g 1');

    expect(requests.single.url.path, '/api/v1/fares/estimate');
    expect(requests.single.url.queryParameters, {'groupId': 'g 1'});
    expect(fare.formattedPrice, 'S/ 8.40');
    expect(fare.ruleVersion, 3);
  });

  group('Payments', () {
    test('registers a card with the brand enum and lists cards', () async {
      final repository = PaymentMethodRepository(
        client: clientFor((request) async {
          if (request.method == 'GET') {
            return _json([
              {
                'id': 'pm-1',
                'brand': 'MASTERCARD',
                'last4': '4444',
                'expMonth': 3,
                'expYear': 2029,
              },
            ]);
          }
          if (request.method == 'DELETE') return http.Response('', 204);
          return _json({
            'id': 'pm-1',
            'brand': 'VISA',
            'last4': '4242',
            'expMonth': 12,
            'expYear': 2028,
          }, 201);
        }),
      );

      await repository.addPaymentMethod(
        cardToken: 'tok_abc',
        brand: 'VISA',
        last4: '4242',
        expMonth: 12,
        expYear: 2028,
      );
      final cards = await repository.getPaymentMethods();
      await repository.deletePaymentMethod('pm-1');

      expect(jsonDecode(requests.first.body), {
        'cardToken': 'tok_abc',
        'brand': 'VISA',
        'last4': '4242',
        'expMonth': 12,
        'expYear': 2028,
      });
      expect(cards.single.displayTitle, 'Mastercard •••• 4444');
      expect(cards.single.displayExpiry, 'Vence 03/29');
      expect(requests.last.method, 'DELETE');
      expect(requests.last.url.path, '/api/v1/payment-methods/pm-1');
    });

    test('reads PaymentResponse amounts', () async {
      final repository = PaymentRepository(
        client: clientFor(
          (_) async => _json([
            {
              'id': 'pay-1',
              'bookingId': 'b-1',
              'passengerId': 'u-1',
              'paymentMethodId': 'pm-1',
              'status': 'AUTHORIZED',
              'authorizedAmount': 8.4,
              'capturedAmount': null,
              'currency': 'PEN',
              'providerRef': 'sim_1',
              'authorizedAt': '2026-12-02T12:00:00Z',
              'capturedAt': null,
              'voidedAt': null,
            },
          ]),
        ),
      );

      final payment = (await repository.getMyPayments()).single;

      expect(requests.single.url.path, '/api/v1/payments/me');
      expect(payment.status, 'AUTHORIZED');
      expect(payment.formattedAmount, 'S/ 8.40');
      expect(payment.paymentMethodId, 'pm-1');
    });
  });

  group('places catalog', () {
    test('matches the web catalog', () {
      expect(limaPlaces.map((p) => p.id), [
        'pueblo-libre',
        'jesus-maria',
        'magdalena',
        'san-isidro',
        'miraflores',
        'upc-monterrico',
        'upc-san-isidro',
        'pucp',
        'ulima',
        'unmsm',
      ]);
      final miraflores = findPlace('miraflores')!;
      expect(miraflores.label, 'Miraflores (Parque Kennedy)');
      expect(miraflores.operationZone, 'MIRAFLORES');
      expect(miraflores.lat, -12.1211);
      expect(miraflores.lng, -77.0297);
    });

    test('every place zone can be published by a driver', () {
      final zones = operationZones.map((z) => z.code).toSet();
      for (final place in limaPlaces) {
        expect(zones, contains(place.operationZone), reason: place.id);
      }
      expect(zoneLabel('SANTIAGO_DE_SURCO'), 'Santiago de Surco');
      expect(zoneLabel('OTRA'), 'OTRA');
    });
  });
}
