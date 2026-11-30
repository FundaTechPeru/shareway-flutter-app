import 'package:flutter/material.dart';

import '../../../../auth/application/session_controller.dart';
import '../../../../shared/data/api_format.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../models/booking_models.dart';
import '../../../models/trip_request_models.dart';
import '../../../repositories/booking_repository.dart';
import '../../../repositories/trip_request_repository.dart';
import '../booking/booking_detail_screen.dart';
import '../search/search_results_screen.dart';
import 'recurring_trips_tab.dart';

/// PAS-08 · Mis viajes
///
/// Contiene las dos pestañas del módulo: "Viajes" (PAS-08) y
/// "Recurrentes" (PAS-18).
class TripsScreen extends StatelessWidget {
  const TripsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Mis viajes'),
          bottom: const TabBar(
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.ink2,
            labelStyle: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            unselectedLabelStyle: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
            indicatorColor: AppColors.primary,
            indicatorWeight: 2.5,
            indicatorSize: TabBarIndicatorSize.label,
            tabs: [
              Tab(text: 'Viajes'),
              Tab(text: 'Recurrentes'),
            ],
          ),
        ),
        body: const TabBarView(children: [_TripsTab(), RecurringTripsTab()]),
      ),
    );
  }
}

/// "Viajes": the passenger's bookings (`GET /bookings`) joined with their
/// trip requests (`GET /trip-requests`) for the route and schedule, plus the
/// requests that are still waiting for a booking.
class _TripsTab extends StatefulWidget {
  const _TripsTab();

  @override
  State<_TripsTab> createState() => _TripsTabState();
}

class _TripsTabState extends State<_TripsTab> {
  late final _client = SessionScope.read(context).client;
  late final _bookingRepository = BookingRepository(client: _client);
  late final _requestRepository = TripRequestRepository(client: _client);

  List<BookingResponse> _bookings = const [];
  Map<String, TripRequest> _requests = const {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _bookings.isEmpty && _requests.isEmpty;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _bookingRepository.getMyBookings(),
        _requestRepository.getMyTripRequests(),
      ]);
      if (!mounted) return;
      setState(() {
        _bookings = results[0] as List<BookingResponse>;
        _requests = {
          for (final request in results[1] as List<TripRequest>)
            request.id: request,
        };
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudieron cargar tus viajes.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _sortKey(BookingResponse booking) {
    final request = _requests[booking.requestId];
    return request == null
        ? ''
        : '${request.travelDate} ${request.earliestDeparture}';
  }

  Future<void> _openBooking(BookingResponse booking) async {
    await Navigator.of(context).pushNamed(
      BookingDetailScreen.routeName,
      arguments: BookingDetailArgs(
        bookingId: booking.bookingId,
        booking: booking,
        request: _requests[booking.requestId],
      ),
    );
    if (mounted) _load();
  }

  Future<void> _openRequest(TripRequest request) async {
    await Navigator.of(context).pushNamed(
      SearchResultsScreen.routeName,
      arguments: SearchResultsArgs(request: request),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    final upcoming = _bookings.where((b) => !b.status.isFinished).toList()
      ..sort((a, b) => _sortKey(a).compareTo(_sortKey(b)));
    final past = _bookings.where((b) => b.status.isFinished).toList()
      ..sort((a, b) => _sortKey(b).compareTo(_sortKey(a)));
    final booked = {for (final b in _bookings) b.requestId};
    final today = apiDate(DateTime.now());
    final pending =
        _requests.values
            .where(
              (r) =>
                  !booked.contains(r.id) &&
                  (r.status == TripRequestStatus.pendingMatch ||
                      r.status == TripRequestStatus.proposed) &&
                  r.travelDate.compareTo(today) >= 0,
            )
            .toList()
          ..sort((a, b) => a.travelDate.compareTo(b.travelDate));

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
        children: [
          if (_error != null) ...[
            Text(_error!, style: const TextStyle(color: AppColors.error)),
            TextButton(onPressed: _load, child: const Text('Reintentar')),
            const SizedBox(height: 12),
          ],
          const _SectionLabel('Próximos'),
          if (upcoming.isEmpty)
            const _EmptyNote('No tienes reservas próximas.')
          else
            for (final booking in upcoming) ...[
              _BookingTile(
                booking: booking,
                request: _requests[booking.requestId],
                onTap: () => _openBooking(booking),
              ),
              const SizedBox(height: 12),
            ],
          if (pending.isNotEmpty) ...[
            const SizedBox(height: 12),
            const _SectionLabel('Solicitudes sin reservar'),
            for (final request in pending) ...[
              _RequestTile(
                request: request,
                onTap: () => _openRequest(request),
              ),
              const SizedBox(height: 12),
            ],
          ],
          const SizedBox(height: 12),
          const _SectionLabel('Pasados'),
          if (past.isEmpty)
            const _EmptyNote('Aún no tienes viajes terminados.')
          else
            for (final booking in past) ...[
              _BookingTile(
                booking: booking,
                request: _requests[booking.requestId],
                onTap: () => _openBooking(booking),
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(fontWeight: FontWeight.w600, color: AppColors.ink),
      ),
    );
  }
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(text, style: AppTypography.support),
  );
}

String _scheduleOf(TripRequest request) {
  final date = parseApiDate(request.travelDate);
  return '${date == null ? request.travelDate : relativeDayLabel(date)}'
      ' · ${request.window}';
}

class _TileFrame extends StatelessWidget {
  const _TileFrame({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppColors.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.body.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(subtitle, style: AppTypography.support),
                ],
              ),
            ),
            const SizedBox(width: 8),
            trailing,
          ],
        ),
      ),
    );
  }
}

class _BookingTile extends StatelessWidget {
  const _BookingTile({
    required this.booking,
    required this.request,
    required this.onTap,
  });

  final BookingResponse booking;
  final TripRequest? request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final amount = booking.formattedAmount;
    final trip = request;
    return _TileFrame(
      icon: Icons.directions_car_outlined,
      title: trip?.route ?? 'Reserva',
      subtitle: [if (trip != null) _scheduleOf(trip), ?amount].join(' · '),
      trailing: Text(
        booking.status.label,
        style: AppTypography.support.copyWith(
          fontWeight: FontWeight.w600,
          color: booking.status == BookingStatus.cancelled
              ? AppColors.error
              : AppColors.primary,
        ),
      ),
      onTap: onTap,
    );
  }
}

class _RequestTile extends StatelessWidget {
  const _RequestTile({required this.request, required this.onTap});

  final TripRequest request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _TileFrame(
    icon: Icons.search,
    title: request.route,
    subtitle: _scheduleOf(request),
    trailing: Text(
      request.status.label,
      style: AppTypography.support.copyWith(fontWeight: FontWeight.w600),
    ),
    onTap: onTap,
  );
}
