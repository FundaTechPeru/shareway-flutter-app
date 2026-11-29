import '../domain/driver_api_models.dart';
import '../domain/driver_trip_api_models.dart';
import '../../shared/data/secure_session_store.dart';
import '../../shared/data/shareway_api_client.dart';

String _string(Map<String, dynamic> json, String key) =>
    json[key] is String ? json[key] as String : '';

class DriverApiRepository {
  DriverApiRepository({required this.client, SecureSessionStore? sessionStore})
    : _sessionStore = sessionStore ?? SecureSessionStore();

  final ShareWayApiClient client;
  final SecureSessionStore _sessionStore;

  Future<void> registerAccount({
    required String fullName,
    required String email,
    required String phone,
    required String password,
  }) async {
    await client.postMap('/api/v1/auth/register', {
      'fullName': fullName.trim(),
      'email': email.trim(),
      'phone': phone.replaceAll(RegExp(r'[^+0-9]'), ''),
      'password': password,
    }, authenticated: false);
  }

  Future<DriverAccountSnapshot?> restoreSession() async {
    final token = await _sessionStore.readToken();
    if (token == null || token.isEmpty) return null;
    client.bearerToken = token;
    try {
      return await _loadAccount();
    } on ShareWayApiException catch (error) {
      if (error.statusCode == 401) {
        await signOut();
        return null;
      }
      rethrow;
    }
  }

  Future<DriverAccountSnapshot> signIn({
    required String email,
    required String password,
  }) async {
    final response = await client.postMap('/api/v1/auth/login', {
      'email': email.trim(),
      'password': password,
    }, authenticated: false);
    final token = response['accessToken'];
    if (token is! String || token.isEmpty) {
      throw const ShareWayApiException(
        502,
        'El inicio de sesión no devolvió un token válido.',
      );
    }
    await _sessionStore.saveToken(token);
    client.bearerToken = token;
    try {
      return await _loadAccount();
    } catch (_) {
      await signOut();
      rethrow;
    }
  }

  Future<DriverAccountSnapshot> _loadAccount() async {
    final user = await client.getMap('/api/v1/users/me');
    final role = _string(user, 'role');
    final driverProfile = role == 'DRIVER'
        ? await client.getMap('/api/v1/users/me/driver-profile')
        : null;
    return DriverAccountSnapshot.fromJson(user, driverProfile);
  }

  Future<DriverAccountSnapshot> registerDriverProfile({
    required String licenseNumber,
    required EmergencyContactData emergencyContact,
  }) async {
    await client.postMap('/api/v1/users/me/driver-profile', {
      'licenseNumber': licenseNumber.trim().toUpperCase(),
      'emergencyContact': emergencyContact.toJson(),
    });
    return _loadAccount();
  }

  Future<void> signOut() async {
    client.bearerToken = null;
    await _sessionStore.clearToken();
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
