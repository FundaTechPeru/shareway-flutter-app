import 'package:flutter/material.dart';

import '../../auth/application/session_controller.dart';
import '../../auth/presentation/auth_feedback.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/theme/app_spacing.dart';
import '../../shared/theme/app_typography.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_text_field.dart';

/// Same rules as the registration: 8–72 characters, a letter and a number.
String? validateNewPassword(String? value) {
  final password = value ?? '';
  if (password.length < 8 ||
      password.length > 72 ||
      !RegExp(r'[A-Za-z]').hasMatch(password) ||
      !RegExp(r'\d').hasMatch(password)) {
    return 'Usa de 8 a 72 caracteres, con al menos una letra y un número.';
  }
  return null;
}

/// "Cambiar contraseña": `PUT /users/me/password`.
///
/// A wrong current password (`422`) is shown on the form and the session
/// stays open.
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  static const String routeName = '/account/password';

  static const successMessage = 'Tu contraseña fue actualizada.';

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await SessionScope.read(
        context,
      ).changePassword(currentPassword: _current.text, newPassword: _new.text);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        const SnackBar(content: Text(ChangePasswordScreen.successMessage)),
      );
    } catch (error) {
      if (mounted) setState(() => _error = friendlyAccountMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Cambiar contraseña')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenMargin,
              AppSpacing.lg,
              AppSpacing.screenMargin,
              AppSpacing.lg,
            ),
            children: [
              Text(
                'Te enviaremos un correo para avisarte del cambio.',
                style: AppTypography.support.copyWith(color: AppColors.ink2),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (_error != null) ...[
                AuthMessageBanner(message: _error!),
                const SizedBox(height: AppSpacing.md),
              ],
              AppTextField(
                key: const ValueKey('currentPassword'),
                label: 'Contraseña actual',
                icon: Icons.lock_outline,
                controller: _current,
                obscureText: true,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.password],
                validator: (value) => value == null || value.isEmpty
                    ? 'Ingresa tu contraseña actual.'
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                key: const ValueKey('newPassword'),
                label: 'Nueva contraseña',
                icon: Icons.lock_reset,
                controller: _new,
                obscureText: true,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
                validator: validateNewPassword,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                key: const ValueKey('confirmPassword'),
                label: 'Confirmar nueva contraseña',
                icon: Icons.lock_reset,
                controller: _confirm,
                obscureText: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                validator: (value) =>
                    value != _new.text ? 'Las contraseñas no coinciden.' : null,
              ),
              const SizedBox(height: AppSpacing.xl),
              AppButton(
                label: 'Cambiar contraseña',
                isLoading: _busy,
                onPressed: _busy ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
