import 'package:geolocator/geolocator.dart';

/// State of the location permission as the app shows it.
enum LocationAccess {
  granted('Permitido', 'ShareWay puede usar tu ubicación mientras la usas.'),
  denied('Sin permiso', 'Permite el acceso para ver viajes cerca de ti.'),
  deniedForever(
    'Denegado',
    'Lo denegaste antes. Actívalo desde los ajustes del teléfono.',
  ),
  serviceDisabled(
    'Ubicación apagada',
    'Enciende la ubicación del teléfono para usarla en ShareWay.',
  );

  const LocationAccess(this.label, this.description);

  final String label;
  final String description;

  /// The app cannot ask again: only the phone settings can change it.
  bool get needsSettings => this == deniedForever || this == serviceDisabled;
}

/// Reads and requests the location permission through `geolocator`.
class LocationPermissionService {
  const LocationPermissionService();

  Future<LocationAccess> check() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationAccess.serviceDisabled;
    }
    return _map(await Geolocator.checkPermission());
  }

  /// Shows the system dialog (when the OS still allows it).
  Future<LocationAccess> request() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationAccess.serviceDisabled;
    }
    return _map(await Geolocator.requestPermission());
  }

  /// Opens the app settings, or the location settings when the location
  /// service of the phone is off.
  Future<bool> openSettings(LocationAccess access) =>
      access == LocationAccess.serviceDisabled
      ? Geolocator.openLocationSettings()
      : Geolocator.openAppSettings();

  static LocationAccess _map(LocationPermission permission) =>
      switch (permission) {
        LocationPermission.always ||
        LocationPermission.whileInUse => LocationAccess.granted,
        LocationPermission.deniedForever => LocationAccess.deniedForever,
        LocationPermission.denied ||
        LocationPermission.unableToDetermine => LocationAccess.denied,
      };
}
