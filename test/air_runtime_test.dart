import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:terax/air/air_detector.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'bundled models load and reject a wallpaper as a hand',
    () async {
      final detector = await createAirDetector();
      try {
        final bytes = await File(
          'test/fixtures/public_media/wallpaper-0.jpg',
        ).readAsBytes();
        expect(await detector.detect(bytes), isEmpty);
      } finally {
        await detector.dispose();
      }
    },
    skip: Platform.environment['TERAX_AIR_RUNTIME'] != '1',
  );
}
