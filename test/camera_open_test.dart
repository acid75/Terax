import 'package:camera/camera.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:terax/air/camera_open.dart';

const device = CameraDescription(
  name: 'USB Camera',
  lensDirection: CameraLensDirection.external,
  sensorOrientation: 0,
);

class FakeCamera extends CameraController {
  FakeCamera(super.description, super.resolutionPreset, this.failure)
    : super(enableAudio: false);
  final CameraException? failure;
  bool closed = false;
  @override
  Future<void> initialize() async {
    if (failure != null) throw failure!;
  }

  @override
  // ignore: must_call_super
  Future<void> dispose() async {
    closed = true;
  }
}

void main() {
  test('Windows never requests unsupported 240p and accepts VGA', () async {
    final attempts = <ResolutionPreset>[];
    final camera = await openAirCamera(
      device,
      windows: true,
      factory: (d, p) {
        attempts.add(p);
        return FakeCamera(d, p, null);
      },
    );
    expect(attempts, [ResolutionPreset.medium]);
    expect(camera.enableAudio, false);
  });
  test(
    'Windows retries HD then native maximum and disposes failed devices',
    () async {
      final attempts = <FakeCamera>[];
      final camera = await openAirCamera(
        device,
        windows: true,
        factory: (d, p) {
          final c = FakeCamera(
            d,
            p,
            p == ResolutionPreset.max
                ? null
                : CameraException('CameraError', 'Unsupported size'),
          );
          attempts.add(c);
          return c;
        },
      );
      expect(attempts.map((c) => c.resolutionPreset), [
        ResolutionPreset.medium,
        ResolutionPreset.high,
        ResolutionPreset.max,
      ]);
      expect(attempts.take(2).every((c) => c.closed), true);
      expect((camera as FakeCamera).closed, false);
    },
  );
  test(
    'permission denial is reported without repeatedly reopening camera',
    () async {
      var count = 0;
      await expectLater(
        openAirCamera(
          device,
          windows: true,
          factory: (d, p) {
            count++;
            return FakeCamera(
              d,
              p,
              CameraException('CameraAccessDenied', 'Privacy settings'),
            );
          },
        ),
        throwsA(isA<CameraException>()),
      );
      expect(count, 1);
    },
  );
  test('Android keeps its existing low resolution path', () async {
    final camera = await openAirCamera(
      device,
      windows: false,
      factory: (d, p) => FakeCamera(d, p, null),
    );
    expect(camera.resolutionPreset, ResolutionPreset.low);
  });
  test(
    'last device error is preserved after all supported presets fail',
    () async {
      await expectLater(
        openAirCamera(
          device,
          windows: true,
          factory: (d, p) => FakeCamera(
            d,
            p,
            CameraException('NativeFailure', 'HRESULT test'),
          ),
        ),
        throwsA(
          isA<CameraException>().having(
            (e) => e.description,
            'native detail',
            'HRESULT test',
          ),
        ),
      );
    },
  );
}
