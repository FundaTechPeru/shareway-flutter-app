import 'package:flutter/material.dart';

import '../../shared/theme/app_colors.dart';

/// Datos de ejemplo de las pantallas del pasajero que todavía no tienen
/// endpoint (detalle de viaje, perfil del conductor, compartir ubicación).
/// Esas pantallas no se abren desde ningún flujo de una cuenta real.
///
/// TODO(gateway): cuando el API esté disponible, sustituir los getters de
/// [PassengerData] por las llamadas al backend (los métodos pasarán a ser
/// `async`) sin tocar las vistas más allá de manejar el estado de carga.

// ── Conductor ────────────────────────────────────────────────────

/// Conductor verificado asociado a un viaje.
class DriverProfile {
  const DriverProfile({
    required this.initials,
    required this.name,
    required this.rating,
    required this.tripsCount,
    required this.memberSince,
    required this.vehicle,
    required this.vehicleShort,
    required this.vehicleDetail,
    required this.vehicleSeats,
    required this.plate,
    this.documents = const [],
    this.reviews = const [],
  });

  final String initials;
  final String name;

  /// Calificación promedio, por ejemplo `'4.8'`.
  final String rating;

  /// Total de viajes realizados, por ejemplo `'312'`.
  final String tripsCount;

  final String memberSince;

  /// Modelo completo, por ejemplo `'Toyota Yaris 2019'`.
  final String vehicle;

  /// Versión corta para tarjetas, por ejemplo `'Toyota Yaris gris'`.
  final String vehicleShort;

  /// Subtítulo del vehículo, por ejemplo `'Gris plata · sedán'`.
  final String vehicleDetail;

  /// Capacidad, por ejemplo `'4 asientos para pasajeros'`.
  final String vehicleSeats;

  final String plate;
  final List<String> documents;
  final List<DriverReview> reviews;
}

/// Opinión de un pasajero sobre el conductor.
class DriverReview {
  const DriverReview({
    required this.author,
    required this.date,
    required this.stars,
    required this.text,
  });

  final String author;
  final String date;
  final int stars;
  final String text;
}

// ── Viajes ───────────────────────────────────────────────────────

/// Qué hace al tocar un viaje pasado.
enum PastTripAction { none, openDetail, rate }

/// Parada de recojo o llegada de un viaje.
class TripStop {
  const TripStop({
    required this.title,
    required this.subtitle,
    required this.time,
  });

  final String title;
  final String subtitle;
  final String time;
}

/// Detalle completo del viaje seleccionado (PAS-04).
class TripDetail {
  const TripDetail({
    required this.summary,
    required this.route,
    required this.meta,
    required this.price,
    required this.stops,
  });

  final String summary;
  final String route;
  final String meta;
  final String price;
  final List<TripStop> stops;
}

/// Pasajeros confirmados de un viaje (PAS-04).
class PassengerGroup {
  const PassengerGroup({
    required this.confirmed,
    required this.total,
    required this.progress,
    required this.initials,
    required this.minimumLabel,
  });

  final int confirmed;
  final int total;
  final double progress;
  final List<String> initials;
  final String minimumLabel;
}

// ── Contactos ────────────────────────────────────────────────────

/// Contacto con el que se comparte un viaje (PAS-13).
class ShareContact {
  const ShareContact({
    required this.initials,
    required this.name,
    required this.meta,
    required this.background,
    required this.foreground,
  });

  final String initials;
  final String name;
  final String meta;
  final Color background;
  final Color foreground;
}

// ── Fuente de datos demo ─────────────────────────────────────────

/// Datos demo del módulo passenger.
///
/// Punto único al que consultan todas las vistas. Sustituir por el API
/// gateway reescribiendo estos getters.
abstract class PassengerData {
  PassengerData._();

  // ── Detalle del viaje (PAS-04) ───────────────────────────────
  static const TripDetail tripDetail = TripDetail(
    summary: 'Jue 8 oct · sale 7:10 a. m.',
    route: 'Lince → San Isidro',
    meta: '28 min · 6.4 km · 2 paradas de recojo',
    price: 'S/ 7.50',
    stops: [
      TripStop(
        title: 'Av. Arequipa con Risso',
        subtitle: 'Tu punto de recojo',
        time: '7:10 a. m.',
      ),
      TripStop(
        title: 'Av. Arenales con Canevaro',
        subtitle: 'Recojo de 1 pasajero',
        time: '7:17 a. m.',
      ),
      TripStop(
        title: 'Av. Rivera Navarrete 501',
        subtitle: 'Llegada a San Isidro',
        time: '7:38 a. m.',
      ),
    ],
  );

  static const PassengerGroup tripPassengers = PassengerGroup(
    confirmed: 3,
    total: 4,
    progress: 0.75,
    initials: ['AM', 'LT', 'RC'],
    minimumLabel: 'Mínimo de 3 cumplido',
  );

  // ── Conductor (PAS-10) ───────────────────────────────────────
  static const DriverProfile driver = DriverProfile(
    initials: 'CH',
    name: 'Carlos Huamán',
    rating: '4.8',
    tripsCount: '312',
    memberSince: 'En ShareWay desde agosto de 2025',
    vehicle: 'Toyota Yaris 2019',
    vehicleShort: 'Toyota Yaris gris',
    vehicleDetail: 'Gris plata · sedán',
    vehicleSeats: '4 asientos para pasajeros',
    plate: 'BKL-482',
    documents: ['Brevete', 'SOAT', 'Tarjeta de propiedad'],
    reviews: [
      DriverReview(
        author: 'Andrea M.',
        date: '2 oct',
        stars: 5,
        text: 'Puntual y muy amable. El auto estaba limpio.',
      ),
    ],
  );

  // ── Compartir ubicación (PAS-13) ─────────────────────────────
  static const List<ShareContact> shareContacts = [
    ShareContact(
      initials: 'RP',
      name: 'Rosa Paredes',
      meta: 'Mamá · +51 9•• ••204',
      background: AppColors.accentSoft,
      foreground: AppColors.warning,
    ),
    ShareContact(
      initials: 'DP',
      name: 'Diego Paredes',
      meta: 'Hermano · +51 9•• •• 871',
      background: AppColors.primarySoft,
      foreground: AppColors.primaryDark,
    ),
  ];
}
