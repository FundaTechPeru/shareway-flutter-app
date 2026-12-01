import 'package:flutter/material.dart';

import '../../../../auth/application/session_controller.dart';
import '../../../../driver/domain/driver_api_models.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/coming_soon.dart';

/// PAS-23 · Editar perfil
///
/// Shows the real data of `GET /users/me` read-only: Driver Management has
/// no endpoint to edit the profile yet.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  static const String routeName = '/passenger/profile/edit';

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final SessionController _session = SessionScope.read(context);
  late DriverAccountSnapshot? _account = _session.account;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final account = await _session.auth.loadAccount();
      if (mounted) setState(() => _account = account);
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo actualizar tu perfil.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = _account;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Editar perfil')),
      body: SafeArea(
        child: account == null
            ? Center(
                child: _loading
                    ? const CircularProgressIndicator()
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_error ?? 'No se pudo cargar tu perfil.'),
                          TextButton(
                            onPressed: _load,
                            child: const Text('Reintentar'),
                          ),
                        ],
                      ),
              )
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenMargin,
                    AppSpacing.lg,
                    AppSpacing.screenMargin,
                    AppSpacing.lg,
                  ),
                  children: [
                    _PhotoSection(initials: account.initials),
                    const SizedBox(height: AppSpacing.xl),
                    if (_error != null) ...[
                      Text(
                        _error!,
                        style: const TextStyle(color: AppColors.error),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    Text('Nombre completo', style: AppTypography.label),
                    const SizedBox(height: 6),
                    _InputField(
                      value: account.fullName,
                      icon: Icons.person_outline,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text('Correo', style: AppTypography.label),
                    const SizedBox(height: 6),
                    _InputField(value: account.email, icon: Icons.mail_outline),
                    const SizedBox(height: AppSpacing.md),
                    Text('Celular', style: AppTypography.label),
                    const SizedBox(height: 6),
                    _InputField(
                      value: account.phone,
                      icon: Icons.phone_outlined,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Por ahora no puedes editar estos datos desde la app.',
                      style: AppTypography.support.copyWith(
                        color: AppColors.ink3,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    const AppCard(
                      padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                      child: Column(
                        children: [
                          _ComingSoonRow(
                            icon: Icons.lock_outline,
                            label: 'Cambiar contraseña',
                          ),
                          Divider(),
                          _ComingSoonRow(
                            icon: Icons.cancel_outlined,
                            label: 'Eliminar mi cuenta',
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
}

class _PhotoSection extends StatelessWidget {
  const _PhotoSection({required this.initials});

  final String initials;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 104,
        height: 104,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: AppColors.accentSoft,
          shape: BoxShape.circle,
        ),
        child: Text(
          initials,
          style: const TextStyle(
            fontSize: 36,
            fontWeight: FontWeight.w700,
            color: AppColors.warning,
          ),
        ),
      ),
    );
  }
}

/// Read-only value.
class _InputField extends StatelessWidget {
  const _InputField({required this.value, required this.icon});

  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.ink2),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              value.isEmpty ? 'Sin registrar' : value,
              style: AppTypography.body.copyWith(
                color: value.isEmpty ? AppColors.ink3 : AppColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Disabled until Driver Management offers the endpoint.
class _ComingSoonRow extends StatelessWidget {
  const _ComingSoonRow({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Icon(icon, size: 21, color: AppColors.ink3),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              label,
              style: AppTypography.body.copyWith(
                fontWeight: FontWeight.w500,
                color: AppColors.ink3,
              ),
            ),
          ),
          const ComingSoonBadge(),
        ],
      ),
    );
  }
}
