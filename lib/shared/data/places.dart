/// Predefined places in Lima for the origin/destination selector, until a
/// map/geocoder is available. Same catalog as the web app
/// (`src/app/trip-planning/model/places.ts`): keep both in sync.
library;

enum PlaceGroup {
  districts('Distritos'),
  universities('Universidades');

  const PlaceGroup(this.label);

  final String label;
}

/// A predefined place. [operationZone] is the district code of the place:
/// Trip Planning only matches a passenger with a driver of the same zone.
class Place {
  const Place({
    required this.id,
    required this.label,
    required this.group,
    required this.operationZone,
    required this.lat,
    required this.lng,
  });

  final String id;
  final String label;
  final PlaceGroup group;
  final String operationZone;
  final double lat;
  final double lng;
}

const List<Place> limaPlaces = [
  Place(
    id: 'pueblo-libre',
    label: 'Pueblo Libre (Plaza Bolívar)',
    group: PlaceGroup.districts,
    operationZone: 'PUEBLO_LIBRE',
    lat: -12.0757,
    lng: -77.0636,
  ),
  Place(
    id: 'jesus-maria',
    label: 'Jesús María (Campo de Marte)',
    group: PlaceGroup.districts,
    operationZone: 'JESUS_MARIA',
    lat: -12.07,
    lng: -77.0433,
  ),
  Place(
    id: 'magdalena',
    label: 'Magdalena del Mar (Plaza principal)',
    group: PlaceGroup.districts,
    operationZone: 'MAGDALENA_DEL_MAR',
    lat: -12.0907,
    lng: -77.0716,
  ),
  Place(
    id: 'san-isidro',
    label: 'San Isidro (Centro Financiero)',
    group: PlaceGroup.districts,
    operationZone: 'SAN_ISIDRO',
    lat: -12.097,
    lng: -77.0365,
  ),
  Place(
    id: 'miraflores',
    label: 'Miraflores (Parque Kennedy)',
    group: PlaceGroup.districts,
    operationZone: 'MIRAFLORES',
    lat: -12.1211,
    lng: -77.0297,
  ),
  Place(
    id: 'upc-monterrico',
    label: 'UPC Monterrico',
    group: PlaceGroup.universities,
    operationZone: 'SANTIAGO_DE_SURCO',
    lat: -12.104,
    lng: -76.9631,
  ),
  Place(
    id: 'upc-san-isidro',
    label: 'UPC San Isidro',
    group: PlaceGroup.universities,
    operationZone: 'SAN_ISIDRO',
    lat: -12.0883,
    lng: -77.0503,
  ),
  Place(
    id: 'pucp',
    label: 'PUCP',
    group: PlaceGroup.universities,
    operationZone: 'SAN_MIGUEL',
    lat: -12.0691,
    lng: -77.0796,
  ),
  Place(
    id: 'ulima',
    label: 'Universidad de Lima',
    group: PlaceGroup.universities,
    operationZone: 'SANTIAGO_DE_SURCO',
    lat: -12.0846,
    lng: -76.9711,
  ),
  Place(
    id: 'unmsm',
    label: 'UNMSM (Ciudad Universitaria)',
    group: PlaceGroup.universities,
    operationZone: 'LIMA_CERCADO',
    lat: -12.056,
    lng: -77.0844,
  ),
];

Place? findPlace(String id) {
  for (final place in limaPlaces) {
    if (place.id == id) return place;
  }
  return null;
}

/// Place whose label matches [label] (e.g. to reuse a past request).
Place? findPlaceByLabel(String label) {
  for (final place in limaPlaces) {
    if (place.label == label) return place;
  }
  return null;
}

/// An operation zone: the district code used by trip requests and departures.
class OperationZone {
  const OperationZone({required this.code, required this.label});

  final String code;
  final String label;
}

/// Zones a driver can publish a departure for. They are the districts of
/// [limaPlaces], so passenger requests and driver departures share the codes.
const List<OperationZone> operationZones = [
  OperationZone(code: 'JESUS_MARIA', label: 'Jesús María'),
  OperationZone(code: 'LIMA_CERCADO', label: 'Cercado de Lima'),
  OperationZone(code: 'MAGDALENA_DEL_MAR', label: 'Magdalena del Mar'),
  OperationZone(code: 'MIRAFLORES', label: 'Miraflores'),
  OperationZone(code: 'PUEBLO_LIBRE', label: 'Pueblo Libre'),
  OperationZone(code: 'SAN_ISIDRO', label: 'San Isidro'),
  OperationZone(code: 'SAN_MIGUEL', label: 'San Miguel'),
  OperationZone(code: 'SANTIAGO_DE_SURCO', label: 'Santiago de Surco'),
];

/// Spanish name of a zone code; unknown codes are shown as they come.
String zoneLabel(String code) {
  for (final zone in operationZones) {
    if (zone.code == code) return zone.label;
  }
  return code;
}
