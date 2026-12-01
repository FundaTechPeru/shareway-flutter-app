import 'package:flutter/material.dart';

import '../../shared/theme/app_colors.dart';
import 'passenger_data.dart';

/// Datos de ejemplo del detalle de viaje pasado (PAS-19) y del viaje en
/// curso (PAS-12). Esas pantallas no se abren desde ningún flujo de una
/// cuenta real.
///
/// TODO(gateway): cuando el API esté disponible, sustituir estos valores
/// por las llamadas al backend (los getters pasarán a ser `async`) sin
/// tocar las vistas más allá de manejar el estado de carga.
abstract class TripsExtraData {
  TripsExtraData._();

  // ── Detalle de viaje pasado (PAS-19) ──────────────────────────
  static const PastTripDetail pastTrip = PastTripDetail(
    title: 'Viaje del vie 2 oct',
    statusLabel: 'Finalizado',
    price: 'S/ 7.50',
    route: 'Lince → San Isidro',
    details: '7:10 a 7:36 a. m. · calificaste con 5 estrellas',
    people: [
      PastTripPerson(
        initials: 'CH',
        name: 'Carlos Huamán',
        role: 'Conductor · 4.8',
        background: AppColors.primarySoft,
        foreground: AppColors.primaryDark,
      ),
      PastTripPerson(
        initials: 'AM',
        name: 'Andrea M.',
        role: 'Pasajera',
        background: AppColors.accentSoft,
        foreground: AppColors.warning,
      ),
      PastTripPerson(
        initials: 'LT',
        name: 'Luis T.',
        role: 'Pasajero',
        background: AppColors.primarySoft,
        foreground: AppColors.primaryDark,
      ),
      PastTripPerson(
        initials: 'RC',
        name: 'Rosa C.',
        role: 'Pasajera',
        background: AppColors.accentSoft,
        foreground: AppColors.warning,
      ),
    ],
  );

  // ── Viaje en curso (PAS-12) ───────────────────────────────────
  static const LiveTripUpdate liveTrip = LiveTripUpdate(
    statusLabel: 'Viaje en curso',
    eta: 'Llegas a las 7:38 a. m.',
    etaDetail: 'San Isidro · faltan 14 minutos',
    nextStopTitle: 'Próxima: Av. Arenales con Canevaro',
    nextStopSubtitle: 'En 3 min · sube 1 pasajero',
    driver: PassengerData.driver,
    vehicleLine: 'Toyota Yaris gris plata',
    shareStatus: 'Compartes tu ubicación con Rosa (mamá)',
  );

}

// ── Modelos ───────────────────────────────────────────────────────

/// Viaje terminado con su resumen y las personas que viajaron (PAS-19).
class PastTripDetail {
  const PastTripDetail({
    required this.title,
    required this.statusLabel,
    required this.price,
    required this.route,
    required this.details,
    required this.people,
  });

  /// Título del viaje, por ejemplo `'Viaje del vie 2 oct'`.
  final String title;

  /// Estado del viaje, por ejemplo `'Finalizado'`.
  final String statusLabel;

  /// Monto cobrado, por ejemplo `'S/ 7.50'`.
  final String price;

  /// Ruta, por ejemplo `'Lince → San Isidro'`.
  final String route;

  /// Horario y calificación, por ejemplo `'7:10 a 7:36 a. m. · calificaste con 5 estrellas'`.
  final String details;

  final List<PastTripPerson> people;
}

/// Persona que viajó en un viaje pasado (conductor o pasajero).
class PastTripPerson {
  const PastTripPerson({
    required this.initials,
    required this.name,
    required this.role,
    required this.background,
    required this.foreground,
  });

  final String initials;
  final String name;

  /// Rol y calificación, por ejemplo `'Conductor · 4.8'` o `'Pasajera'`.
  final String role;

  /// Color de fondo del avatar.
  final Color background;

  /// Color de texto del avatar.
  final Color foreground;
}

/// Datos del viaje en curso que se muestran en el panel (PAS-12).
class LiveTripUpdate {
  const LiveTripUpdate({
    required this.statusLabel,
    required this.eta,
    required this.etaDetail,
    required this.nextStopTitle,
    required this.nextStopSubtitle,
    required this.driver,
    required this.vehicleLine,
    required this.shareStatus,
  });

  /// Estado del viaje, por ejemplo `'Viaje en curso'`.
  final String statusLabel;

  /// Hora estimada de llegada, por ejemplo `'Llegas a las 7:38 a. m.'`.
  final String eta;

  /// Destino y minutos restantes, por ejemplo `'San Isidro · faltan 14 minutos'`.
  final String etaDetail;

  /// Próxima parada, por ejemplo `'Próxima: Av. Arenales con Canevaro'`.
  final String nextStopTitle;

  /// Detalle de la próxima parada, por ejemplo `'En 3 min · sube 1 pasajero'`.
  final String nextStopSubtitle;

  /// Conductor al mando del viaje.
  final DriverProfile driver;

  /// Línea del vehículo mostrada en la tarjeta del conductor.
  final String vehicleLine;

  /// Aviso de ubicación compartida, por ejemplo `'Compartes tu ubicación con Rosa (mamá)'`.
  final String shareStatus;
}

