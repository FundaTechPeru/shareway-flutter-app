import 'package:flutter/material.dart';

import '../../../../account/presentation/change_password_screen.dart';
import '../../../../account/presentation/delete_account_dialog.dart';
import '../../../../auth/application/session_controller.dart';
import '../../../../auth/presentation/auth_feedback.dart';
import '../../../../driver/domain/driver_api_models.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_text_field.dart';

String _digits(String phone) => phone.replaceAll(RegExp(r'[^+0-9]'), '');

/// PAS-23 · Editar perfil
///
/// Name and phone are saved with `PATCH /users/me`; the email is read-only
/// (changing it would need a new verification). Also opens "Cambiar
/// contraseña" and "Eliminar mi cuenta". Used by passengers and drivers.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  static const String routeName = '/passenger/profile/edit';

  static const savedMessage = 'Tus datos fueron actualizados.';

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final SessionController _session = SessionScope.read(context);
  final _formKey = GlobalKey<FormState>();
  final _fullName = TextEditingController();
  final _phone = TextEditingController();
  DriverAccountSnapshot? _account;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fill(_session.account);
    _fullName.addListener(_onChanged);
    _phone.addListener(_onChanged);
    _refresh();
  }

  @override
  void dispose() {
    _fullName.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _onChanged() => setState(() {});

  void _fill(DriverAccountSnapshot? account) {
    _account = account;
    if (account == null) return;
    _fullName.text = account.fullName;
    _phone.text = account.phone;
  }

  String? get _changedName {
    final name = _fullName.text.trim();
    return name == (_account?.fullName ?? '').trim() ? null : name;
  }

  String? get _changedPhone {
    final phone = _digits(_phone.text);
    return phone == _digits(_account?.phone ?? '') ? null : _phone.text;
  }

  bool get _dirty => _changedName != null || _changedPhone != null;

  /// Picks up data edited elsewhere (e.g. the web) without losing local edits.
  Future<void> _refresh() async {
    try {
      final account = await _session.refreshAccount();
      if (mounted && !_dirty) setState(() => _fill(account));
    } catch (_) {
      // The data of the session is still shown.
    }
  }

  Future<void> _save() async {
    if (_saving || !_dirty) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final account = await _session.updateProfile(
        fullName: _changedName,
        phone: _changedPhone,
      );
      if (!mounted) return;
      setState(() => _fill(account));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(EditProfileScreen.savedMessage)),
      );
    } catch (error) {
      if (mounted) setState(() => _error = friendlyAccountMessage(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _openChangePassword() => Navigator.of(
    context,
  ).push<void>(MaterialPageRoute(builder: (_) => const ChangePasswordScreen()));

  @override
  Widget build(BuildContext context) {
    final account = _account;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Editar perfil')),
      body: SafeArea(
        child: account == null
            ? const Center(child: Text('No se pudo cargar tu perfil.'))
            : Form(
                key: _formKey,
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
                      AuthMessageBanner(message: _error!),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    AppTextField(
                      key: const ValueKey('fullName'),
                      label: 'Nombre completo',
                      icon: Icons.person_outline,
                      controller: _fullName,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.name],
                      validator: (value) {
                        final name = value?.trim() ?? '';
                        if (name.isEmpty) return 'Ingresa tu nombre completo.';
                        if (name.length > 100) {
                          return 'Usa 100 caracteres como máximo.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text('Correo', style: AppTypography.label),
                    const SizedBox(height: 6),
                    _ReadOnlyField(
                      value: account.email,
                      icon: Icons.mail_outline,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'El correo no se puede cambiar.',
                      style: AppTypography.support.copyWith(
                        color: AppColors.ink3,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppTextField(
                      key: const ValueKey('phone'),
                      label: 'Celular',
                      icon: Icons.phone_outlined,
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.telephoneNumber],
                      onSubmitted: (_) => _save(),
                      validator: (value) =>
                          RegExp(r'^\+?\d{9,15}$')
                              .hasMatch(_digits(value ?? ''))
                          ? null
                          : 'Ingresa un número de 9 a 15 dígitos.',
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AppButton(
                      label: 'Guardar cambios',
                      isLoading: _saving,
                      onPressed: _dirty && !_saving ? _save : null,
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    AppCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                      ),
                      child: Column(
                        children: [
                          _ActionRow(
                            icon: Icons.lock_outline,
                            label: 'Cambiar contraseña',
                            onTap: _openChangePassword,
                          ),
                          const Divider(),
                          _ActionRow(
                            icon: Icons.cancel_outlined,
                            label: 'Eliminar mi cuenta',
                            color: AppColors.error,
                            onTap: () => showDeleteAccountDialog(context),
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

/// Read-only value (the email).
class _ReadOnlyField extends StatelessWidget {
  const _ReadOnlyField({required this.value, required this.icon});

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

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = AppColors.ink,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            Icon(
              icon,
              size: 21,
              color: color == AppColors.ink ? AppColors.ink2 : color,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                label,
                style: AppTypography.body.copyWith(
                  fontWeight: FontWeight.w500,
                  color: color,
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
