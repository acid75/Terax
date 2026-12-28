import 'package:flutter_test/flutter_test.dart';
import 'package:terax/air/air_gesture.dart';

void main() {
  bool sample(AirGestureSequence s, AirPose p, int ms) =>
      s.add(p, Duration(milliseconds: ms));
  test('sender requires stable palm then stable fist, once per attempt', () {
    final s = AirGestureSequence(receiving: false);
    expect(sample(s, AirPose.fist, 0), false);
    expect(sample(s, AirPose.fist, 400), false);
    sample(s, AirPose.palm, 500);
    sample(s, AirPose.palm, 900);
    expect(s.armed, true);
    expect(sample(s, AirPose.fist, 1000), false);
    expect(sample(s, AirPose.fist, 1400), true);
    expect(sample(s, AirPose.fist, 1800), false);
  });
  test('receiver requires fist before opening; palm alone never accepts', () {
    final s = AirGestureSequence(receiving: true);
    sample(s, AirPose.palm, 0);
    expect(sample(s, AirPose.palm, 400), false);
    sample(s, AirPose.fist, 500);
    sample(s, AirPose.fist, 900);
    sample(s, AirPose.palm, 1000);
    expect(sample(s, AirPose.palm, 1400), true);
  });
  test('jitter, ambiguous observations and lost hands do not trigger', () {
    final s = AirGestureSequence(receiving: false);
    sample(s, AirPose.palm, 0);
    sample(s, AirPose.palm, 400);
    sample(s, AirPose.none, 500);
    sample(s, AirPose.none, 1200);
    sample(s, AirPose.fist, 1300);
    expect(sample(s, AirPose.fist, 1700), false);
    sample(s, AirPose.palm, 1800);
    sample(s, AirPose.fist, 1900);
    sample(s, AirPose.palm, 2000);
    expect(sample(s, AirPose.fist, 2100), false);
  });
  test('stale frames and reset discard the previous pose sequence', () {
    final s = AirGestureSequence(receiving: false);
    sample(s, AirPose.palm, 0);
    sample(s, AirPose.palm, 400);
    sample(s, AirPose.fist, 3000);
    expect(sample(s, AirPose.fist, 3400), false);
    s.reset();
    expect(s.armed, false);
    expect(s.fired, false);
  });
  test('brief uncertainty while physically closing the hand is tolerated', () {
    final s = AirGestureSequence(receiving: false);
    sample(s, AirPose.palm, 0);
    sample(s, AirPose.palm, 400);
    sample(s, AirPose.none, 500);
    sample(s, AirPose.fist, 750);
    expect(sample(s, AirPose.fist, 1150), true);
  });
}
