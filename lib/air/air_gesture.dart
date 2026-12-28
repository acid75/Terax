enum AirPose { none, palm, fist }

/// Requires a stable starting pose followed by a stable finishing pose.
/// Brief transition uncertainty is tolerated; sustained loss resets the sequence.
class AirGestureSequence {
  AirGestureSequence({required this.receiving});
  final bool receiving;
  static const hold = Duration(milliseconds: 350);
  static const maxGap = Duration(milliseconds: 1800);
  static const transitionGrace = Duration(milliseconds: 650);
  AirPose _candidate = AirPose.none;
  Duration? _since, _last, _missingSince;
  int _samples = 0;
  bool armed = false, fired = false;

  void reset() {
    _candidate = AirPose.none;
    _since = _last = _missingSince = null;
    _samples = 0;
    armed = fired = false;
  }

  bool add(AirPose pose, Duration now) {
    if (fired) return false;
    if (_last != null && (now - _last! > maxGap || now < _last!)) reset();
    _last = now;
    if (pose == AirPose.none) {
      _missingSince ??= now;
      if (now - _missingSince! >= transitionGrace) armed = false;
      _candidate = pose;
      _since = null;
      _samples = 0;
      return false;
    }
    if (_missingSince != null && now - _missingSince! >= transitionGrace) {
      armed = false;
    }
    _missingSince = null;
    if (pose != _candidate) {
      _candidate = pose;
      _since = now;
      _samples = 1;
      return false;
    }
    _samples++;
    if (_samples < 2 || now - _since! < hold) return false;
    final start = receiving ? AirPose.fist : AirPose.palm;
    final end = receiving ? AirPose.palm : AirPose.fist;
    if (pose == start) armed = true;
    if (armed && pose == end) {
      fired = true;
      return true;
    }
    return false;
  }
}
