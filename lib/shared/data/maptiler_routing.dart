import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../../driver/domain/driver_map_models.dart';

/// Returns road geometry for the points in their given order.
abstract final class MapTilerRouting {
  static final Map<String, Future<List<LatLng>?>> _routes = {};

  static Future<List<LatLng>?> route(
    List<DriverMapPoint> points,
    String apiKey,
  ) {
    if (apiKey.isEmpty || points.length < 2) return Future.value(null);

    final cacheKey = points
        .map((point) => '${point.latitude},${point.longitude}')
        .join('|');
    return _routes.putIfAbsent(cacheKey, () async {
      final result = await _requestRoute(points, apiKey);
      if (result == null) _routes.remove(cacheKey);
      return result;
    });
  }

  static Future<List<LatLng>?> _requestRoute(
    List<DriverMapPoint> points,
    String apiKey,
  ) async {
    try {
      final response = await http
          .post(
            Uri.https('api.maptiler.com', '/routing/v1/directions', {
              'key': apiKey,
            }),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'profile': 'car',
              'locations': [
                for (final point in points)
                  {'lon': point.longitude, 'lat': point.latitude},
              ],
              'response': {
                'additionalData': {'detailLevel': 'legs'},
              },
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) return null;
      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic>) return null;
      final route = data['route'];
      if (route is! Map<String, dynamic>) return null;
      final legs = route['legs'];
      if (legs is! List) return null;

      final coordinates = <LatLng>[];
      for (final leg in legs) {
        if (leg is! Map<String, dynamic>) return null;
        final geometry = leg['geometry'];
        if (geometry is String) {
          coordinates.addAll(decodePolyline6(geometry));
        } else if (geometry is List) {
          for (final position in geometry) {
            if (position is! List ||
                position.length < 2 ||
                position[0] is! num ||
                position[1] is! num) {
              return null;
            }
            coordinates.add(
              LatLng(
                (position[1] as num).toDouble(),
                (position[0] as num).toDouble(),
              ),
            );
          }
        } else {
          return null;
        }
      }
      return coordinates.length > 1 ? coordinates : null;
    } catch (_) {
      return null;
    }
  }

  /// MapTiler encodes route legs using Google polyline with precision 6.
  static List<LatLng> decodePolyline6(String encoded) {
    final result = <LatLng>[];
    var index = 0;
    var latitude = 0;
    var longitude = 0;

    int nextDelta() {
      var shift = 0;
      var value = 0;
      while (index < encoded.length) {
        final chunk = encoded.codeUnitAt(index++) - 63;
        if (chunk < 0 || chunk > 63 || shift > 30) {
          throw const FormatException('Invalid route geometry');
        }
        value |= (chunk & 0x1f) << shift;
        if (chunk < 0x20) {
          return value.isOdd ? ~(value >> 1) : value >> 1;
        }
        shift += 5;
      }
      throw const FormatException('Incomplete route geometry');
    }

    while (index < encoded.length) {
      latitude += nextDelta();
      longitude += nextDelta();
      final lat = latitude / 1000000;
      final lon = longitude / 1000000;
      if (lat.abs() > 90 || lon.abs() > 180) {
        throw const FormatException('Invalid route coordinate');
      }
      result.add(LatLng(lat, lon));
    }
    return result;
  }
}
