import 'package:flutter/material.dart';

import '../../../../shared/widgets/coming_soon.dart';

/// PAS-18 · Mis viajes recurrentes (pestaña "Recurrentes")
///
/// Trip Planning has no endpoint for recurring trips yet, so the tab only
/// shows its empty state.
class RecurringTripsTab extends StatelessWidget {
  const RecurringTripsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      children: const [
        EmptyState(
          icon: Icons.repeat,
          title: 'Aún no tienes viajes recurrentes',
          message:
              'Pronto podrás programar un viaje que se repite cada semana.',
          action: ComingSoonBadge(),
        ),
      ],
    );
  }
}
