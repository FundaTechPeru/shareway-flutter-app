import 'package:flutter/material.dart';

import '../../../../auth/application/session_controller.dart';
import '../../../../shared/data/api_format.dart';
import '../../../../shared/data/idempotency_key.dart';
import '../../../../shared/data/shareway_api_client.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_bar.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/section_header.dart';
import '../../../models/fare_models.dart';
import '../../../models/payment_models.dart';
import '../../../models/trip_request_models.dart';
import '../../../repositories/booking_repository.dart';
import '../../../repositories/fare_repository.dart';
import '../../../repositories/payment_method_repository.dart';
import '../errors/seat_unavailable_dialog.dart';
import 'booking_detail_screen.dart';
import 'payment_methods_screen.dart';

/// Arguments of [ConfirmBookingScreen]: the request and the chosen proposal.
class ConfirmBookingArgs {
  const ConfirmBookingArgs({required this.request, required this.proposal});

  final TripRequest request;
  final MatchProposal proposal;
}

/// PAS-05 · Confirmar reserva y pago
class ConfirmBookingScreen extends StatefulWidget {
  const ConfirmBookingScreen({super.key, this.args});

  static const String routeName = '/passenger/booking/confirm';

  /// Overrides the route arguments (tests).
  final ConfirmBookingArgs? args;

  @override
  State<ConfirmBookingScreen> createState() => _ConfirmBookingScreenState();
}

class _ConfirmBookingScreenState extends State<ConfirmBookingScreen> {
  late final _client = SessionScope.read(context).client;
  late final _fareRepository = FareRepository(client: _client);
  late final _bookingRepository = BookingRepository(client: _client);
  late final _paymentMethodRepository = PaymentMethodRepository(
    client: _client,
  );

  /// One key per reservation attempt: retrying reuses it, so the backend
  /// never creates the same booking twice.
  final String _idempotencyKey = newIdempotencyKey();

