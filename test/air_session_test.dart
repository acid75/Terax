import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:terax/air/air_camera.dart';
import 'package:terax/air/air_gesture.dart';
import 'package:terax/air/air_parcel.dart';
import 'package:terax/air/air_preference.dart';
import 'package:terax/air/air_session.dart';
import 'package:terax/app_controller.dart';
import 'package:terax/library/library_service.dart';
import 'package:terax/transfer/identity.dart';
import 'package:terax/transfer/transport.dart';

class FakeCamera extends AirCamera {
  bool running = false;
  int starts = 0;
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
    notifyListeners();
  }

  void pose(AirPose pose) => onPose?.call(pose);
}

void main() {
  late Directory root;
  late AppController a, b;
  late AirSession sender, receiver;
  late FakeCamera ca, cb;
  late File original, current;
  late List<ReceivedFile> received;
  late ServerIdentity ia, ib;
  setUpAll(() async {
    ia = await ServerIdentity.generate();
    ib = await ServerIdentity.generate();
  });
  Future<void> until(bool Function() condition) async {
    final end = DateTime.now().add(const Duration(seconds: 5));
    while (!condition() && DateTime.now().isBefore(end)) {
      await Future<void>.delayed(const Duration(milliseconds: 30));
    }
    expect(condition(), true);
  }

  Future<void> hold(FakeCamera camera, AirPose pose) async {
    camera.pose(pose);
    await Future<void>.delayed(const Duration(milliseconds: 380));
    camera.pose(pose);
  }

  Future<AirParcel> capture() async => AirParcel(
    item: LibraryItem(
      id: current.path,
      name: current.uri.pathSegments.last,
      isDirectory: false,
      isImage: false,
      size: await current.length(),
      modified: await current.lastModified(),
      localFile: current,
    ),
  );
  setUp(() async {
    root = await Directory.systemTemp.createTemp('terax-rendezvous-');
    a = AppController();
    b = AppController();
    ca = FakeCamera();
    cb = FakeCamera();
    received = [];
    a.server = TransferServer(
      directory: Directory('${root.path}/a'),
      identity: ia,
      name: 'A',
    );
    b.server = TransferServer(
      directory: Directory('${root.path}/b'),
      identity: ib,
      name: 'B',
      onReceived: received.add,
    );
    await a.server!.start(address: InternetAddress.loopbackIPv4);
    await b.server!.start(address: InternetAddress.loopbackIPv4);
    a.peer = b.server!.pairingFor('127.0.0.1');
    b.peer = a.server!.pairingFor('127.0.0.1');
    a.peerOnline = b.peerOnline = true;
    original = await File(
      '${root.path}/original.txt',
    ).writeAsBytes([2, 4, 6, 8]);
    current = original;
    sender = AirSession(
      controller: a,
      camera: ca,
      canGrab: () => true,
      capture: capture,
      preference: AirPreference(
        directory: () async => Directory('${root.path}/pref-a'),
      ),
      sendParcel: (parcel, id) async {
        await TransferClient().send(
          await parcel.item.resolve(),
          a.peer!,
          requireAirRelease: true,
          transferId: id,
          name: parcel.item.name,
        );
        return true;
      },
    );
    receiver = AirSession(
      controller: b,
      camera: cb,
      canGrab: () => false,
      capture: () async => null,
      preference: AirPreference(
        directory: () async => Directory('${root.path}/pref-b'),
      ),
      sendParcel: (_, _) async => false,
    );
    await sender.setEnabled(true);
    await receiver.setEnabled(true);
  });
  tearDown(() async {
    await sender.close();
    await receiver.close();
    sender.dispose();
    receiver.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await a.server!.close();
    await b.server!.close();
    a.dispose();
    b.dispose();
    await root.delete(recursive: true);
  });
  test(
    'held content survives over nine seconds and changing the selected file; release starts the verified upload',
    () async {
      await hold(ca, AirPose.palm);
      await hold(ca, AirPose.fist);
      await until(() => receiver.receivingParcel);
      expect(sender.holding, true);
      expect(received, isEmpty);
      expect(a.busy, false);
      current = await File(
        '${root.path}/different.txt',
      ).writeAsString('different');
      ca.pose(AirPose.none);
      await Future<void>.delayed(const Duration(seconds: 10));
      expect(sender.holding, true);
      expect(received, isEmpty);
      await hold(cb, AirPose.fist);
      expect(receiver.cardTitle, 'Listo para soltar');
      await hold(cb, AirPose.palm);
      await until(() => received.isNotEmpty && !sender.holding);
      expect(received.single.name, 'original.txt');
      expect(await received.single.file.readAsBytes(), [2, 4, 6, 8]);
    },
  );
  test(
    'manual transfers remain automatic while gestures are enabled',
    () async {
      await TransferClient().send(original, a.peer!);
      expect(received, hasLength(1));
    },
  );
  test(
    'pause keeps enabled preference and held parcel; resume restarts camera',
    () async {
      await hold(ca, AirPose.palm);
      await hold(ca, AirPose.fist);
      await until(() => sender.holding);
      await sender.setForeground(false);
      expect(sender.enabled, true);
      expect(ca.running, false);
      expect(sender.holding, true);
      expect(
        await AirPreference(
          directory: () async => Directory('${root.path}/pref-a'),
        ).load(),
        true,
      );
      await sender.setForeground(true);
      expect(sender.enabled, true);
      expect(ca.running, true);
      expect(sender.holding, true);
    },
  );
  test(
    'receiver cancel clears sender held state without uploading bytes',
    () async {
      await hold(ca, AirPose.palm);
      await hold(ca, AirPose.fist);
      await until(() => receiver.receivingParcel);
      receiver.cancelParcel();
      await until(() => !sender.holding);
      expect(received, isEmpty);
    },
  );
  test('air upload is rejected without a released reservation', () async {
    await expectLater(
      TransferClient().send(original, a.peer!, requireAirRelease: true),
      throwsA(anything),
    );
    expect(received, isEmpty);
  });
  test('saved enabled setting restores on next session', () async {
    final pref = AirPreference(
      directory: () async => Directory('${root.path}/restore'),
    );
    await pref.save(true);
    final cam = FakeCamera();
    final restored = AirSession(
      controller: AppController(),
      camera: cam,
      canGrab: () => false,
      capture: () async => null,
      sendParcel: (_, _) async => false,
      preference: pref,
    );
    await restored.restore();
    expect(restored.enabled, true);
    expect(cam.running, true);
    await restored.close();
    restored.controller.dispose();
    restored.dispose();
    await Future<void>.delayed(Duration.zero);
  });
}
