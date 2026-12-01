import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/coming_soon.dart';

/// Pestaña "Avisos" del pasajero.
///
/// The backend has no notifications endpoint yet, so the tab only shows its
/// empty state.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenMargin,
            AppSpacing.lg,
            AppSpacing.screenMargin,
            AppSpacing.xl,
          ),
          children: const [
            Text('Avisos', style: AppTypography.screenTitle),
            SizedBox(height: AppSpacing.lg),
            EmptyState(
              icon: Icons.notifications_none,
              title: 'Aún no tienes avisos',
              message:
                  'Aquí verás los cambios de tus reservas y viajes cuando '
                  'los avisos estén disponibles.',
              action: ComingSoonBadge(),
            ),
          ],
        ),
      ),
    );
  }
}