  ConfirmBookingArgs? _args;
  FareEstimate? _fare;
  String? _fareError;
  bool _loadingFare = true;
  List<PaymentMethodItem> _cards = const [];
  PaymentMethodItem? _card;
  bool _loadingCards = true;
  bool _isReserving = false;
  String? _errorMessage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_args != null) return;
    _args =
        widget.args ??
        (ModalRoute.of(context)?.settings.arguments as ConfirmBookingArgs?);
    if (_args != null) {
      _loadFare();
      _loadCards();
    }
  }

  Future<void> _loadFare() async {
    setState(() {
      _loadingFare = true;
      _fareError = null;
    });
    try {
      final fare = await _fareRepository.getFareEstimate(
        _args!.proposal.groupId,
      );
      if (mounted) setState(() => _fare = fare);
    } catch (e) {
      if (mounted) {
        setState(
          () => _fareError = e is ShareWayApiException
              ? e.message
              : 'No se pudo calcular la tarifa.',
        );
      }
    } finally {
      if (mounted) setState(() => _loadingFare = false);
    }
  }

  Future<void> _loadCards() async {
    setState(() => _loadingCards = true);
    try {
      final cards = await _paymentMethodRepository.getPaymentMethods();
      if (!mounted) return;
      setState(() {
        _cards = cards;
        _card =
            cards.where((c) => c.id == _card?.id).firstOrNull ??
            cards.firstOrNull;
      });
    } catch (_) {
      if (mounted) setState(() => _cards = const []);
    } finally {
      if (mounted) setState(() => _loadingCards = false);
    }
  }

  Future<void> _manageCards() async {
    await Navigator.of(context).pushNamed(PaymentMethodsScreen.routeName);
    if (mounted) _loadCards();
  }

  Future<void> _chooseCard() async {
    final card = await showModalBottomSheet<PaymentMethodItem>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final card in _cards)
              ListTile(
                leading: const Icon(Icons.credit_card),
                title: Text(card.displayTitle),
                subtitle: card.displayExpiry.isEmpty
                    ? null
                    : Text(card.displayExpiry),
                trailing: card.id == _card?.id
                    ? const Icon(Icons.check, color: AppColors.primary)
                    : null,
                onTap: () => Navigator.of(context).pop(card),
              ),
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('Administrar tarjetas'),
              onTap: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (card == null) {
      await _manageCards();
    } else {
      setState(() => _card = card);
    }
  }

  bool get _canConfirm =>
      !_isReserving && _fare != null && _card != null && _args != null;

  Future<void> _confirmBooking() async {
    final args = _args!;
    setState(() {
      _isReserving = true;
      _errorMessage = null;
    });

    try {
      final booking = await _bookingRepository.createBooking(
        requestId: args.request.id,
        groupId: args.proposal.groupId,
        idempotencyKey: _idempotencyKey,
        paymentMethodId: _card?.id,
      );

      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed(
        BookingDetailScreen.routeName,
        arguments: BookingDetailArgs(
          bookingId: booking.bookingId,
          booking: booking,
          request: args.request,
        ),
      );
    } on ShareWayApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 409) {
        showSeatUnavailableDialog(context);
      } else {
        setState(() => _errorMessage = e.message);
      }
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _errorMessage = 'No se pudo completar la reserva. Reintenta.',
      );
    } finally {
      if (mounted) setState(() => _isReserving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final args = _args;
    if (args == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Confirmar reserva')),
        body: const Center(child: Text('Elige primero un viaje.')),
      );
    }
    final fareText = _fare?.formattedPrice;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Confirmar reserva')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenMargin,
                  AppSpacing.md,
                  AppSpacing.screenMargin,
                  AppSpacing.lg,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _TripSummary(
                      request: args.request,
                      proposal: args.proposal,
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    const SectionHeader(title: 'Precio estimado'),
                    if (_loadingFare)
                      const AppCard(
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_fare != null)
                      _PriceCard(
                        fare: _fare!,
                        seats: args.request.seatsRequested,
                      )
                    else
                      _InlineError(
                        message: _fareError ?? 'No se pudo calcular la tarifa.',
                        onRetry: _loadFare,
                      ),
                    const SizedBox(height: AppSpacing.xl),
                    const SectionHeader(title: 'Pago'),
                    if (_loadingCards)
                      const AppCard(
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_card == null)
                      _NoCardRow(onAdd: _manageCards)
                    else
                      _PaymentRow(card: _card!, onChange: _chooseCard),
                    if (_errorMessage != null) ...[
                      const SizedBox(height: 16),
                      _InlineError(message: _errorMessage!),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: EdgeInsets.only(top: 1),
                          child: Icon(
                            Icons.info_outline,
                            size: 17,
                            color: AppColors.ink3,
                          ),
                        ),
                        SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Autorizamos el monto en tu tarjeta al reservar y '
                            'lo cobramos al terminar el viaje.',
                            style: TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              fontSize: 13,
                              height: 1.4,
                              color: AppColors.ink3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            AppBottomBar(
              child: AppButton(
                label: fareText == null
                    ? 'Confirmar reserva'
                    : 'Confirmar y pagar $fareText',
                icon: Icons.lock_outline,
                isLoading: _isReserving,
                onPressed: _canConfirm ? _confirmBooking : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TripSummary extends StatelessWidget {
  const _TripSummary({required this.request, required this.proposal});

  final TripRequest request;
  final MatchProposal proposal;

  @override
  Widget build(BuildContext context) {
    final date = parseApiDate(proposal.availableDate);
    final seats = request.seatsRequested;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              if (date != null) relativeDayLabel(date),
              proposal.window,
              seats == 1 ? '1 asiento' : '$seats asientos',
            ].join(' · '),
            style: AppTypography.support.copyWith(color: AppColors.ink3),
          ),
          const SizedBox(height: 5),
          Text(
            request.route,
            style: AppTypography.highlightedData.copyWith(fontSize: 19),
          ),
          if (proposal.estimatedDurationMinutes != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                const Icon(Icons.schedule, size: 17, color: AppColors.ink2),
                const SizedBox(width: 6),
                Text(
                  'Duración estimada: ~${proposal.estimatedDurationMinutes} min',
                  style: AppTypography.support,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PriceCard extends StatelessWidget {
  const _PriceCard({required this.fare, required this.seats});

  final FareEstimate fare;
  final int seats;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        children: [
          Expanded(
            child: Text(
              seats == 1 ? 'Tarifa estimada' : 'Tarifa estimada por asiento',
              style: AppTypography.body.copyWith(
                fontWeight: FontWeight.w500,
                color: AppColors.ink,
              ),
            ),
          ),
          Text(
            fare.formattedPrice,
            style: AppTypography.highlightedData.copyWith(fontSize: 21),
          ),
        ],
      ),
    );
  }
}

class _PaymentRow extends StatelessWidget {
  const _PaymentRow({required this.card, required this.onChange});

  final PaymentMethodItem card;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.surface2,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.credit_card,
              size: 21,
              color: AppColors.ink2,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  card.displayTitle,
                  style: AppTypography.body.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink,
                  ),
                ),
                if (card.displayExpiry.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(card.displayExpiry, style: AppTypography.support),
                ],
              ],
            ),
          ),
          TextButton(onPressed: onChange, child: const Text('Cambiar')),
        ],
      ),
    );
  }
}

class _NoCardRow extends StatelessWidget {
  const _NoCardRow({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          const Icon(Icons.credit_card_off_outlined, color: AppColors.ink2),
          const SizedBox(width: AppSpacing.md),
          const Expanded(
            child: Text(
              'Agrega una tarjeta para poder reservar.',
              style: AppTypography.body,
            ),
          ),
          TextButton(onPressed: onAdd, child: const Text('Agregar')),
        ],
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.errorSoft,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: AppTypography.support.copyWith(color: AppColors.error),
            ),
          ),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Reintentar')),
        ],
      ),
    );
  }
}
