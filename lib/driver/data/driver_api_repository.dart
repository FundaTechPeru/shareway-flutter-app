import '../domain/driver_api_models.dart';
import '../domain/driver_trip_api_models.dart';
import '../../shared/data/shareway_api_client.dart';

class DriverApiRepository {
  DriverApiRepository({required this.client});

  final ShareWayApiClient client;

  /// Creates the driver profile of the signed-in account ("Quiero ser
  /// conductor"). Reload the account afterwards to see the new role.
  Future<void> registerDriverProfile({
    required String licenseNumber,
    required EmergencyContactData emergencyContact,
  }) async {
    await client.postMap('/api/v1/users/me/driver-profile', {
      'licenseNumber': licenseNumber.trim().toUpperCase(),
      'emergencyContact': emergencyContact.toJson(),
    });
  }

  Future<List<DriverVehicleData>> listVehicles() async {
    final values = await client.getList('/api/v1/drivers/me/vehicles');
    return values
        .whereType<Map<String, dynamic>>()
        .map(DriverVehicleData.fromJson)
        .toList(growable: false);
  }

  Future<DriverVehicleData> saveVehicle(DriverVehicleData vehicle) async {
    final body = vehicle.toJson();
    final response = vehicle.id == null
        ? await client.postMap('/api/v1/drivers/me/vehicles', body)
        : await client.putMap(
            '/api/v1/drivers/me/vehicles/${Uri.encodeComponent(vehicle.id!)}',
            body,
          );
    return DriverVehicleData.fromJson(response);
  }

  Future<List<DriverDocumentData>> listDocuments() async {
    final values = await client.getList('/api/v1/drivers/me/documents');
    return values
        .whereType<Map<String, dynamic>>()
        .map(DriverDocumentData.fromJson)
        .toList(growable: false);
  }

  Future<DriverDocumentData> uploadDocument({
    required String type,
    required String filename,
    required List<int> bytes,
    required String mimeType,
  }) async {
    final response = await client.uploadFile(
      path:
          '/api/v1/drivers/me/documents?type=${Uri.encodeQueryComponent(type)}',
      fieldName: 'file',
      filename: filename,
      bytes: bytes,
      mimeType: mimeType,
    );
    return DriverDocumentData.fromJson(response);
  }

  Future<List<WeeklyAvailabilitySlot>> getAvailability() async {
    final response = await client.getMap('/api/v1/drivers/me/availability');
    final slots = response['slots'];
    if (slots is! List<dynamic>) return const [];
    return slots
        .whereType<Map<String, dynamic>>()
        .map(WeeklyAvailabilitySlot.fromJson)
        .toList(growable: false);
  }

  Future<List<DriverApiTrip>> listMyTrips() async {
    final values = await client.getList('/api/v1/trips/mine');
    final trips = <DriverApiTrip>[];
    for (final value in values) {
      if (value is! Map<String, dynamic>) continue;
      final trip = DriverApiTrip.fromJson(value);
      if (trip.id.isEmpty) {
        throw const ShareWayApiException(
          502,
          'El servidor devolvió un viaje sin identificador.',
        );
      }
      if (trip.route != null || trip.groupId.isEmpty) {
        trips.add(trip);
        continue;
      }
      try {
        final proposals = await listGroupProposals(trip.groupId);
        final routes = proposals
            .map(DriverApiTripRoute.fromAcceptedProposal)
            .whereType<DriverApiTripRoute>();
        trips.add(routes.isEmpty ? trip : trip.withRoute(routes.first));
      } on ShareWayApiException {
        // Trip history stays available if Trip Planning is temporarily asleep.
        trips.add(trip);
      }
    }
    return List.unmodifiable(trips);
  }

  Future<List<Map<String, dynamic>>> listTripGroups() async {
    final values = await client.getList('/api/v1/driver-availabilities');
    return values.whereType<Map<String, dynamic>>().toList(growable: false);
  }

  Future<List<Map<String, dynamic>>> listGroupProposals(String groupId) async {
    final values = await client.getList(
      '/api/v1/driver-availabilities/$groupId/match-proposals',
    );
    return values.whereType<Map<String, dynamic>>().toList(growable: false);
  }

  Future<void> createTripGroup({
    required String operationZone,
    required DateTime date,
    required String startTime,
    required String endTime,
    required int seats,
  }) async {
    final day =
        '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
    await client.postMap('/api/v1/driver-availabilities', {
      'operationZone': operationZone.trim(),
      'availableDate': day,
      'startTime': startTime,
      'endTime': endTime,
      'availableSeats': seats,
    });
  }

  Future<void> respondToTripGroup(String id, {required bool accept}) async {
    final action = accept ? 'accept' : 'reject';
    await client.postMap('/api/v1/driver-availabilities/$id/$action', {});
  }

  Future<void> startTrip(String id) async {
    await client.postMap('/api/v1/trips/$id/iniciar', {});
  }

  Future<void> finishTrip(String id) async {
    await client.postMap('/api/v1/trips/$id/finalizar', {});
  }

  Future<void> validateBoarding({
    required String tripId,
    required String bookingId,
    required String pin,
  }) async {
    await client.postMap('/api/v1/trips/$tripId/abordajes', {
      'reservaId': bookingId,
      'codigo': pin,
      'metodo': 'Pin',
    });
  }

  Future<void> sendTripAlert(String tripId, String description) async {
    await client.postMap('/api/v1/trips/$tripId/alertas', {
      'tipo': 'EMERGENCIA',
      'descripcion': description.trim(),
    });
  }

  Future<Map<String, dynamic>> getEarningsSummary() async {
    return client.getMap('/api/v1/settlements/me/summary');
  }

  Future<void> saveAvailability(List<WeeklyAvailabilitySlot> slots) async {
    await client.putMap('/api/v1/drivers/me/availability', {
      'slots': slots.map((slot) => slot.toJson()).toList(growable: false),
    });
  }
}
