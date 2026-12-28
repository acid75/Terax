import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:terax/air/air_receive_gate.dart';
import 'package:terax/transfer/identity.dart';
import 'package:terax/transfer/protocol.dart';
import 'package:terax/transfer/transport.dart';

void main() {
  late Directory temp;
  late ServerIdentity identity;
  late TransferServer server;
  late File source;
  late PairingInfo peer;
  late List<ReceivedFile> received;
  late List<TransferOffer> shown;
  setUpAll(() async {
    identity = await ServerIdentity.generate();
  });
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('terax-air-test-');
    received = [];
    shown = [];
    source = await File('${temp.path}/photo.jpg').writeAsBytes([1, 4, 9]);
    server = TransferServer(
      directory: Directory('${temp.path}/inbox'),
      identity: identity,
      name: 'Test receiver',
      onReceived: received.add,
      onOffered: shown.add,
    );
    await server.start(address: InternetAddress.loopbackIPv4);
    peer = server.pairingFor('127.0.0.1');
  });
  tearDown(() async {
    await server.close();
    await temp.delete(recursive: true);
  });

  test(
    'no bytes, sound or animation ready before release; verified file after',
    () async {
      final gate = AirReceiveGate(server);
      addTearDown(gate.dispose);
      final offered = Completer<void>();
      gate.addListener(() {
        if (gate.offer != null && !offered.isCompleted) offered.complete();
      });
      var ready = false;
      final send = TransferClient().send(
        source,
        peer,
        requireAirRelease: true,
        onReady: (_) => ready = true,
      );
      await offered.future.timeout(const Duration(seconds: 3));
      expect(ready, false);
      expect(shown, isEmpty);
      expect(received, isEmpty);
      expect(await server.directory.list().toList(), isEmpty);
      gate.finish(true);
      await send;
      expect(ready, true);
      expect(shown, hasLength(1));
      expect(received, hasLength(1));
      expect(await received.single.file.readAsBytes(), [1, 4, 9]);
    },
  );
  test('normal receiver cannot silently accept an air send', () async {
    await expectLater(
      TransferClient().send(source, peer, requireAirRelease: true),
      throwsA(isA<TransferException>()),
    );
    expect(received, isEmpty);
  });
  test(
    'closing the camera session rejects pending offer without saving bytes',
    () async {
      final gate = AirReceiveGate(server);
      final offered = Completer<void>();
      gate.addListener(() {
        if (gate.offer != null && !offered.isCompleted) offered.complete();
      });
      final result = expectLater(
        TransferClient().send(source, peer, requireAirRelease: true),
        throwsA(isA<TransferException>()),
      );
      await offered.future;
      gate.dispose();
      await result;
      expect(server.authorizeOffer, isNull);
      expect(shown, isEmpty);
      expect(received, isEmpty);
      // Legacy/manual transfer still works after the experimental session closes.
      await TransferClient().send(source, peer);
      expect(received, hasLength(1));
    },
  );
  test(
    'expired gesture rejects and frees receiver for another attempt',
    () async {
      final gate = AirReceiveGate(server);
      addTearDown(gate.dispose);
      await expectLater(
        TransferClient().send(source, peer, requireAirRelease: true),
        throwsA(isA<TransferException>()),
      );
      expect(gate.expired, true);
      expect(gate.offer, isNull);
      expect(received, isEmpty);
      expect(shown, isEmpty);
    },
  );
  test(
    'receiver pause while waiting cannot be bypassed by opening hand',
    () async {
      final gate = AirReceiveGate(server);
      addTearDown(gate.dispose);
      final offered = Completer<void>();
      gate.addListener(() {
        if (gate.offer != null && !offered.isCompleted) offered.complete();
      });
      final result = expectLater(
        TransferClient().send(source, peer, requireAirRelease: true),
        throwsA(isA<TransferException>()),
      );
      await offered.future;
      server.accepting = false;
      gate.finish(true);
      await result;
      expect(received, isEmpty);
      expect(shown, isEmpty);
    },
  );
  test('sender cancellation clears pending gesture immediately', () async {
    final gate = AirReceiveGate(server);
    addTearDown(gate.dispose);
    final offered = Completer<void>();
    gate.addListener(() {
      if (gate.offer != null && !offered.isCompleted) offered.complete();
    });
    final client = TransferClient();
    final result = expectLater(
      client.send(source, peer, requireAirRelease: true),
      throwsA(anything),
    );
    await offered.future;
    final id = gate.offer!.id;
    client.cancel();
    await client.cancelOffer(peer, id);
    await result;
    expect(gate.offer, isNull);
    expect(gate.expired, false);
    expect(shown, isEmpty);
    expect(received, isEmpty);
  });
}
