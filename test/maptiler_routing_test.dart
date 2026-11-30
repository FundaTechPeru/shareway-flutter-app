import 'package:flutter_test/flutter_test.dart';
import 'package:shareway_flutter_app/shared/data/maptiler_routing.dart';

void main() {
  test('decodes MapTiler route geometry with six decimal places', () {
    final points = MapTilerRouting.decodePolyline6(r'ndp`Vfpl}qC~t\_sN');

    expect(points, hasLength(2));
    expect(points[0].latitude, closeTo(-12.0838, 0.000001));
    expect(points[0].longitude, closeTo(-77.0445, 0.000001));
    expect(points[1].latitude, closeTo(-12.099, 0.000001));
    expect(points[1].longitude, closeTo(-77.0365, 0.000001));
  });

  test('rejects truncated route geometry', () {
    expect(
      () => MapTilerRouting.decodePolyline6('ndp`V'),
      throwsFormatException,
    );
  });
}
