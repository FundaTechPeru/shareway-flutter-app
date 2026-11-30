import 'package:flutter/material.dart';

import '../../../../auth/application/session_controller.dart';
import '../../../../shared/data/api_format.dart';
import '../../../../shared/data/places.dart';
import '../../../../shared/data/shareway_api_client.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_badge.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../models/trip_request_models.dart';
import '../../../repositories/trip_request_repository.dart';
import '../booking/confirm_booking_screen.dart';

/// Arguments of [SearchResultsScreen]. Without [proposals] the screen loads
/// the ones already generated for [request].
class SearchResultsArgs {
  const SearchResultsArgs({required this.request, this.proposals});

  final TripRequest request;
  final List<MatchProposal>? proposals;
}

/// PAS-03 · Resultados de búsqueda: the match proposals of a trip request.
class SearchResultsScreen extends StatefulWidget {
  const SearchResultsScreen({super.key, this.args});

  static const String routeName = '/passenger/search/results';

  /// Overrides the route arguments (tests).
  final SearchResultsArgs? args;

  @override
  State<SearchResultsScreen> createState() => _SearchResultsScreenState();
}

enum _Sort { earliest, cheapest }

class _SearchResultsScreenState extends State<SearchResultsScreen> {
  late final TripRequestRepository _repository = TripRequestRepository(
    client: SessionScope.read(context).client,
  );
  TripRequest? _request;
  List<MatchProposal> _proposals = const [];
  bool _isLoading = false;
  String? _error;
  _Sort _sort = _Sort.earliest;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_request != null) return;
    final args =
        widget.args ??
        (ModalRoute.of(context)?.settings.arguments as SearchResultsArgs?);
    if (args == null) return;
    _request = args.request;
    final proposals = args.proposals;
    if (proposals != null) {
      _proposals = proposals;
    } else {
      _load(() => _repository.getMatchProposals(args.request.id));
    }
  }

  Future<void> _load(Future<List<MatchProposal>> Function() fetch) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final list = await fetch();
      if (mounted) setState(() => _proposals = list);
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is ShareWayApiException
              ? e.message
              : 'No se pudieron cargar las propuestas.',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Asks the matching engine again (new departures may have been published).
  void _searchAgain() =>
      _load(() => _repository.generateMatchProposals(_request!.id));

  List<MatchProposal> get _sorted {
    final list = [..._proposals];
    switch (_sort) {
      case _Sort.earliest:
        list.sort(
          (a, b) => '${a.availableDate} ${a.startTime}'.compareTo(
            '${b.availableDate} ${b.startTime}',
          ),
        );
      case _Sort.cheapest:
        list.sort(
          (a, b) => (a.estimatedFare ?? double.infinity).compareTo(
            b.estimatedFare ?? double.infinity,
          ),
        );
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final request = _request;
    if (request == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Resultados')),
        body: const Center(child: Text('No hay una búsqueda seleccionada.')),
      );
    }
    final date = parseApiDate(request.travelDate);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(request.route, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            Text(
              '${date == null ? request.travelDate : relativeDayLabel(date)}'
              ' · ${request.window}',
              style: AppTypography.support,
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _isLoading ? null : _searchAgain,
            icon: const Icon(Icons.refresh),
            tooltip: 'Buscar de nuevo',
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? _ErrorState(message: _error!, onRetry: _searchAgain)
            : _proposals.isEmpty
            ? _EmptyResults(
                zone: zoneLabel(request.operationZone),
                onSearchAgain: _searchAgain,
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenMargin,
                  AppSpacing.md,
                  AppSpacing.screenMargin,
                  AppSpacing.xl,
                ),
                children: [
                  Row(
                    children: [
                      _SortChip(
                        label: 'Más temprano',
                        selected: _sort == _Sort.earliest,
                        onTap: () => setState(() => _sort = _Sort.earliest),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      _SortChip(
                        label: 'Menor precio',
                        selected: _sort == _Sort.cheapest,
                        onTap: () => setState(() => _sort = _Sort.cheapest),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    children: [
                      Text(
                        _proposals.length == 1
                            ? '1 viaje disponible'
                            : '${_proposals.length} viajes disponibles',
                        style: AppTypography.body.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'Precio estimado por asiento',
                        style: AppTypography.label.copyWith(
                          color: AppColors.ink3,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  for (final proposal in _sorted) ...[
                    _ProposalResultCard(
                      request: request,
                      proposal: proposal,
                      onTap: proposal.canBeBooked
                          ? () => Navigator.of(context).pushNamed(
                              ConfirmBookingScreen.routeName,
                              arguments: ConfirmBookingArgs(
                                request: request,
                                proposal: proposal,
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  const SizedBox(height: AppSpacing.xs),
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
                          'El precio final se confirma al reservar.',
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
    );
  }
}

/// PAS-E2 · Estado vacío: sin viajes disponibles.
class _EmptyResults extends StatelessWidget {
  const _EmptyResults({required this.zone, required this.onSearchAgain});

  final String zone;
  final VoidCallback onSearchAgain;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenMargin,
        AppSpacing.lg,
        AppSpacing.screenMargin,
        AppSpacing.xl,
      ),
      children: [
        const SizedBox(height: AppSpacing.xl),
        Container(
          width: 96,
          height: 96,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: AppColors.surface2,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.directions_bus,
            size: 44,
            color: AppColors.ink3,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Text(
          'No hay viajes disponibles para tu búsqueda',
          textAlign: TextAlign.center,
          style: AppTypography.sectionTitle.copyWith(
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Todavía ningún conductor publicó una salida en $zone para esa '
          'fecha y horario. Intenta con otro horario o vuelve a buscar más '
          'tarde: tu solicitud queda guardada en "Mis viajes".',
          textAlign: TextAlign.center,
          style: AppTypography.support.copyWith(height: 1.5),
        ),
        const SizedBox(height: AppSpacing.xl),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton.icon(
            onPressed: () => Navigator.of(context).pop(),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
              ),
              textStyle: AppTypography.body.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            icon: const Icon(Icons.search, size: 19),
            label: const Text('Cambiar búsqueda'),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextButton.icon(
          onPressed: onSearchAgain,
          style: TextButton.styleFrom(
            foregroundColor: AppColors.primary,
            minimumSize: const Size.fromHeight(44),
            textStyle: AppTypography.body.copyWith(fontWeight: FontWeight.w500),
          ),
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('Buscar de nuevo'),
        ),
      ],
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 44, color: AppColors.error),
          const SizedBox(height: AppSpacing.md),
          Text(message, textAlign: TextAlign.center, style: AppTypography.body),
          const SizedBox(height: AppSpacing.md),
          TextButton(onPressed: onRetry, child: const Text('Reintentar')),
        ],
      ),
    ),
  );
}

class _SortChip extends StatelessWidget {
  const _SortChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: AppTypography.body.copyWith(
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? Colors.white : AppColors.ink2,
          ),
        ),
      ),
    );
  }
}

class _ProposalResultCard extends StatelessWidget {
  const _ProposalResultCard({
    required this.request,
    required this.proposal,
    required this.onTap,
  });

  final TripRequest request;
  final MatchProposal proposal;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fare = proposal.estimatedFare;
    final date = parseApiDate(proposal.availableDate);
    final duration = proposal.estimatedDurationMinutes;
    return Opacity(
      opacity: onTap == null ? 0.55 : 1,
      child: AppCard(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    proposal.window,
                    style: AppTypography.highlightedData.copyWith(fontSize: 21),
                  ),
                ),
                Text(
                  fare == null ? '—' : formatMoney(fare, 'PEN'),
                  style: AppTypography.highlightedData.copyWith(
                    fontSize: 19,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              [
                if (date != null) relativeDayLabel(date),
                if (duration != null) '~$duration min',
              ].join(' · '),
              style: AppTypography.support,
            ),
            const SizedBox(height: AppSpacing.md),
            _RoutePoint(
              icon: const Icon(
                Icons.radio_button_unchecked,
                size: 16,
                color: AppColors.primary,
              ),
              text: request.originLabel,
            ),
            const SizedBox(height: 6),
            _RoutePoint(
              icon: const Icon(
                Icons.location_on,
                size: 17,
                color: AppColors.warning,
              ),
              text: request.destinationLabel,
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                AppBadge(
                  label: _statusLabel(proposal.status),
                  tone: proposal.canBeBooked
                      ? AppBadgeTone.primary
                      : AppBadgeTone.neutral,
                  dense: true,
                ),
                const Spacer(),
                if (onTap != null)
                  Text(
                    'Reservar',
                    style: AppTypography.body.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _statusLabel(String status) => switch (status) {
    'PROPOSED' => 'Propuesta',
    'ACCEPTED' => 'Aceptada por el conductor',
    'EXPIRED' => 'Vencida',
    'REJECTED' => 'Rechazada',
    _ => status,
  };
}

class _RoutePoint extends StatelessWidget {
  const _RoutePoint({required this.icon, required this.text});

  final Widget icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        icon,
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            text,
            style: AppTypography.body.copyWith(color: AppColors.ink),
          ),
        ),
      ],
    );
  }
}
