import 'dart:io';
import 'package:camera/camera.dart';

typedef AirCameraFactory =
    CameraController Function(CameraDescription, ResolutionPreset);

/// Windows' Media Foundation backend rejects presets smaller than every native
/// camera mode. Try VGA/HD before asking for the device's maximum native mode.
Future<CameraController> openAirCamera(
  CameraDescription description, {
  bool? windows,
  AirCameraFactory? factory,
}) async {
  final presets = (windows ?? Platform.isWindows)
      ? [ResolutionPreset.medium, ResolutionPreset.high, ResolutionPreset.max]
      : [ResolutionPreset.low];
  final create =
      factory ??
      (CameraDescription d, ResolutionPreset p) =>
          CameraController(d, p, enableAudio: false);
  Object? lastError;
  for (final preset in presets) {
    final controller = create(description, preset);
    try {
      await controller.initialize();
      return controller;
    } catch (e) {
      lastError = e;
      try {
        await controller.dispose();
      } catch (_) {
        // A failed native create can leave no camera ID to dispose.
        // Preserve the opening error and continue to the next preset.
      }
      if (e is CameraException &&
          e.code.toLowerCase().contains('accessdenied')) {
        rethrow;
      }
    }
  }
  throw lastError ??
      CameraException(
        'CameraUnavailable',
        'No hay un formato de cámara compatible.',
      );
}
