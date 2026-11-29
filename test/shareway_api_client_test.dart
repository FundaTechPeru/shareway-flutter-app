import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shareway_flutter_app/shared/data/shareway_api_client.dart';

void main() {
  test('does not display an upstream HTML error page to the user', () async {
    final client = ShareWayApiClient(
      baseUrl: 'https://gateway.example',
      client: MockClient(
        (_) async => http.Response(
          '<!DOCTYPE html><html><title>502</title><body>internal details</body></html>',
          502,
          headers: {'content-type': 'text/html'},
        ),
      ),
    );

    await expectLater(
      client.getList('/api/v1/trips/mine'),
      throwsA(
        isA<ShareWayApiException>().having(
          (error) => error.message,
          'message',
          'El servicio no está disponible temporalmente. Inténtalo nuevamente.',
        ),
      ),
    );
    client.close();
  });
}
