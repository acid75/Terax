import 'dart:async';
import 'dart:io';
import 'dart:ui';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:hand_detection/hand_detection_native.dart';
import 'air_gesture.dart';
import 'air_detector.dart';
import 'camera_open.dart';
import 'hand_shape.dart';

/// Serial, bounded camera processing. Windows camera has no frame stream API,
/// so low-resolution temporary captures are used and deleted after inference.
class AirCamera extends ChangeNotifier {
  CameraController? camera;
  List<CameraDescription> cameras = [];
  HandDetector? _detector;
  bool _running = false, loading = false;
  Future<void>? _starting, _loop;
  String? error;
  String observation = 'Cámara apagada';
  void Function(AirPose)? onPose;
  bool get ready => _running && camera != null && _detector != null;
  bool get cameraOpen => camera?.value.isInitialized == true;
  int index = 0;
  Uint8List? analyzedFrame;
  List<Offset> handPoints = [];
  int frames = 0, frameMs = 0;
  double frameAspect = 4 / 3;
  String diagnostics = 'Sin imágenes analizadas';

  Future<void> start({int? cameraIndex}) {
    if (_running || loading) return _starting ?? Future<void>.value();
    _running = true;
    loading = true;
    error = null;
    observation = 'Buscando cámaras';
    analyzedFrame = null;
    handPoints = [];
    frames = 0;
    notifyListeners();
    return _starting = _start(cameraIndex);
  }

  Future<void> _start(int? cameraIndex) async {
    CameraController? opening;
    HandDetector? detector;
    try {
      cameras = await availableCameras();
      if (cameras.isEmpty) throw StateError('No se encontró una cámara.');
      index =
          cameraIndex ??
          cameras.indexWhere(
            (c) => c.lensDirection == CameraLensDirection.front,
          );
      if (index < 0 || index >= cameras.length) index = 0;
      if (!_running) return;
      observation = 'Abriendo ${cameras[index].name}';
      notifyListeners();
      opening = await openAirCamera(cameras[index]);
      if (!_running) return;
      camera = opening;
      opening = null;
      observation = 'Cámara abierta · cargando reconocimiento';
      notifyListeners();
      detector = await createAirDetector();
      if (!_running) return;
      _detector = detector;
      detector = null;
      observation = 'Muestra una sola mano';
      _loop = _process();
    } catch (e) {
      _running = false;
      error = e is CameraException
          ? 'No se pudo abrir la cámara (${e.code}): ${e.description ?? 'sin detalle'}. Revisa el acceso de aplicaciones de escritorio a la cámara y cierra otras apps que la usen.'
          : '${cameraOpen ? 'No se pudo iniciar el reconocimiento local' : 'No se pudo abrir la cámara'}. ${e.toString().replaceFirst('Bad state: ', '')}';
      observation = cameraOpen
          ? 'Cámara abierta · reconocimiento detenido'
          : 'No se pudo abrir la cámara';
    } finally {
      await opening?.dispose();
      await detector?.dispose();
      loading = false;
      notifyListeners();
    }
  }

  Future<void> _process() async {
    var failures = 0;
    while (_running && camera != null && _detector != null) {
      File? snapshot;
      final frameClock = Stopwatch()..start();
      try {
        final capture = await camera!.takePicture();
        snapshot = File(capture.path);
        if (!_running) break;
        final bytes = await snapshot.readAsBytes();
        final hands = await _detector!.detect(bytes);
        if (!_running) break;
        final gesture = hands.length == 1 ? hands.single.gesture : null;
        final hand = hands.length == 1 ? hands.single : null;
        if (hands.isNotEmpty) {
          frameAspect = hands.first.imageWidth / hands.first.imageHeight;
        }
        final shape = hand == null || hand.score < .5
            ? const HandShape(AirPose.none, 0, 0)
            : HandShape.read(
                hand.landmarks.map((p) => Offset(p.x, p.y)).toList(),
              );
        final pose = shape.pose;
        analyzedFrame = bytes;
        handPoints = hand == null
            ? []
            : hand.landmarks
                  .map(
                    (p) =>
                        Offset(p.x / hand.imageWidth, p.y / hand.imageHeight),
                  )
                  .toList();
        frames++;
        frameMs = frameClock.elapsedMilliseconds;
        diagnostics =
            '${hands.length} mano(s) · ${shape.extended}/4 dedos extendidos · ${shape.folded}/4 flexionados · $frameMs ms\nModelo: ${gesture?.type.name ?? 'sin gesto'} ${((gesture?.confidence ?? 0) * 100).round()} %';
        observation = switch (pose) {
          AirPose.palm => 'Palma abierta',
          AirPose.fist => 'Puño cerrado',
          AirPose.none =>
            hands.length > 1 ? 'Usa solo una mano' : 'Sin gesto claro',
        };
        failures = 0;
        onPose?.call(pose);
        notifyListeners();
      } catch (e) {
        onPose?.call(AirPose.none);
        if (++failures >= 3) {
          error =
              'Se detuvo la lectura de cámara: $e. Apágala y vuelve a activarla.';
          _running = false;
          notifyListeners();
        }
      } finally {
        if (snapshot != null) {
          try {
            await snapshot.delete();
          } catch (_) {
            /* already removed */
          }
        }
      }
      if (_running) {
        await Future<void>.delayed(const Duration(milliseconds: 180));
      }
    }
  }

  Future<void> stop() async {
    _running = false;
    await _starting;
    await _loop;
    final oldCamera = camera;
    final oldDetector = _detector;
    camera = null;
    _detector = null;
    _loop = null;
    _starting = null;
    await oldCamera?.dispose();
    await oldDetector?.dispose();
    observation = 'Cámara apagada';
    analyzedFrame = null;
    handPoints = [];
    notifyListeners();
  }
}
