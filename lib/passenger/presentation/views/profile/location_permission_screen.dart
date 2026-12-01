import 'package:flutter/material.dart';

import '../../../../shared/data/location_permission_service.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_card.dart';

/// "Permisos de ubicación": shows the real permission state, asks for it
/// and offers the phone settings when it was denied for good.
class LocationPermissionScreen extends StatefulWidget {
  const LocationPermissionScreen({
    super.key,
    this.service = const LocationPermissionService(),
  });

  final LocationPermissionService service;

  @override
  State<LocationPermissionScreen> createState() =>
      _LocationPermissionScreenState();
}

class _LocationPermissionScreenState extends State<LocationPermissionScreen>
    with WidgetsBindingObserver {
  LocationAccess? _access;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _run(widget.service.check);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Coming back from the phone settings may have changed the permission.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _run(widget.service.check);
  }

  Future<void> _run(Future<LocationAccess> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final access = await action();
      if (mounted) setState(() => _access = access);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'No se pudo consultar el permiso.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openSettings(LocationAccess access) async {
    final opened = await widget.service.openSettings(access);
    if (!opened && mounted) {
      setState(() => _error = 'No se pudieron abrir los ajustes.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final access = _access;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Permisos de ubicación')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenMargin,
            AppSpacing.sm,
            AppSpacing.screenMargin,
            AppSpacing.xl,
          ),
          children: [
            Text(
              'ShareWay usa tu ubicación para sugerir puntos de recojo y '
              'compartir tu viaje en curso. Solo la usa mientras la app está '
              'abierta.',
              style: AppTypography.body.copyWith(color: AppColors.ink2),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: access == null
                  ? const Center(child: CircularProgressIndicator())
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          access == LocationAccess.granted
                              ? Icons.location_on
                              : Icons.location_off_outlined,
                          color: access == LocationAccess.granted
                              ? AppColors.success
                              : AppColors.ink2,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                access.label,
                                style: AppTypography.body.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.ink,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                access.description,
                                style: AppTypography.support,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(_error!, style: const TextStyle(color: AppColors.error)),
            ],
            const SizedBox(height: AppSpacing.lg),
            if (access == LocationAccess.denied) ...[
              FilledButton(
                onPressed: _busy ? null : () => _run(widget.service.request),
                child: const Text('Permitir ubicación'),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton(
                onPressed: _busy
                    ? null
                    : () => _openSettings(LocationAccess.denied),
                child: const Text('Abrir ajustes'),
              ),
            ] else if (access != null && access.needsSettings)
              FilledButton(
                onPressed: _busy ? null : () => _openSettings(access),
                child: const Text('Abrir ajustes'),
              ),
          ],
        ),
      ),
    );
  }
}
