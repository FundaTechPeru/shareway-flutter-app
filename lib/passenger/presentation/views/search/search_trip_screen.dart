import 'package:flutter/material.dart';

import '../../../../auth/application/session_controller.dart';
import '../../../../shared/data/api_format.dart';
import '../../../../shared/data/places.dart';
import '../../../../shared/data/shareway_api_client.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_bar.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/section_header.dart';
import '../../../models/trip_request_models.dart';
import '../../../repositories/trip_request_repository.dart';
import 'search_results_screen.dart';

/// PAS-02 · Buscar viaje
///
/// Origin and destination come from the places catalog (same as the web): the
/// request carries their coordinates and the zone of the origin district,
/// which Trip Planning uses to match the passenger with drivers.
class SearchTripScreen extends StatefulWidget {
  const SearchTripScreen({super.key, this.today});

  static const String routeName = '/passenger/search';

  /// Overrides "today" (tests).
  final DateTime? today;

  @override
  State<SearchTripScreen> createState() => _SearchTripScreenState();
}

class _SearchTripScreenState extends State<SearchTripScreen> {
  /// Quick day chips: today and the next three days.
  static const int _quickDays = 4;

  late final TripRequestRepository _repository = TripRequestRepository(
    client: SessionScope.read(context).client,
  );

  late final DateTime _today = _dateOnly(widget.today ?? DateTime.now());
  late DateTime _date = _today;
  Place? _origin;
  Place? _destination;
  TimeOfDay _from = const TimeOfDay(hour: 7, minute: 0);
  TimeOfDay _to = const TimeOfDay(hour: 9, minute: 0);
  int _seats = 1;
  bool _isLoading = false;
  String? _errorMessage;
  List<TripRequest> _recent = const [];

  @override
  void initState() {
    super.initState();
    _loadRecent();
  }

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static String _apiTime(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}';

  static int _minutes(TimeOfDay time) => time.hour * 60 + time.minute;

  Future<void> _loadRecent() async {
    try {
      final requests = await _repository.getMyTripRequests();
      requests.sort((a, b) => (b.createdAt ?? '').compareTo(a.createdAt ?? ''));
      if (mounted) setState(() => _recent = requests.take(3).toList());
    } catch (_) {
      // Recent searches are optional.
    }
  }

