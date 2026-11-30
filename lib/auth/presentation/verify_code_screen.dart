import 'dart:async';

import 'package:flutter/material.dart';

import '../../shared/data/shareway_api_client.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/theme/app_spacing.dart';
import '../../shared/theme/app_typography.dart';
import '../../shared/widgets/app_bottom_bar.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_info_card.dart';
import '../../shared/widgets/app_otp_field.dart';
import '../domain/auth_models.dart';
import 'auth_feedback.dart';

/// Code sent by email: verifies the email after registering
/// (`EMAIL_VERIFICATION`) or completes the two-step login (`LOGIN_2FA`).
///
/// The challenge only lives in this screen's memory; going back discards it.
class VerifyCodeScreen extends StatefulWidget {
  const VerifyCodeScreen({
    super.key,
    required this.challenge,
    required this.onVerify,
    required this.onResend,
    required this.onRestartRequired,
  });

  final VerificationChallenge challenge;

  /// Verifies the code and opens the session. Throws on a wrong code.
  final Future<void> Function(VerificationChallenge challenge, String code)
  onVerify;

  /// Requests a new code and returns the challenge with fresh timers.
  final Future<VerificationChallenge> Function(VerificationChallenge challenge)
  onResend;

  /// The challenge can no longer be used (locked, unavailable, no more
  /// resends): the user must sign in again. Receives the message to show.
  final void Function(String message) onRestartRequired;

  @override
  State<VerifyCodeScreen> createState() => _VerifyCodeScreenState();
}

class _VerifyCodeScreenState extends State<VerifyCodeScreen> {
  static const _codeLength = 6;

  final _otpKey = GlobalKey<AppOtpFieldState>();
  late VerificationChallenge _challenge = widget.challenge;
  late int _expiresIn = _challenge.expiresIn;
  late int _resendIn = _challenge.resendAvailableIn;
  Timer? _ticker;
  String _code = '';
  bool _verifying = false;
  bool _resending = false;
  String? _error;
  String? _info;

  bool get _isEmailVerification =>
      _challenge.purpose == VerificationPurpose.emailVerification;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _tick() {
    if (_expiresIn <= 0 && _resendIn <= 0) return;
    setState(() {
      if (_expiresIn > 0) _expiresIn--;
      if (_resendIn > 0) _resendIn--;
    });
  }

  Future<void> _verify([String? completedCode]) async {
    final code = completedCode ?? _code;
    if (_verifying) return;
    if (code.length < _codeLength) {
      setState(() => _error = 'Ingresa los 6 dígitos del código.');
      return;
    }
    setState(() {
      _verifying = true;
      _error = null;
      _info = null;
    });
    try {
      await widget.onVerify(_challenge, code);
      if (!mounted) return;
      // The session is open: the session gate (root route) shows the app
      // that matches the role.
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (error) {
      if (!mounted) return;
      _handleError(error);
      _otpKey.currentState?.clear();
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _resend() async {
    if (_resending || _resendIn > 0) return;
    setState(() {
      _resending = true;
      _error = null;
      _info = null;
    });
    try {
      final challenge = await widget.onResend(_challenge);
      if (!mounted) return;
      setState(() {
        _challenge = challenge;
        _expiresIn = challenge.expiresIn;
        _resendIn = challenge.resendAvailableIn;
        _info = 'Te enviamos un código nuevo.';
      });
      _otpKey.currentState?.clear();
    } catch (error) {
      if (!mounted) return;
      _handleError(error);
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  void _handleError(Object error) {
    final message = friendlyAuthMessage(error);
    if (requiresNewSignIn(error)) {
      widget.onRestartRequired(message);
      return;
    }
    setState(() {
      _error = message;
      if (error is ShareWayApiException) {
        if (error.code == 'CODE_EXPIRED') _expiresIn = 0;
        if (error.code == 'RESEND_COOLDOWN') {
          _resendIn = error.resendAvailableIn ?? error.retryAfter ?? _resendIn;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final destination = _challenge.maskedEmail.isEmpty
        ? 'tu correo'
        : _challenge.maskedEmail;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        leading: BackButton(onPressed: () => Navigator.of(context).maybePop()),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenMargin,
                  AppSpacing.sm,
                  AppSpacing.screenMargin,
                  AppSpacing.lg,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isEmailVerification
                          ? 'Verifica tu correo'
                          : 'Verificación en dos pasos',
                      style: AppTypography.screenTitle,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Enviamos un código de 6 dígitos a $destination.',
                      style: AppTypography.body.copyWith(color: AppColors.ink2),
                    ),
                    const SizedBox(height: 28),
                    AppOtpField(
                      key: _otpKey,
                      length: _codeLength,
                      enabled: !_verifying,
                      onChanged: (value) => _code = value,
                      onCompleted: _verify,
                    ),
                    const SizedBox(height: 20),
                    if (_error != null) ...[
                      AuthMessageBanner(message: _error!),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    if (_info != null) ...[
                      AuthMessageBanner(message: _info!, isError: false),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    if (_challenge.expiresIn > 0)
                      _StatusRow(
                        icon: Icons.timer_outlined,
                        text: _expiresIn > 0
                            ? 'El código vence en ${_formatSeconds(_expiresIn)}'
                            : 'El código venció. Pide uno nuevo.',
                      ),
                    const SizedBox(height: AppSpacing.sm),
                    _StatusRow(
                      icon: Icons.schedule,
                      text: _resendIn > 0
                          ? 'Puedes pedir otro código en ${_formatSeconds(_resendIn)}'
                          : '¿No te llegó? Revisa tu bandeja de spam o pide otro.',
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    TextButton(
                      onPressed: _resendIn > 0 || _resending || _verifying
                          ? null
                          : _resend,
                      child: Text(_resending ? 'Enviando…' : 'Reenviar código'),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppInfoCard(
                      icon: Icons.shield_outlined,
                      title: '¿Por qué lo pedimos?',
                      message: _isEmailVerification
                          ? 'Confirmamos que el correo es tuyo para proteger '
                                'tu cuenta y avisarte de tus viajes.'
                          : 'Tu cuenta tiene activada la verificación en dos '
                                'pasos: nadie puede entrar solo con tu contraseña.',
                    ),
                  ],
                ),
              ),
            ),
            AppBottomBar(
              divider: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppButton(
                    label: _verifying ? 'Verificando…' : 'Verificar',
                    onPressed: _verifying ? null : _verify,
                  ),
                  TextButton(
                    onPressed: _verifying
                        ? null
                        : () => Navigator.of(context).maybePop(),
                    child: const Text('Volver'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 18, color: AppColors.ink2),
      const SizedBox(width: AppSpacing.sm),
      Expanded(child: Text(text, style: AppTypography.support)),
    ],
  );
}

String _formatSeconds(int seconds) {
  final minutes = seconds ~/ 60;
  final rest = (seconds % 60).toString().padLeft(2, '0');
  return '$minutes:$rest';
}
