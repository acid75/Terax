import 'package:flutter/services.dart';
import 'package:hand_detection/hand_detection_native.dart';

/// Load each model explicitly and validate its buffer before spawning inference.
/// This also avoids the package's batched asset loader on synchronous bundles.
Future<HandDetector> createAirDetector() async {
  Future<Uint8List> model(String name) async {
    final data = await rootBundle.load(
      'packages/hand_detection/assets/models/$name.tflite',
    );
    if (data.lengthInBytes < 1024) {
      throw StateError('Modelo de gestos incompleto: $name');
    }
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  final palm = await model('hand_detection');
  final landmarks = await model('hand_landmark_full');
  final embedder = await model('gesture_embedder');
  final classifier = await model('canned_gesture_classifier');
  final detector = HandDetector();
  await detector.initializeFromBuffers(
    palmDetectionBytes: palm,
    handLandmarkBytes: landmarks,
    gestureEmbedderBytes: embedder,
    gestureClassifierBytes: classifier,
    enableGestures: true,
    maxDetections: 2,
    gestureMinConfidence: .75,
    enableTracking: false,
  );
  return detector;
}
