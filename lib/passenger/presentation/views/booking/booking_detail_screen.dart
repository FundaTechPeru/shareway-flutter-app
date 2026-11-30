import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../auth/application/session_controller.dart';
import '../../../../shared/data/api_format.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_bar.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../models/booking_models.dart';
import '../../../models/trip_request_models.dart';
import '../../../repositories/booking_repository.dart';
import '../../../repositories/trip_request_repository.dart';
import 'boarding_code_screen.dart';
import 'cancel_booking_screen.dart';

/// Arguments of [BookingDetailScreen]. [booking] and [request] are optional:
/// the screen loads what is missing from the backend.
class BookingDetailArgs {
  const BookingDetailArgs({
    required this.bookingId,
    this.booking,
    this.request,
  });

  final String bookingId;
  final BookingResponse? booking;
  final TripRequest? request;
}

/// PAS-09 · Detalle de mi reserva
class BookingDetailScreen extends StatefulWidget {
  const BookingDetailScreen({super.key, this.args});

  static const String routeName = '/passenger/booking';

  /// Overrides the route arguments (tests).
  final BookingDetailArgs? args;

  @override
  State<BookingDetailScreen> createState() => _BookingDetailScreenState();
}

class _BookingDetailScreenState extends State<BookingDetailScreen> {
  static const _pollEvery = Duration(seconds: 5);

  late final _client = SessionScope.read(context).client;
  late final _bookingRepository = BookingRepository(client: _client);
  late final _tripRequestRepository = TripRequestRepository(client: _client);

