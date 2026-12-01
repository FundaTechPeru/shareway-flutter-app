import 'package:flutter/material.dart';

import '../../auth/application/session_controller.dart';
import '../../auth/presentation/auth_feedback.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/theme/app_spacing.dart';
import '../../shared/theme/app_typography.dart';
import '../../shared/widgets/app_text_field.dart';

/// Asks for the password and calls `POST /users/me/deletion`.
///
/// On success the session is closed and the app goes back to the welcome
/// screen with "Tu cuenta fue eliminada."; errors (`422`, `403`) stay in the
/// dialog and keep the session open.
Future<void> showDeleteAccountDialog(BuildContext context) => showDialog<void>(
  context: context,
  builder: (_) => const DeleteAccountDialog(),
);

class DeleteAccountDialog extends StatefulWidget {
  const DeleteAccountDialog({super.key});

  @override
  State<DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<DeleteAccountDialog> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_busy || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // Closing the session drops every pushed route, this dialog included.
      await SessionScope.read(context).deleteAccount(password: _password.text);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = friendlyAccountMessage(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Eliminar mi cuenta'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Se borrarán tus datos personales y se cerrará tu sesión. '
                'Esta acción no se puede deshacer.',
                style: AppTypography.support.copyWith(color: AppColors.ink2),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (_error != null) ...[
                AuthMessageBanner(message: _error!),
                const SizedBox(height: AppSpacing.md),
              ],
              AppTextField(
                key: const ValueKey('deletePassword'),
                label: 'Contraseña',
                icon: Icons.lock_outline,
                controller: _password,
                obscureText: true,
                enabled: !_busy,
                autofillHints: const [AutofillHints.password],
                onSubmitted: (_) => _confirm(),
                validator: (value) => value == null || value.isEmpty
                    ? 'Ingresa tu contraseña para confirmar.'
                    : null,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        TextButton(
          onPressed: _busy ? null : _confirm,
          style: TextButton.styleFrom(foregroundColor: AppColors.error),
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Eliminar cuenta'),
        ),
      ],
    );
  }
}
