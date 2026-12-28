import 'dart:async';
import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:hand_detection/hand_detection_native.dart';
import 'air_gesture.dart';
import 'air_detector.dart';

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
  int index = 0;

  Future<void> start({int? cameraIndex}) {
    if (_running || loading) return _starting ?? Future<void>.value();
    _running = true;
    loading = true;
    error = null;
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
      opening = CameraController(
        cameras[index],
        ResolutionPreset.low,
        enableAudio: false,
      );
      await opening.initialize();
      if (!_running) return;
      detector = await createAirDetector();
      if (!_running) return;
      camera = opening;
      _detector = detector;
      opening = null;
      detector = null;
      observation = 'Muestra una sola mano';
      _loop = _process();
    } catch (e) {
      _running = false;
      error = e is CameraException
          ? 'No se pudo abrir la cámara (${e.code}). Revisa el permiso de cámara y cierra otras apps que la usen.'
          : 'No se pudo iniciar el reconocimiento local. ${e.toString().replaceFirst('Bad state: ', '')}';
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
      try {
        final capture = await camera!.takePicture();
        snapshot = File(capture.path);
        if (!_running) break;
        final hands = await _detector!.detect(await snapshot.readAsBytes());
        if (!_running) break;
        final gesture = hands.length == 1 ? hands.single.gesture : null;
        final pose = gesture == null || gesture.confidence < .75
            ? AirPose.none
            : switch (gesture.type) {
                GestureType.openPalm => AirPose.palm,
                GestureType.closedFist => AirPose.fist,
                _ => AirPose.none,
              };
        observation = switch (pose) {
          AirPose.palm => 'Palma abierta',
          AirPose.fist => 'Puño cerrado',
          AirPose.none =>
            hands.length > 1 ? 'Usa solo una mano' : 'Sin gesto claro',
        };
        failures = 0;
        onPose?.call(pose);
        notifyListeners();
      } catch (_) {
        onPose?.call(AirPose.none);
        if (++failures >= 3) {
          error =
              'La cámara dejó de entregar imágenes. Apágala y vuelve a activarla.';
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
    notifyListeners();
  }
}
