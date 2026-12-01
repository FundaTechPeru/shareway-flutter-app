import '../../shared/data/api_format.dart';
import '../../shared/data/shareway_api_client.dart';
import '../models/booking_models.dart';
import '../models/trip_request_models.dart';
import 'booking_repository.dart';
import 'trip_request_repository.dart';

/// The passenger's bookings joined with their trip requests (route and
/// schedule). Single source of "Mis viajes" and of "Tu próximo viaje".
class MyTrips {
  MyTrips({
    required List<BookingResponse> bookings,
    required List<TripRequest> requests,
    DateTime? today,
  }) : bookings = List.unmodifiable(bookings),
       requests = {for (final request in requests) request.id: request},
       _today = apiDate(today ?? DateTime.now());

  static final empty = MyTrips(bookings: const [], requests: const []);

  final List<BookingResponse> bookings;
  final Map<String, TripRequest> requests;
  final String _today;

  bool get isEmpty => bookings.isEmpty && requests.isEmpty;

  TripRequest? requestOf(BookingResponse booking) =>
      requests[booking.requestId];

  String _sortKey(BookingResponse booking) {
    final request = requestOf(booking);
    return request == null
        ? ''
        : '${request.travelDate} ${request.earliestDeparture}';
  }

  /// "Próximos": bookings not finished, soonest first.
  List<BookingResponse> get upcoming =>
      bookings.where((b) => !b.status.isFinished).toList()
        ..sort((a, b) => _sortKey(a).compareTo(_sortKey(b)));

  /// "Pasados": finished or cancelled bookings, newest first.
  List<BookingResponse> get past =>
      bookings.where((b) => b.status.isFinished).toList()
        ..sort((a, b) => _sortKey(b).compareTo(_sortKey(a)));

  /// Requests from today on that are still waiting for a booking.
  List<TripRequest> get pendingRequests {
    final booked = {for (final b in bookings) b.requestId};
    return requests.values
        .where(
          (r) =>
              !booked.contains(r.id) &&
              (r.status == TripRequestStatus.pendingMatch ||
                  r.status == TripRequestStatus.proposed) &&
              r.travelDate.compareTo(_today) >= 0,
        )
        .toList()
      ..sort((a, b) => a.travelDate.compareTo(b.travelDate));
  }

  /// "Tu próximo viaje": the first of [upcoming], if any.
  BookingResponse? get nextBooking {
    final list = upcoming;
    return list.isEmpty ? null : list.first;
  }
}

/// Loads [MyTrips] from `GET /bookings` and `GET /trip-requests`.
class MyTripsRepository {
  MyTripsRepository({required ShareWayApiClient client})
    : _bookings = BookingRepository(client: client),
      _requests = TripRequestRepository(client: client);

  final BookingRepository _bookings;
  final TripRequestRepository _requests;

  Future<MyTrips> load() async {
    final results = await Future.wait([
      _bookings.getMyBookings(),
      _requests.getMyTripRequests(),
    ]);
    return MyTrips(
      bookings: results[0] as List<BookingResponse>,
      requests: results[1] as List<TripRequest>,
    );
  }
}
