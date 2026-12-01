import 'package:flutter/material.dart';

import '../../../../auth/application/session_controller.dart';
import '../../../../shared/data/api_format.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/coming_soon.dart';
import '../../../../shared/widgets/section_header.dart';
import '../../../models/booking_models.dart';
import '../../../models/trip_request_models.dart';
import '../../../repositories/my_trips_repository.dart';
import '../../passenger_shell.dart';
import '../search/search_trip_screen.dart';
import '../trips/trips_screen.dart';

/// PAS-01 · Inicio
///
/// "Tu próximo viaje" is the soonest of the passenger's upcoming bookings
/// (same source as Mis viajes → Próximos). It reloads every time
/// [refreshSignal] changes (the shell bumps it when the tab is shown again)
/// and after coming back from a pushed screen.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.refreshSignal = 0, this.repository});

  final int refreshSignal;

  /// Injected in tests; by default it uses the session's client.
  final MyTripsRepository? repository;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final MyTripsRepository _repository =
      widget.repository ??
      MyTripsRepository(client: SessionScope.read(context).client);

  MyTrips? _trips;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) _load();
  }

  Future<void> _load() async {
    try {
      final trips = await _repository.load();
      if (mounted) {
        setState(() {
          _trips = trips;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _push(Future<void> Function() navigation) async {
    await navigation();
    if (mounted) _load();
  }

  void _openSearch() => _push(
    () => Navigator.of(context).pushNamed<void>(SearchTripScreen.routeName),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: RefreshIndicator(
        onRefresh: _load,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Header(),
              // La tarjeta de búsqueda monta sobre el borde del encabezado.
              SizedBox(
                height: 40,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: AppSpacing.screenMargin,
                      right: AppSpacing.screenMargin,
                      top: -36,
                      child: _SearchCard(onTap: _openSearch),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screenMargin,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionHeader(
                      title: 'Tu próximo viaje',
                      actionLabel: 'Ver todos',
                      onAction: () =>
                          PassengerShellScope.of(context).goToTab(1),
                    ),
                    _nextTrip(),
                    const SizedBox(height: AppSpacing.lg),
                    const SectionHeader(title: 'Rutas populares'),
                    const EmptyState(
                      icon: Icons.alt_route,
                      title: 'Aún no hay rutas populares',
                      message:
                          'Pronto verás aquí las rutas más buscadas de tu '
                          'zona.',
                      action: ComingSoonBadge(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _nextTrip() {
    final trips = _trips;
    if (trips == null) {
      if (!_failed) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return EmptyState(
        icon: Icons.cloud_off_outlined,
        title: 'No se pudo cargar tu próximo viaje',
        action: TextButton(onPressed: _load, child: const Text('Reintentar')),
      );
    }
    final booking = trips.nextBooking;
    if (booking == null) {
      return EmptyState(
        icon: Icons.event_available_outlined,
        title: 'Aún no tienes viajes próximos',
        message: 'Busca un viaje compartido y reserva tu asiento.',
        action: FilledButton.icon(
          onPressed: _openSearch,
          icon: const Icon(Icons.search, size: 19),
          label: const Text('Buscar viaje'),
        ),
      );
    }
    final request = trips.requestOf(booking);
    return _NextTripCard(
      booking: booking,
      request: request,
      onTap: () => _push(() => openBookingDetail(context, booking, request)),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final fullName = SessionScope.of(context).account?.fullName.trim() ?? '';
    final greeting = fullName.isEmpty
        ? 'Hola'
        : 'Hola, ${fullName.split(RegExp(r'\s+')).first}';

    return Container(
      width: double.infinity,
      color: AppColors.primary,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenMargin,
        AppSpacing.lg,
        AppSpacing.screenMargin,
        46,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              greeting,
              style: const TextStyle(
                fontSize: 24,
                height: 1.2,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          GestureDetector(
            onTap: () => PassengerShellScope.of(context).goToTab(2),
            behavior: HitTestBehavior.opaque,
            child: Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: Color(0x1FFFFFFF),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.notifications_outlined,
                color: Colors.white,
                size: 23,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchCard extends StatelessWidget {
  const _SearchCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 76,
      child: AppCard(
        radius: AppSpacing.radiusLg,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        onTap: onTap,
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: const BoxDecoration(
                color: AppColors.primarySoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.search,
                color: AppColors.primary,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '¿A dónde vas?',
                    style: AppTypography.body.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Programa tu viaje compartido',
                    style: AppTypography.support,
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.ink3),
          ],
        ),
      ),
    );
  }
}

const _weekdays = ['LUN', 'MAR', 'MIÉ', 'JUE', 'VIE', 'SÁB', 'DOM'];
const _months = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

class _NextTripCard extends StatelessWidget {
  const _NextTripCard({
    required this.booking,
    required this.request,
    required this.onTap,
  });

  final BookingResponse booking;
  final TripRequest? request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final trip = request;
    final date = parseApiDate(trip?.travelDate);
    final amount = booking.formattedAmount;
    final confirmed = !booking.status.isPending;

    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 54,
            height: 66,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
            child: date == null
                ? const Icon(
                    Icons.directions_car_outlined,
                    color: AppColors.primaryDark,
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _weekdays[date.weekday - 1],
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      Text(
                        '${date.day}',
                        style: const TextStyle(
                          fontSize: 24,
                          height: 1.15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      Text(
                        _months[date.month - 1],
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.ink2,
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  trip?.route ?? 'Reserva',
                  style: AppTypography.body.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink,
                  ),
                ),
                if (trip != null) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(
                        Icons.schedule,
                        size: 15,
                        color: AppColors.ink2,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          tripScheduleLabel(trip),
                          style: AppTypography.support,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 9),
                Row(
                  children: [
                    _StatusBadge(
                      label: booking.status.label,
                      confirmed: confirmed,
                    ),
                    const Spacer(),
                    if (amount != null)
                      Text(
                        amount,
                        style: AppTypography.label.copyWith(
                          color: AppColors.ink3,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          const Icon(Icons.chevron_right, color: AppColors.ink3),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.confirmed});

  final String label;
  final bool confirmed;

  @override
  Widget build(BuildContext context) {
    final color = confirmed ? AppColors.success : AppColors.warning;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: confirmed ? AppColors.successSoft : AppColors.accentSoft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            confirmed ? Icons.check_circle : Icons.hourglass_top,
            size: 13,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
