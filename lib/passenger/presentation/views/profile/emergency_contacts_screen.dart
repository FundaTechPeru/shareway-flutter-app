import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/coming_soon.dart';

/// PAS-21 · Contactos de emergencia
///
/// Driver Management only stores the emergency contact of drivers; there is
/// no passenger endpoint yet, so the list is always empty.
class EmergencyContactsScreen extends StatelessWidget {
  const EmergencyContactsScreen({super.key});

  static const String routeName = '/passenger/emergency-contacts';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Contactos de emergencia')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenMargin,
            AppSpacing.sm,
            AppSpacing.screenMargin,
            AppSpacing.xl,
          ),
          children: [
            const EmptyState(
              icon: Icons.shield_outlined,
              title: 'Aún no tienes contactos de emergencia',
              message:
                  'Les avisaremos cuando compartas un viaje o se active una '
                  'alerta de emergencia.',
              action: ComingSoonBadge(),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Pronto podrás agregar hasta 3 contactos desde aquí.',
              style: AppTypography.support.copyWith(color: AppColors.ink3),
            ),
          ],
        ),
      ),
    );
  }
}
