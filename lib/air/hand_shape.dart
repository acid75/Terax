import 'dart:math' as math;
import 'dart:ui';
import 'air_gesture.dart';

class HandShape {
  const HandShape(this.pose, this.extended, this.folded);
  final AirPose pose;
  final int extended, folded;

  /// Image-space geometry, invariant to translation, scale, rotation and mirror.
  /// All four non-thumb fingers must agree; thumb position is deliberately free.
  static HandShape read(List<Offset> p) {
    const unknown = HandShape(AirPose.none, 0, 0);
    if (p.length != 21 || p.any((v) => !v.dx.isFinite || !v.dy.isFinite)) {
      return unknown;
    }
    final palm = (p[0] - p[9]).distance;
    if (palm < 1e-6 || (p[5] - p[17]).distance / palm < .18) return unknown;
    double angle(Offset a, Offset b, Offset c) {
      final u = a - b, v = c - b;
      final length = u.distance * v.distance;
      if (length < 1e-9) return 0;
      return math.acos(((u.dx * v.dx + u.dy * v.dy) / length).clamp(-1, 1)) *
          180 /
          math.pi;
    }

    var extended = 0, folded = 0;
    for (final mcp in [5, 9, 13, 17]) {
      final a = p[mcp], b = p[mcp + 1], c = p[mcp + 2], tip = p[mcp + 3];
      final pipAngle = angle(a, b, c);
      final dipAngle = angle(b, c, tip);
      final reach =
          (tip - p[0]).distance /
          (b - p[0]).distance.clamp(1e-6, double.infinity);
      final path = (a - b).distance + (b - c).distance + (c - tip).distance;
      final straightness =
          (tip - a).distance / path.clamp(1e-6, double.infinity);
      if (pipAngle > 145 &&
          dipAngle > 140 &&
          reach > 1.12 &&
          straightness > .88) {
        extended++;
      } else if ((pipAngle < 115 && straightness < .8) || reach < .93) {
        folded++;
      }
    }
    return HandShape(
      extended == 4
          ? AirPose.palm
          : folded == 4
          ? AirPose.fist
          : AirPose.none,
      extended,
      folded,
    );
  }
}
