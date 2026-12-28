import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../app_controller.dart';
import '../transfer/protocol.dart';
import '../transfer/transport.dart';
import 'air_camera.dart';
import 'air_gesture.dart';
import 'air_parcel.dart';
import 'air_preference.dart';

/// A held parcel is independent of HTTP requests and camera visibility.
/// Only metadata is exchanged until a fresh local release on the receiver.
class AirSession extends ChangeNotifier {
  AirSession({
    required this.controller,
    required this.canGrab,
    required this.capture,
    required this.sendParcel,
    AirCamera? camera,
    TransferClient? client,
    AirPreference? preference,
  }) : camera = camera ?? AirCamera(),
       _client = client ?? TransferClient(),
       _preference = preference ?? AirPreference() {
    this.camera.onPose = _pose;
    this.camera.addListener(_sync);
    controller.addListener(_sync);
    _timer = Timer.periodic(
      const Duration(milliseconds: 750),
      (_) => unawaited(_tick()),
    );
  }
  final AppController controller;
  final AirCamera camera;
  final bool Function() canGrab;
  final Future<AirParcel?> Function() capture;
  final Future<bool> Function(AirParcel parcel, String id) sendParcel;
  final TransferClient _client;
  final AirPreference _preference;
  final _sendSequence = AirGestureSequence(receiving: false);
  final _receiveSequence = AirGestureSequence(receiving: true);
  final _clock = Stopwatch()..start();
  Timer? _timer;
  TransferServer? _server;
  AirParcel? held;
  String? _heldId;
  PairingInfo? _heldPeer;
  TransferOffer? _remote;
  String? _remoteDevice;
  String _remotePhase = 'waiting';
  DateTime? _remoteExpires;
  String? _cancelledId;
  DateTime? _cancelledUntil;
  bool enabled = false, foreground = true;
  bool _disposed = false,
      _sending = false,
      _capturing = false,
      _polling = false,
      _announced = false;
  int _revision = 0;
  String? message;
  int? preferredCamera;
  String _published = '';
  Future<void> _changes = Future<void>.value();
  bool get ready => enabled && foreground && camera.ready && !_disposed;
  bool get holding => held != null;
  bool get receivingParcel => _remote != null && _remotePhase != 'transferring';
  String? get cardName => held?.item.name ?? _remote?.name;
  Uint8List? get cardPreview =>
      held?.preview ??
      (_remote?.preview == null ? null : base64.decode(_remote!.preview!));
  String get cardTitle => holding
      ? (_sending ? 'Enviando' : 'En tu mano')
      : _remotePhase == 'armed'
      ? 'Listo para soltar'
      : _remotePhase == 'released'
      ? 'Soltado'
      : 'Contenido preparado';
  String get status => !enabled
      ? 'Cámara apagada'
      : !foreground
      ? 'Gestos activados · cámara en pausa'
      : camera.loading
      ? camera.observation
      : camera.error != null
      ? camera.error!
      : holding
      ? (message ?? 'Acerca el puño al otro equipo y abre la mano')
      : receivingParcel
      ? (_remotePhase == 'armed'
            ? 'Abre la mano cuando quieras'
            : _remotePhase == 'released'
            ? 'Esperando el archivo · aún no está recibido'
            : 'Muestra el puño para preparar la llegada')
      : canGrab()
      ? 'Muestra la palma y cierra el puño para agarrar'
      : 'Listo para recibir · abre o selecciona un archivo para enviar';

  Future<void> restore() async {
    final revision = _revision;
    final saved = await _preference.load();
    if (_disposed || revision != _revision) return;
    enabled = saved;
    await _changeCamera();
  }

  Future<void> setEnabled(bool value) async {
    if (_disposed) return;
    _revision++;
    enabled = value;
    if (!value) cancelParcel();
    _sync();
    await _preference.save(value);
    await _changeCamera();
  }

  Future<void> setForeground(bool value) async {
    if (_disposed || foreground == value) return;
    foreground = value;
    _sendSequence.reset();
    _receiveSequence.reset();
    if (!value && _remotePhase != 'transferring') _remotePhase = 'waiting';
    _sync();
    await _changeCamera();
    if (value) unawaited(_tick());
  }

  Future<void> _changeCamera() => _changes = _changes
      .then((_) async {
        if (_disposed) return;
        await camera.stop();
        if (enabled && foreground) {
          await camera.start(cameraIndex: preferredCamera);
        }
        _sync();
      })
      .catchError((Object e) {
        if (_disposed) return;
        camera.error = 'No se pudo cambiar la cámara: $e';
        _publish();
      });