  String? _bookingId;
  BookingResponse? _booking;
  TripRequest? _request;
  String? _error;
  Timer? _pollingTimer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_bookingId != null) return;
    final args =
        widget.args ??
        (ModalRoute.of(context)?.settings.arguments as BookingDetailArgs?);
    if (args == null) return;
    _bookingId = args.bookingId;
    _booking = args.booking;
    _request = args.request;
    _refresh();
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final id = _bookingId;
    if (id == null) return;
    try {
      final booking = await _bookingRepository.getBooking(id);
      if (!mounted) return;
      setState(() {
        _booking = booking;
        _error = null;
      });
      await _loadRequest(booking.requestId);
    } catch (_) {
      if (mounted && _booking == null) {
        setState(() => _error = 'No se pudo cargar la reserva.');
      }
    }
    _schedulePolling();
  }

  Future<void> _loadRequest(String? requestId) async {
    if (_request != null || requestId == null) return;
    try {
      final requests = await _tripRequestRepository.getMyTripRequests();
      final request = requests.where((r) => r.id == requestId).firstOrNull;
      if (mounted && request != null) setState(() => _request = request);
    } catch (_) {
      // The summary is optional; the booking itself is already shown.
    }
  }

  /// Keeps polling while Booking & Pricing is still grouping/confirming.
  void _schedulePolling() {
    _pollingTimer?.cancel();
    final status = _booking?.status;
    if (!mounted || status == null || !status.isPending) return;
    _pollingTimer = Timer(_pollEvery, _refresh);
  }

  String? get _schedule {
    final request = _request;
    if (request == null) return null;
    final date = parseApiDate(request.travelDate);
    return '${date == null ? request.travelDate : relativeDayLabel(date)}'
        ' · ${request.window}';
  }

  Future<void> _cancel() async {
    await Navigator.of(context).pushNamed(
      CancelBookingScreen.routeName,
      arguments: {
        'bookingId': _bookingId,
        if (_request != null) 'route': _request!.route,
        'schedule': ?_schedule,
      },
    );
    if (mounted) _refresh();
  }

  void _openBoardingCode() {
    final pin = _booking?.boardingPin;
    if (pin == null) return;
    Navigator.of(context).pushNamed(
      BoardingCodeScreen.routeName,
      arguments: BoardingCodeArgs(
        boardingPin: pin,
        qrToken: _booking?.qrToken,
        tripLabel: _schedule,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final booking = _booking;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Mi reserva')),
      body: SafeArea(
        child: booking == null
            ? Center(
                child: _error == null
                    ? const CircularProgressIndicator()
                    : Text(_error!, style: AppTypography.body),
              )
            : Column(
                children: [
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _refresh,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.screenMargin,
                          AppSpacing.md,
                          AppSpacing.screenMargin,
                          AppSpacing.lg,
                        ),
                        children: [
                          _StatusBanner(status: booking.status),
                          const SizedBox(height: AppSpacing.md),
                          _SummaryCard(
                            request: _request,
                            schedule: _schedule,
                            booking: booking,
                          ),
                          if (booking.boardingPin != null) ...[
                            const SizedBox(height: AppSpacing.md),
                            AppCard(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.lg,
                              ),
                              child: _ActionRow(
                                icon: Icons.qr_code_2,
                                label: 'Mi código de abordaje',
                                onTap: _openBoardingCode,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (booking.status.isCancellable)
                    AppBottomBar(
                      child: SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: OutlinedButton(
                          onPressed: _cancel,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.error,
                            side: const BorderSide(color: AppColors.error),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusPill,
                              ),
                            ),
                            textStyle: AppTypography.body.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          child: const Text('Cancelar reserva'),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.status});

  final BookingStatus status;

  @override
  Widget build(BuildContext context) {
    final (
      String title,
      String detail,
      Color bg,
      Color fg,
      IconData icon,
    ) = switch (status) {
      BookingStatus.requested => (
        'Reserva solicitada',
        'Estamos autorizando el pago y apartando tu asiento.',
        AppColors.accentSoft,
        AppColors.warning,
        Icons.hourglass_top,
      ),
      BookingStatus.grouped => (
        'Reserva agrupada',
        'Ya estás en el grupo del conductor. Falta su confirmación.',
        AppColors.accentSoft,
        AppColors.warning,
        Icons.groups_outlined,
      ),
      BookingStatus.confirmed => (
        'Reserva confirmada',
        'Muestra tu código de abordaje al subir.',
        AppColors.successSoft,
        AppColors.success,
        Icons.check_circle_outline,
      ),
      BookingStatus.boarded || BookingStatus.inProgress => (
        status.label,
        '¡Buen viaje!',
        AppColors.primarySoft,
        AppColors.primary,
        Icons.directions_car,
      ),
      BookingStatus.completed => (
        'Viaje completado',
        'Gracias por viajar con ShareWay.',
        AppColors.successSoft,
        AppColors.success,
        Icons.flag_outlined,
      ),
      BookingStatus.cancelled => (
        'Reserva cancelada',
        'Esta reserva fue cancelada.',
        AppColors.errorSoft,
        AppColors.error,
        Icons.cancel_outlined,
      ),
      BookingStatus.unknown => (
        'Estado desconocido',
        'Vuelve a cargar la reserva en unos segundos.',
        AppColors.surface2,
        AppColors.ink2,
        Icons.help_outline,
      ),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: fg),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  detail,
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.4,
                    color: AppColors.ink,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.request,
    required this.schedule,
    required this.booking,
  });

  final TripRequest? request;
  final String? schedule;
  final BookingResponse booking;

  @override
  Widget build(BuildContext context) {
    final amount = booking.formattedAmount;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (schedule != null)
            Text(
              schedule!,
              style: AppTypography.support.copyWith(color: AppColors.ink3),
            ),
          const SizedBox(height: 5),
          Text(
            request?.route ?? 'Reserva',
            style: AppTypography.highlightedData.copyWith(fontSize: 19),
          ),
          if (request != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              request!.seatsRequested == 1
                  ? '1 asiento'
                  : '${request!.seatsRequested} asientos',
              style: AppTypography.support,
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          const Divider(),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              const Expanded(
                child: Text('Monto autorizado', style: AppTypography.body),
              ),
              Text(
                amount ?? '—',
                style: AppTypography.highlightedData.copyWith(fontSize: 19),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 15),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: AppColors.primarySoft,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 18, color: AppColors.primary),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.ink,
                ),
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.ink3),
          ],
        ),
      ),
    );
  }
}
