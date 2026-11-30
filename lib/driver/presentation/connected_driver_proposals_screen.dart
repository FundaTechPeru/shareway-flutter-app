import 'package:flutter/material.dart';

import '../../shared/data/api_format.dart';
import '../../shared/data/places.dart';
import '../data/driver_api_repository.dart';

class ConnectedDriverProposalsScreen extends StatefulWidget {
  const ConnectedDriverProposalsScreen({super.key, required this.repository});

  final DriverApiRepository repository;

  @override
  State<ConnectedDriverProposalsScreen> createState() =>
      _ConnectedDriverProposalsScreenState();
}

class _ConnectedDriverProposalsScreenState
    extends State<ConnectedDriverProposalsScreen> {
  List<Map<String, dynamic>> _groups = const [];
  bool _loading = true;
  bool _sending = false;
  String? _error;
  int _reloadVersion = 0;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final groups = await widget.repository.listTripGroups();
      if (!mounted) return;
      setState(() {
        _groups = groups;
        _reloadVersion++;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _respond(String id, bool accept) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(accept ? '¿Aceptar este grupo?' : '¿Rechazar este grupo?'),
        content: const Text(
          'La respuesta se enviará a Trip Planning y actualizará las reservas asociadas.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _sending = true);
    try {
      await widget.repository.respondToTripGroup(id, accept: accept);
      await _reload();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _create() async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CreateGroupSheet(repository: widget.repository),
    );
    if (created == true) await _reload();
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: _reload,
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(18),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Mis grupos de viaje',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            IconButton(onPressed: _reload, icon: const Icon(Icons.refresh)),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Registra fecha, horario y asientos para recibir solicitudes.',
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _create,
          icon: const Icon(Icons.add),
          label: const Text('Registrar grupo'),
        ),
        if (_loading) const LinearProgressIndicator(),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        if (!_loading && _error == null && _groups.isEmpty) ...[
          const SizedBox(height: 24),
          const Text('Aún no hay grupos registrados.'),
        ],
        for (final group in _groups) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${group['availableDate'] ?? ''} · '
                    '${hhmm(group['startTime'])}–${hhmm(group['endTime'])}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    '${zoneLabel('${group['operationZone'] ?? ''}')} · '
                    '${group['availableSeats'] ?? 0} asientos · '
                    '${group['status'] ?? ''}',
                  ),
                  if (group['id'] != null)
                    _GroupProposals(
                      key: ValueKey('${group['id']}-$_reloadVersion'),
                      repository: widget.repository,
                      groupId: group['id'].toString(),
                    ),
                  if (group['status'] == 'OPEN' && group['id'] != null)
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: _sending
                                ? null
                                : () => _respond(group['id'].toString(), false),
                            child: const Text('Rechazar'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton(
                            onPressed: _sending
                                ? null
                                : () => _respond(group['id'].toString(), true),
                            child: const Text('Aceptar grupo'),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

class _GroupProposals extends StatefulWidget {
  const _GroupProposals({
    super.key,
    required this.repository,
    required this.groupId,
  });

  final DriverApiRepository repository;
  final String groupId;

  @override
  State<_GroupProposals> createState() => _GroupProposalsState();
}

class _GroupProposalsState extends State<_GroupProposals> {
  late Future<List<Map<String, dynamic>>> _proposals;

  @override
  void initState() {
    super.initState();
    _proposals = widget.repository.listGroupProposals(widget.groupId);
  }

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _proposals,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('No se pudieron cargar las solicitudes del grupo.'),
            );
          }
          if (!snapshot.hasData) {
            return const LinearProgressIndicator();
          }
          final proposals = snapshot.data!;
          if (proposals.isEmpty) {
            return const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Todavía no hay solicitudes para este grupo.'),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),
              Text(
                '${proposals.length} solicitud(es)',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              for (final proposal in proposals)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    '${proposal['originLabel'] ?? ''} → '
                    '${proposal['destinationLabel'] ?? ''}',
                  ),
                  subtitle: Text(
                    '${proposal['seatsRequested'] ?? 1} asiento(s) · '
                    '${proposal['estimatedDurationMinutes'] ?? 0} min · '
                    '${proposal['status'] ?? ''}',
                  ),
                  trailing: Text('S/ ${proposal['estimatedFare'] ?? '—'}'),
                ),
            ],
          );
        },
      );
}

class _CreateGroupSheet extends StatefulWidget {
  const _CreateGroupSheet({required this.repository});

  final DriverApiRepository repository;

  @override
  State<_CreateGroupSheet> createState() => _CreateGroupSheetState();
}

class _CreateGroupSheetState extends State<_CreateGroupSheet> {
  String? _zone;
  DateTime? _date;
  TimeOfDay? _start;
  TimeOfDay? _end;
  int _seats = 4;
  bool _saving = false;
  String? _error;

  String _apiTime(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}';

  Future<void> _save() async {
    if (_zone == null) {
      setState(() => _error = 'Elige la zona donde recoges pasajeros.');
      return;
    }
    if (_date == null || _start == null || _end == null) {
      setState(() => _error = 'Selecciona fecha y ambas horas.');
      return;
    }
    if (_end!.hour * 60 + _end!.minute <= _start!.hour * 60 + _start!.minute) {
      setState(() => _error = 'La hora final debe ser posterior a la inicial.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.repository.createTripGroup(
        operationZone: _zone!,
        date: _date!,
        startTime: _apiTime(_start!),
        endTime: _apiTime(_end!),
        seats: _seats,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Nueva salida', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            'Solo te emparejamos con pasajeros que salen de la misma zona.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: const ValueKey('driver-zone'),
            initialValue: _zone,
            decoration: const InputDecoration(labelText: 'Zona de recojo'),
            items: [
              for (final zone in operationZones)
                DropdownMenuItem(value: zone.code, child: Text(zone.label)),
            ],
            onChanged: (zone) => setState(() {
              _zone = zone;
              _error = null;
            }),
          ),
          TextButton(
            onPressed: () async {
              final date = await showDatePicker(
                context: context,
                firstDate: DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 90)),
                initialDate: _date ?? DateTime.now(),
              );
              if (date != null) setState(() => _date = date);
            },
            child: Text(
              _date == null
                  ? 'Elegir fecha'
                  : '${_date!.day}/${_date!.month}/${_date!.year}',
            ),
          ),
          TextButton(
            onPressed: () async {
              final time = await showTimePicker(
                context: context,
                initialTime: _start ?? const TimeOfDay(hour: 7, minute: 0),
              );
              if (time != null) setState(() => _start = time);
            },
            child: Text(
              _start == null
                  ? 'Hora inicial'
                  : 'Inicio ${_start!.format(context)}',
            ),
          ),
          TextButton(
            onPressed: () async {
              final time = await showTimePicker(
                context: context,
                initialTime: _end ?? const TimeOfDay(hour: 9, minute: 0),
              );
              if (time != null) setState(() => _end = time);
            },
            child: Text(
              _end == null ? 'Hora final' : 'Fin ${_end!.format(context)}',
            ),
          ),
          Row(
            children: [
              const Text('Asientos'),
              const Spacer(),
              IconButton(
                onPressed: _seats > 1 ? () => setState(() => _seats--) : null,
                icon: const Icon(Icons.remove),
              ),
              Text('$_seats'),
              IconButton(
                onPressed: _seats < 7 ? () => setState(() => _seats++) : null,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Guardando…' : 'Registrar disponibilidad'),
          ),
        ],
      ),
    ),
  );
}
