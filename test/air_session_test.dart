import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:terax/air/air_camera.dart';
import 'package:terax/air/air_gesture.dart';
import 'package:terax/air/air_session.dart';
import 'package:terax/app_controller.dart';
import 'package:terax/transfer/identity.dart';
import 'package:terax/transfer/transport.dart';

class FakeCamera extends AirCamera {
  bool running = false;
  int starts = 0, stops = 0;
  @override
  bool get ready => running;
  @override
  Future<void> start({int? cameraIndex}) async {
    running = true;
    starts++;
    notifyListeners();
  }

  @override
  Future<void> stop() async {
    running = false;
    stops++;
    notifyListeners();
  }

  void pose(AirPose pose) => onPose?.call(pose);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppController c;
  late FakeCamera camera;
  late Directory root;
  late ServerIdentity identity;
  setUpAll(() async {
    identity = await ServerIdentity.generate();
  });
  setUp(() async {
    c = AppController();
    camera = FakeCamera();
    root = await Directory.systemTemp.createTemp('terax-session-');
    c.server = TransferServer(
      directory: root,
      identity: identity,
      name: 'Test',
    );
  });
  tearDown(() async {
    c.dispose();
    await root.delete(recursive: true);
  });
  test('one switch starts camera and receiver, then releases both', () async {
    final session = AirSession(
      controller: c,
      camera: camera,
      canGrab: () => false,
      send: () async {},
    );
    expect(session.enabled, false);
    expect(c.server!.authorizeOffer, isNull);
    await session.setEnabled(true);
    expect(camera.starts, 1);
    expect(session.ready, true);
    expect(c.server!.authorizeOffer, isNotNull);
    await session.setEnabled(false);
    expect(camera.running, false);
    expect(c.server!.authorizeOffer, isNull);
    await session.close();
    session.dispose();
    await Future<void>.delayed(Duration.zero);
  });
  test(
    'switching off rejects the pending receipt rather than auto-accepting',
    () async {
      final session = AirSession(
        controller: c,
        camera: camera,
        canGrab: () => false,
        send: () async {},
      );
      await session.setEnabled(true);
      final pending = c.server!.authorizeOffer!(
        TransferOffer(id: 'a' * 32, name: 'photo.jpg', size: 5),
      );
      await session.setEnabled(false);
      expect(await pending, false);
      expect(c.server!.authorizeOffer, isNull);
      await session.close();
      session.dispose();
      await Future<void>.delayed(Duration.zero);
    },
  );
  test('no selected visible file means palm/fist cannot send', () async {
    var sends = 0;
    final session = AirSession(
      controller: c,
      camera: camera,
      canGrab: () => false,
      send: () async {
        sends++;
      },
    );
    await session.setEnabled(true);
    camera.pose(AirPose.palm);
    await Future<void>.delayed(const Duration(milliseconds: 370));
    camera.pose(AirPose.palm);
    camera.pose(AirPose.fist);
    await Future<void>.delayed(const Duration(milliseconds: 370));
    camera.pose(AirPose.fist);
    expect(sends, 0);
    await session.close();
    session.dispose();
    await Future<void>.delayed(Duration.zero);
  });
  test(
    'a visible file can be grabbed once without reopening the camera',
    () async {
      var sends = 0;
      final sent = Completer<void>();
      final session = AirSession(
        controller: c,
        camera: camera,
        canGrab: () => true,
        send: () async {
          sends++;
          await sent.future;
        },
      );
      await session.setEnabled(true);
      camera.pose(AirPose.palm);
      await Future<void>.delayed(const Duration(milliseconds: 370));
      camera.pose(AirPose.palm);
      camera.pose(AirPose.fist);
      await Future<void>.delayed(const Duration(milliseconds: 370));
      camera.pose(AirPose.fist);
      camera.pose(AirPose.fist);
      expect(sends, 1);
      expect(camera.starts, 1);
      expect(c.server!.authorizeOffer, isNull);
      sent.complete();
      await Future<void>.delayed(Duration.zero);
      expect(c.server!.authorizeOffer, isNotNull);
      await session.close();
      session.dispose();
      await Future<void>.delayed(Duration.zero);
    },
  );
}