  void _detach() {
    if (_server?.onAirControl == _control) _server?.onAirControl = null;
    if (_server?.authorizeOffer == _approve) _server?.authorizeOffer = null;
    if (_server?.isAirRelease == _marksRelease) _server?.isAirRelease = null;
    if (_server?.onOfferCleared == _offerEnded) _server?.onOfferCleared = null;
    _server = null;
  }

  void _sync() {
    if (_disposed) return;
    final server = enabled ? controller.server : null;
    if (_server != server) {
      _detach();
      _server = server;
      if (server != null) {
        server.onAirControl = _control;
        server.authorizeOffer = _approve;
        server.isAirRelease = _marksRelease;
        server.onOfferCleared = _offerEnded;
      }
    }
    if (held != null &&
        controller.peer?.fingerprint != _heldPeer?.fingerprint) {
      cancelParcel();
      message = 'Cambió el equipo · vuelve a agarrar el archivo';
    }
    if (_remote != null &&
        controller.latestReceived?.id == _remote!.id &&
        controller.receiveComplete) {
      _clearRemote();
    }
    _expire();
    _publish();
  }

  bool _marksRelease(TransferOffer offer) => offer.air;
  void _offerEnded(String id) {
    if (_remote?.id == id && _remotePhase == 'transferring') {
      _clearRemote();
      _publish();
    }
  }

  Future<bool> _approve(TransferOffer offer) async {
    if (!offer.air) return true; // Manual transfers retain their normal flow.
    _expire();
    final match =
        ready &&
        _remotePhase == 'released' &&
        _remote?.id == offer.id &&
        _remote?.name == offer.name &&
        _remote?.size == offer.size;
    if (match) {
      _remotePhase = 'transferring';
      _remoteExpires = DateTime.now().add(const Duration(minutes: 25));
      _publish();
    }
    return match;
  }

  Future<Map<String, dynamic>> _control(Map<String, dynamic> body) async {
    final device = body['device'], id = body['id'], action = body['action'];
    if (device is! String ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(device) ||
        id is! String ||
        !RegExp(r'^[a-f0-9]{32}$').hasMatch(id) ||
        !['prepare', 'status', 'cancel'].contains(action) ||
        !(controller.peer?.fingerprint == device ||
            controller.knownPeers.any((p) => p.fingerprint == device))) {
      throw const TransferException('Coordinación de gestos inválida.');
    }
    _expire();
    if (action == 'cancel' && _remote?.id == id && _remoteDevice == device) {
      _clearRemote();
      _publish();
      return {'phase': 'cancelled'};
    }
    if (!enabled || !ready || controller.server?.accepting != true) {
      return {'phase': 'paused'};
    }
    if (controller.busy || controller.incoming != null) {
      return {'phase': 'busy'};
    }
    if (_cancelledId == id && _cancelledUntil!.isAfter(DateTime.now())) {
      return {'phase': 'cancelled'};
    }
    if (action == 'prepare') {
      final offer = TransferOffer.parse(body);
      if (held != null ||
          _capturing ||
          _sending ||
          controller.busy ||
          controller.picking ||
          controller.incoming != null ||
          (_remote != null && _remote!.id != id)) {
        return {'phase': 'busy'};
      }
      if (_remote == null) {
        _remote = offer;
        _remoteDevice = device;
        _remotePhase = 'waiting';
        _sendSequence.reset();
        _receiveSequence.reset();
      }
    }
    if (_remote?.id != id || _remoteDevice != device) {
      return {'phase': 'unknown'};
    }
    if (action == 'cancel') {
      _clearRemote();
      _publish();
      return {'phase': 'cancelled'};
    }
    if (_remotePhase == 'waiting' || _remotePhase == 'armed') {
      _remoteExpires = DateTime.now().add(const Duration(minutes: 2));
    }
    _publish();
    return {'phase': _remotePhase};
  }

  void _expire() {
    if (_remoteExpires != null && _remoteExpires!.isBefore(DateTime.now())) {
      _clearRemote();
    }
  }

  void _clearRemote() {
    _remote = null;
    _remoteDevice = null;
    _remoteExpires = null;
    _remotePhase = 'waiting';
    _receiveSequence.reset();
  }

  void _pose(AirPose pose) {
    if (!ready) return;
    if (_remote != null && ['waiting', 'armed'].contains(_remotePhase)) {
      final released = _receiveSequence.add(pose, _clock.elapsed);
      _remotePhase = released
          ? 'released'
          : _receiveSequence.armed
          ? 'armed'
          : 'waiting';
      if (released) {
        _remoteExpires = DateTime.now().add(const Duration(seconds: 20));
      }
    } else if (_remote == null &&
        !holding &&
        !_capturing &&
        !_sending &&
        !controller.busy &&
        controller.incoming == null &&
        canGrab()) {
      if (_sendSequence.add(pose, _clock.elapsed)) unawaited(_grab());
    } else if (!holding) {
      _sendSequence.reset();
    }
    _publish();
  }

