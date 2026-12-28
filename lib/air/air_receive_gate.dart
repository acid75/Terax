import 'dart:async';
import 'package:flutter/foundation.dart';
import '../transfer/transport.dart';

/// A single local, explicit receiving session; never persists across screens.
class AirReceiveGate extends ChangeNotifier {
  AirReceiveGate(this.server) {
    if (server.authorizeOffer != null) throw StateError('Ya hay una sesión.');
    server.authorizeOffer = _approve;
    server.onOfferCleared = _cleared;
  }
  final TransferServer server;
  TransferOffer? offer;
  Completer<bool>? _pending;
  Timer? _expiry;
  bool expired = false, _closed = false;
  final Stopwatch _clock = Stopwatch();
  int get secondsLeft =>
      ((9000 - _clock.elapsedMilliseconds) / 1000).ceil().clamp(0, 9);

  void _cleared(String id) {
    if (offer?.id == id) finish(false);
  }

  Future<bool> _approve(TransferOffer value) async {
    if (_closed || _pending != null) return false;
    offer = value;
    expired = false;
    final pending = Completer<bool>();
    _pending = pending;
    _clock
      ..reset()
      ..start();
    _expiry = Timer(const Duration(seconds: 9), () {
      expired = true;
      finish(false);
    });
    notifyListeners();
    return pending.future;
  }

  void finish(bool accepted) {
    final pending = _pending;
    if (pending == null) return;
    _pending = null;
    _expiry?.cancel();
    _clock.stop();
    offer = null;
    pending.complete(accepted);
    if (!_closed) notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    finish(false);
    _expiry?.cancel();
    if (server.authorizeOffer == _approve) server.authorizeOffer = null;
    if (server.onOfferCleared == _cleared) server.onOfferCleared = null;
    super.dispose();
  }
}
