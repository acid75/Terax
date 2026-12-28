import 'dart:async';
import 'package:flutter/foundation.dart';
import '../app_controller.dart';
import 'air_camera.dart';
import 'air_gesture.dart';
import 'air_receive_gate.dart';

/// One foreground camera session shared by the normal library and receiver UI.
class AirSession extends ChangeNotifier {
  AirSession({
    required this.controller,
    required this.canGrab,
    required this.send,
    AirCamera? camera,
  }) : camera = camera ?? AirCamera() {
    this.camera.onPose = _pose;
    this.camera.addListener(_sync);
    controller.addListener(_sync);
  }
  final AppController controller;
  final AirCamera camera;
  final bool Function() canGrab;
  final Future<void> Function() send;
  final _sendSequence = AirGestureSequence(receiving: false);
  final _receiveSequence = AirGestureSequence(receiving: true);
  final _clock = Stopwatch()..start();
  AirReceiveGate? _gate;
  bool enabled = false, _disposed = false, _sending = false;
  String? _offerId, _destination;
  String? message;
  int? preferredCamera;
  Future<void> _changes = Future<void>.value();
  bool get ready => enabled && camera.ready;
  String get status => !enabled
      ? 'Cámara apagada'
      : camera.loading
      ? camera.observation
      : camera.error != null
      ? camera.error!
      : _gate?.offer != null
      ? 'Muestra el puño y abre la mano para recibir'
      : _sending
      ? 'Agarrado · suelta en el otro equipo'
      : canGrab()
      ? 'Muestra la palma y cierra el puño para agarrar'
      : 'Listo para recibir · abre o selecciona un archivo para enviar';

  Future<void> setEnabled(bool value) {
    if (_disposed) return Future<void>.value();
    enabled = value;
    _reset();
    if (!value) {
      _closeGate();
      if (_sending && controller.busy) controller.cancel();
    }
    notifyListeners();
    return _changes = _changes
        .then((_) async {
          if (_disposed) return;
          await camera.stop();
          if (enabled) await camera.start(cameraIndex: preferredCamera);
          _sync();
        })
        .catchError((Object e) {
          if (_disposed) return;
          enabled = false;
          camera.error = 'No se pudo cambiar la cámara: $e';
          _closeGate();
          notifyListeners();
        });
  }

  void _reset() {
    _sendSequence.reset();
    _receiveSequence.reset();
  }

  void _closeGate() {
    _gate?.removeListener(_offerChanged);
    _gate?.dispose();
    _gate = null;
    _offerId = null;
  }

  void _sync() {
    if (_disposed) return;
    final server = controller.server;
    if (!ready ||
        server == null ||
        !server.accepting ||
        controller.busy ||
        _gate?.server != server) {
      _closeGate();
    }
    if (ready &&
        server != null &&
        server.accepting &&
        !controller.busy &&
        !_sending &&
        _gate == null &&
        server.authorizeOffer == null) {
      _gate = AirReceiveGate(server)..addListener(_offerChanged);
    }
    if (_sending &&
        controller.peer?.fingerprint != _destination &&
        controller.busy) {
      controller.cancel();
    }
    notifyListeners();
  }

  void _offerChanged() {
    if (_disposed) return;
    final id = _gate?.offer?.id;
    if (_offerId != id) {
      _offerId = id;
      _reset();
    }
    notifyListeners();
  }

  void _pose(AirPose pose) {
    if (!ready || _disposed) return;
    if (_gate?.offer != null) {
      if (_receiveSequence.add(pose, _clock.elapsed)) {
        _gate!.finish(true);
        message = 'Soltado · recibiendo y verificando';
      }
    } else if (!_sending &&
        !controller.busy &&
        controller.incoming == null &&
        canGrab()) {
      if (_sendSequence.add(pose, _clock.elapsed)) {
        _sending = true;
        _destination = controller.peer?.fingerprint;
        _closeGate();
        unawaited(_send());
      }
    } else {
      _sendSequence.reset();
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> _send() async {
    try {
      await send();
    } finally {
      _sending = false;
      _reset();
      if (!_disposed) _sync();
    }
  }

  Future<void> close() async {
    enabled = false;
    _closeGate();
    if (_sending && controller.busy) controller.cancel();
    await _changes;
    await camera.stop();
  }

  @override
  void dispose() {
    _disposed = true;
    controller.removeListener(_sync);
    camera.removeListener(_sync);
    camera.onPose = null;
    unawaited(close().whenComplete(camera.dispose));
    super.dispose();
  }
}