  Future<void> _grab() async {
    final peer = controller.peer;
    if (peer == null || _capturing) return;
    _capturing = true;
    try {
      final parcel = await capture();
      if (_disposed ||
          !enabled ||
          !foreground ||
          parcel == null ||
          controller.peer?.fingerprint != peer.fingerprint) {
        return;
      }
      held = parcel;
      _heldId = randomHex(16);
      _heldPeer = peer;
      message = 'Acerca el puño al otro equipo y abre la mano';
      _announced = false;
    } catch (_) {
      message = 'No se pudo agarrar el archivo. Vuelve a abrirlo.';
    } finally {
      _capturing = false;
      _sendSequence.reset();
      _publish();
    }
    unawaited(_tick());
  }

  Map<String, dynamic> _request(String action, String id) => {
    'action': action,
    'id': id,
    'device': controller.server?.identity.fingerprint,
  };
  Future<void> _tick() async {
    if (_disposed) return;
    _expire();
    _publish();
    final parcel = held, id = _heldId, peer = _heldPeer;
    if (parcel == null ||
        id == null ||
        peer == null ||
        !enabled ||
        !foreground ||
        _polling ||
        _sending ||
        controller.server == null) {
      return;
    }
    if (controller.peer?.fingerprint != peer.fingerprint) {
      cancelParcel();
      return;
    }
    if (!controller.peerOnline) {
      message = 'Sin conexión · el archivo sigue en tu mano';
      _publish();
      return;
    }
    _polling = true;
    try {
      final request = _request(_announced ? 'status' : 'prepare', id);
      if (!_announced) {
        request.addAll(
          TransferOffer(
            id: id,
            name: parcel.item.name,
            size: parcel.item.size,
            preview: parcel.preview == null
                ? null
                : base64.encode(parcel.preview!),
          ).toJson(),
        );
      }
      final result = await _client.airControl(controller.peer!, request);
      if (_disposed ||
          held != parcel ||
          _heldId != id ||
          !enabled ||
          !foreground) {
        return;
      }
      final phase = result['phase'];
      if (phase == 'cancelled') {
        cancelParcel();
        return;
      }
      _announced = phase != 'unknown';
      message = phase == 'armed'
          ? 'El otro equipo está listo · abre la mano allí'
          : phase == 'paused'
          ? 'El otro equipo está en pausa · el archivo sigue en tu mano'
          : phase == 'busy'
          ? 'El otro equipo está ocupado · el archivo sigue en tu mano'
          : 'Acerca el puño al otro equipo y abre la mano';
      if (phase == 'paused' || phase == 'busy') _announced = false;
      if (phase == 'released' &&
          !controller.busy &&
          controller.incoming == null) {
        _sending = true;
        message = 'Soltado · enviando';
        _publish();
        final sent = await sendParcel(parcel, id);
        if (held == parcel && _heldId == id) {
          if (sent) {
            held = null;
            _heldId = null;
            _heldPeer = null;
          } else {
            await _cancelRemote(peer, id);
            _heldId = randomHex(16);
            _announced = false;
            message = 'No se confirmó el envío · vuelve a soltar';
          }
        }
        _sending = false;
      }
    } catch (_) {
      if (held == parcel && _heldId == id) {
        _announced = false;
        message = 'No responde el receptor · el archivo sigue en tu mano';
      }
    } finally {
      _polling = false;
      _sending = false;
      _publish();
    }
  }

  Future<void> _cancelRemote(PairingInfo peer, String id) async {
    try {
      await _client.airControl(peer, _request('cancel', id));
    } catch (_) {
      /* Metadata expires if unreachable. */
    }
  }

  void cancelParcel() {
    final peer = _heldPeer, id = _heldId;
    if (peer != null && id != null) unawaited(_cancelRemote(peer, id));
    if (_sending && controller.busy) controller.cancel();
    held = null;
    _heldId = null;
    _heldPeer = null;
    _announced = false;
    if (_remote != null) {
      _cancelledId = _remote!.id;
      _cancelledUntil = DateTime.now().add(const Duration(seconds: 20));
    }
    _clearRemote();
    _sendSequence.reset();
    message = null;
    _publish();
  }

  void _publish() {
    if (_disposed) return;
    final key =
        '$enabled|$foreground|${camera.ready}|${camera.loading}|${camera.error}|$_heldId|${_remote?.id}|$_remotePhase|$_sending|$message|${_receiveSequence.armed}';
    if (_published != key) {
      _published = key;
      notifyListeners();
    }
  }

  Future<void> close() async {
    enabled = false;
    _timer?.cancel();
    cancelParcel();
    _detach();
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
