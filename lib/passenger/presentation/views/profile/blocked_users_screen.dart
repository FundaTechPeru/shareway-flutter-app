import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/coming_soon.dart';

/// PAS-20 · Usuarios bloqueados
///
/// There is no endpoint to block users yet, so the list is always empty.
class BlockedUsersScreen extends StatelessWidget {
  const BlockedUsersScreen({super.key});

  static const String routeName = '/passenger/blocked-users';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Usuarios bloqueados')),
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
              icon: Icons.block,
              title: 'Aún no tienes usuarios bloqueados',
              message:
                  'Las personas que bloquees no compartirán viaje contigo. '
                  'Bloquear es privado: la otra persona no se entera.',
              action: ComingSoonBadge(),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Pronto podrás bloquear a alguien desde un viaje pasado.',
              style: AppTypography.support.copyWith(color: AppColors.ink3),
            ),
          ],
        ),
      ),
    );
  }
}