  Future<void> _pickPlace({required bool origin}) async {
    final place = await showModalBottomSheet<Place>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _PlacePickerSheet(
        title: origin ? '¿Desde dónde sales?' : '¿A dónde vas?',
        selected: origin ? _origin : _destination,
      ),
    );
    if (place == null || !mounted) return;
    setState(() {
      if (origin) {
        _origin = place;
      } else {
        _destination = place;
      }
      _errorMessage = null;
    });
  }

  void _swap() => setState(() {
    final origin = _origin;
    _origin = _destination;
    _destination = origin;
    _errorMessage = null;
  });

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      firstDate: _today,
      lastDate: _today.add(const Duration(days: 60)),
      initialDate: _date,
    );
    if (date != null && mounted) setState(() => _date = _dateOnly(date));
  }

  Future<void> _pickTime({required bool from}) async {
    final time = await showTimePicker(
      context: context,
      initialTime: from ? _from : _to,
    );
    if (time == null || !mounted) return;
    setState(() {
      if (from) {
        _from = time;
      } else {
        _to = time;
      }
      _errorMessage = null;
    });
  }

  void _reuse(TripRequest request) {
    final origin = findPlaceByLabel(request.originLabel);
    final destination = findPlaceByLabel(request.destinationLabel);
    final from = minutesOf(request.earliestDeparture);
    final to = minutesOf(request.latestDeparture);
    setState(() {
      _origin = origin ?? _origin;
      _destination = destination ?? _destination;
      if (from != null) _from = TimeOfDay(hour: from ~/ 60, minute: from % 60);
      if (to != null) _to = TimeOfDay(hour: to ~/ 60, minute: to % 60);
      _seats = request.seatsRequested.clamp(1, 4);
      _errorMessage = null;
    });
  }

  /// Validation message, or `null` when the form can be sent.
  String? _validate() {
    final origin = _origin;
    final destination = _destination;
    if (origin == null) return 'Elige el origen.';
    if (destination == null) return 'Elige el destino.';
    if (origin.id == destination.id) {
      return 'El origen y el destino deben ser distintos.';
    }
    if (_minutes(_to) <= _minutes(_from)) {
      return 'La hora "Hasta" debe ser posterior a "Desde".';
    }
    final now = widget.today ?? DateTime.now();
    if (_date == _today && _minutes(_to) <= now.hour * 60 + now.minute) {
      return 'Ese rango horario ya pasó. Elige una hora más tarde.';
    }
    return null;
  }

  Future<void> _search() async {
    final error = _validate();
    if (error != null) {
      setState(() => _errorMessage = error);
      return;
    }
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final request = await _repository.createTripRequest(
        origin: _origin!,
        destination: _destination!,
        travelDate: _date,
        earliestDeparture: _apiTime(_from),
        latestDeparture: _apiTime(_to),
        seatsRequested: _seats,
      );
      final proposals = await _repository.generateMatchProposals(request.id);

      if (!mounted) return;
      Navigator.of(context).pushNamed(
        SearchResultsScreen.routeName,
        arguments: SearchResultsArgs(request: request, proposals: proposals),
      );
      _loadRecent();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e is ShareWayApiException
            ? e.message
            : 'Error al buscar viajes. Intenta nuevamente.';
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final quickDates = [
      for (var i = 0; i < _quickDays; i++) _today.add(Duration(days: i)),
    ];
    final customDate = !quickDates.contains(_date);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Buscar viaje')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenMargin,
                  AppSpacing.lg,
                  AppSpacing.screenMargin,
                  AppSpacing.lg,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _RoutePickerCard(
                      origin: _origin,
                      destination: _destination,
                      onPickOrigin: () => _pickPlace(origin: true),
                      onPickDestination: () => _pickPlace(origin: false),
                      onSwap: _swap,
                    ),
                    if (_origin != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Zona de búsqueda: ${zoneLabel(_origin!.operationZone)}',
                        style: AppTypography.support,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xl),
                    const SectionHeader(title: '¿Cuándo viajas?'),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        for (var i = 0; i < quickDates.length; i++)
                          _DayChip(
                            label: switch (i) {
                              0 => 'Hoy',
                              1 => 'Mañana',
                              _ => shortDayLabel(quickDates[i]),
                            },
                            selected: _date == quickDates[i],
                            onTap: () => setState(() => _date = quickDates[i]),
                          ),
                        if (customDate)
                          _DayChip(
                            label: dayMonthLabel(_date),
                            selected: true,
                            onTap: _pickDate,
                          ),
                        _CalendarChip(onTap: _pickDate),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    const SectionHeader(title: 'Rango horario'),
                    Row(
                      children: [
                        Expanded(
                          child: _TimeField(
                            label: 'Desde',
                            value: _apiTime(_from),
                            onTap: () => _pickTime(from: true),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: _TimeField(
                            label: 'Hasta',
                            value: _apiTime(_to),
                            onTap: () => _pickTime(from: false),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Verás los viajes que salen dentro de este rango.',
                      style: AppTypography.support,
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    AppCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.event_seat_outlined,
                            size: 24,
                            color: AppColors.ink2,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              'Asientos',
                              style: AppTypography.body.copyWith(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          _StepButton(
                            icon: Icons.remove,
                            filled: false,
                            onPressed: _seats > 1
                                ? () => setState(() => _seats--)
                                : null,
                          ),
                          const SizedBox(width: 14),
                          SizedBox(
                            width: 22,
                            child: Text(
                              '$_seats',
                              textAlign: TextAlign.center,
                              style: AppTypography.highlightedData,
                            ),
                          ),
                          const SizedBox(width: 14),
                          _StepButton(
                            icon: Icons.add,
                            filled: true,
                            onPressed: _seats < 4
                                ? () => setState(() => _seats++)
                                : null,
                          ),
                        ],
                      ),
                    ),
                    if (_errorMessage != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.errorSoft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _errorMessage!,
                          style: AppTypography.support.copyWith(
                            color: AppColors.error,
                          ),
                        ),
                      ),
                    ],
                    if (_recent.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xl),
                      const SectionHeader(title: 'Búsquedas recientes'),
                      for (final request in _recent)
                        _RecentSearch(
                          title: request.route,
                          subtitle:
                              '${_travelDateLabel(request.travelDate)} · '
                              '${request.window}',
                          onTap: () => _reuse(request),
                        ),
                    ],
                  ],
                ),
              ),
            ),
            AppBottomBar(
              child: AppButton(
                label: 'Buscar viajes',
                icon: Icons.search,
                isLoading: _isLoading,
                onPressed: _isLoading ? null : _search,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _travelDateLabel(String travelDate) {
    final date = parseApiDate(travelDate);
    return date == null ? travelDate : relativeDayLabel(date, today: _today);
  }
}

class _RoutePickerCard extends StatelessWidget {
  const _RoutePickerCard({
    required this.origin,
    required this.destination,
    required this.onPickOrigin,
    required this.onPickDestination,
    required this.onSwap,
  });

  final Place? origin;
  final Place? destination;
  final VoidCallback onPickOrigin;
  final VoidCallback onPickDestination;
  final VoidCallback onSwap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  key: const ValueKey('pick-origin'),
                  onTap: onPickOrigin,
                  child: _EndPoint(
                    icon: const Icon(
                      Icons.radio_button_unchecked,
                      size: 20,
                      color: AppColors.primary,
                    ),
                    label: 'Origen',
                    value: origin?.label ?? 'Elige el origen',
                  ),
                ),
                const _DashedConnector(),
                InkWell(
                  key: const ValueKey('pick-destination'),
                  onTap: onPickDestination,
                  child: _EndPoint(
                    icon: const Icon(
                      Icons.location_on,
                      size: 21,
                      color: AppColors.warning,
                    ),
                    label: 'Destino',
                    value: destination?.label ?? 'Elige el destino',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          IconButton(
            tooltip: 'Intercambiar origen y destino',
            onPressed: onSwap,
            style: IconButton.styleFrom(
              backgroundColor: AppColors.surface,
              side: const BorderSide(color: AppColors.border),
              fixedSize: const Size(46, 46),
            ),
            icon: const Icon(
              Icons.swap_vert,
              size: 22,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bottom sheet with the catalog grouped as in the web selector.
class _PlacePickerSheet extends StatelessWidget {
  const _PlacePickerSheet({required this.title, this.selected});

  final String title;
  final Place? selected;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenMargin,
            0,
            AppSpacing.screenMargin,
            AppSpacing.lg,
          ),
          children: [
            Text(title, style: AppTypography.sectionTitle),
            for (final group in PlaceGroup.values) ...[
              const SizedBox(height: AppSpacing.md),
              Text(group.label, style: AppTypography.label),
              for (final place in limaPlaces.where((p) => p.group == group))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(place.label),
                  subtitle: Text(zoneLabel(place.operationZone)),
                  trailing: place.id == selected?.id
                      ? const Icon(Icons.check, color: AppColors.primary)
                      : null,
                  onTap: () => Navigator.of(context).pop(place),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EndPoint extends StatelessWidget {
  const _EndPoint({
    required this.icon,
    required this.label,
    required this.value,
  });

  final Widget icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        icon,
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppTypography.label),
              const SizedBox(height: 2),
              Text(
                value,
                style: AppTypography.body.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DashedConnector extends StatelessWidget {
  const _DashedConnector();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 8, top: 6, bottom: 6),
      child: Column(
        children: List.generate(
          4,
          (_) => Container(
            width: 2,
            height: 4,
            margin: const EdgeInsets.only(bottom: 4),
            decoration: BoxDecoration(
              color: AppColors.borderStrong,
              borderRadius: BorderRadius.circular(1),
            ),
          ),
        ),
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({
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

class _CalendarChip extends StatelessWidget {
  const _CalendarChip({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const ValueKey('pick-date'),
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 44,
        height: 42,
        decoration: BoxDecoration(
          color: AppColors.surface,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.border),
        ),
        child: const Icon(
          Icons.calendar_month_outlined,
          size: 20,
          color: AppColors.ink2,
        ),
      ),
    );
  }
}

class _TimeField extends StatelessWidget {
  const _TimeField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTypography.label),
        const SizedBox(height: 6),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          child: Container(
            height: 54,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(Icons.schedule, size: 19, color: AppColors.ink2),
                const SizedBox(width: 10),
                Text(value, style: AppTypography.body),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.filled, this.onPressed});

  final IconData icon;
  final bool filled;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onPressed != null;

    return SizedBox(
      width: 40,
      height: 40,
      child: IconButton(
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(width: 40, height: 40),
        style: IconButton.styleFrom(
          backgroundColor: filled ? AppColors.primarySoft : AppColors.surface,
          foregroundColor: enabled
              ? (filled ? AppColors.primary : AppColors.ink2)
              : AppColors.border,
          side: filled
              ? BorderSide.none
              : const BorderSide(color: AppColors.border),
          shape: const CircleBorder(),
        ),
        icon: Icon(icon, size: 20),
      ),
    );
  }
}

class _RecentSearch extends StatelessWidget {
  const _RecentSearch({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: Icon(Icons.schedule, size: 20, color: AppColors.ink3),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.body.copyWith(
                      fontWeight: FontWeight.w500,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: AppTypography.support),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
