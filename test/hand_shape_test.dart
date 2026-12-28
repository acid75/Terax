import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:terax/air/air_gesture.dart';
import 'package:terax/air/hand_shape.dart';

void main() {
  final data =
      jsonDecode(
            File('test/fixtures/air_hand_landmarks.json').readAsStringSync(),
          )
          as List;
  List<Offset> points(dynamic fixture) => [
    for (final p in fixture['points'])
      Offset((p[0] as num).toDouble(), (p[1] as num).toDouble()),
  ];
  test(
    'actual model landmarks recover rejected open hands and retain the fist',
    () {
      for (final fixture in data) {
        expect(HandShape.read(points(fixture)).pose.name, fixture['expected']);
      }
    },
  );
  test('left/right, rotation, scale and translation preserve palm/fist', () {
    for (final fixture in data) {
      for (final angle in [0.0, .7, 2.0, math.pi]) {
        for (final mirror in [-1.0, 1.0]) {
          final transformed = points(fixture).map((p) {
            final x = p.dx * mirror, y = p.dy;
            return Offset(
              42 + .4 * (x * math.cos(angle) - y * math.sin(angle)),
              77 + .4 * (x * math.sin(angle) + y * math.cos(angle)),
            );
          }).toList();
          expect(HandShape.read(transformed).pose.name, fixture['expected']);
        }
      }
    }
  });
  test('incomplete or invalid landmarks do not produce a gesture', () {
    expect(HandShape.read([]).pose, AirPose.none);
    expect(HandShape.read(List.filled(21, Offset.zero)).pose, AirPose.none);
    final invalid = points(data.first)..[8] = const Offset(double.nan, 0);
    expect(HandShape.read(invalid).pose, AirPose.none);
  });
}
