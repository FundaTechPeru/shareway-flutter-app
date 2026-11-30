import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_bar.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../widgets/fake_qr_code.dart';

/// PAS-11 · Mi código de abordaje (PIN y QR)
/// Arguments of [BoardingCodeScreen]: the codes of a confirmed booking.
class BoardingCodeArgs {
  const BoardingCodeArgs({
    required this.boardingPin,
    this.qrToken,
    this.tripLabel,
  });

  /// 6-digit PIN the driver types to validate the boarding.
  final String boardingPin;
  final String? qrToken;

  /// e.g. "Hoy · 07:00 – 09:00".
  final String? tripLabel;
}

class BoardingCodeScreen extends StatelessWidget {
  const BoardingCodeScreen({super.key, this.args});

  static const String routeName = '/passenger/boarding-code';

  /// Overrides the route arguments (tests).
  final BoardingCodeArgs? args;

  @override
  Widget build(BuildContext context) {
    final code =
        args ?? ModalRoute.of(context)?.settings.arguments as BoardingCodeArgs?;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Código de abordaje')),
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
                  children: [
                    if (code == null)
                      const Padding(
                        padding: EdgeInsets.all(AppSpacing.xl),
                        child: Text(
                          'Tu código aparece cuando la reserva esté confirmada.',
                          textAlign: TextAlign.center,
                        ),
                      )
                    else
                      _CodeCard(code: code),
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      decoration: BoxDecoration(
                        color: AppColors.surface2,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusMd,
                        ),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.lock_outline,
                            size: 19,
                            color: AppColors.ink2,
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Es solo para este viaje',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.ink,
                                  ),
                                ),
                                SizedBox(height: 3),
                                Text(
                                  'No lo envíes por mensaje ni lo publiques.',
                                  style: AppTypography.support,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            AppBottomBar(
              child: AppButton(
                label: 'Listo',
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CodeCard extends StatelessWidget {
  const _CodeCard({required this.code});

  final BoardingCodeArgs code;

  @override
  Widget build(BuildContext context) {
    final digits = code.boardingPin.split('');
    return AppCard(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 22, AppSpacing.lg, 20),
      child: Column(
        children: [
          Text(
            'Muéstralo al conductor al subir',
            textAlign: TextAlign.center,
            style: AppTypography.body.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
          if (code.tripLabel != null) ...[
            const SizedBox(height: 6),
            Text(
              code.tripLabel!,
              textAlign: TextAlign.center,
              style: AppTypography.support,
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          FakeQrCode(
            size: 214,
            seed: (code.qrToken ?? code.boardingPin).hashCode,
          ),
          const SizedBox(height: AppSpacing.lg),
          const _LabeledDivider(label: 'o dicta tu PIN'),
          const SizedBox(height: AppSpacing.lg),
          Row(
            key: const ValueKey('boarding-pin'),
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < digits.length; i++) ...[
                if (i > 0) const SizedBox(width: AppSpacing.sm),
                _PinBox(digits[i]),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.schedule, size: 16, color: AppColors.ink2),
              SizedBox(width: 6),
              Text(
                'Vence cuando el viaje inicia',
                style: AppTypography.support,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LabeledDivider extends StatelessWidget {
  const _LabeledDivider({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            label,
            style: AppTypography.support.copyWith(color: AppColors.ink3),
          ),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}

class _PinBox extends StatelessWidget {
  const _PinBox(this.value);

  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 56,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        value,
        style: AppTypography.highlightedData.copyWith(fontSize: 26),
      ),
    );
  }
}
