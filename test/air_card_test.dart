import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:terax/air/air_parcel.dart';
import 'package:terax/air/air_session.dart';
import 'package:terax/app_controller.dart';
import 'package:terax/library/library_service.dart';
import 'package:terax/theme/terax_theme.dart';
import 'package:terax/ui/air_parcel_card.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader('Figtree')..addFont(
          rootBundle.load('assets/fonts/Figtree-VariableFont_wght.ttf'),
        ))
        .load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  for (final width in [200.0, 320.0]) {
    testWidgets('held card fits $width with large text and cancel action', (
      tester,
    ) async {
      final c = AppController();
      final session = AirSession(
        controller: c,
        canGrab: () => false,
        capture: () async => null,
        sendParcel: (_, _) async => false,
      );
      final image = File('test/fixtures/public_media/wallpaper-0.jpg');
      final bytes = image.readAsBytesSync();
      session.held = AirParcel(
        item: LibraryItem(
          id: 'demo',
          name: 'Horizonte.jpg',
          isDirectory: false,
          isImage: true,
          size: bytes.length,
          modified: DateTime(2026),
          localFile: image,
        ),
        preview: bytes,
      );
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          theme: TeraxTheme.build(TeraxPlatform.windows),
          home: Scaffold(
            body: Center(
              child: MediaQuery(
                data: MediaQueryData(
                  textScaler: TextScaler.linear(width == 200 ? 2 : 1),
                ),
                child: RepaintBoundary(
                  key: key,
                  child: SizedBox(
                    width: width,
                    child: AirParcelCard(session: session),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => precacheImage(MemoryImage(bytes), key.currentContext!),
      );
      await tester.pumpAndSettle();
      expect(find.text('En tu mano'), findsOneWidget);
      expect(find.text('Horizonte.jpg'), findsOneWidget);
      expect(tester.takeException(), isNull);
      if (Platform.environment['TERAX_CAPTURE_AIR'] == '1') {
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final capture = await boundary.toImage(pixelRatio: 2);
          final data = await capture.toByteData(format: ui.ImageByteFormat.png);
          await File(
            'tmp/air-held-${width.toInt()}.png',
          ).writeAsBytes(data!.buffer.asUint8List());
          capture.dispose();
        });
      }
      await tester.tap(find.byTooltip('Cancelar gesto'));
      await tester.pumpAndSettle();
      expect(find.text('En tu mano'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await session.close();
      session.dispose();
      c.dispose();
      await tester.pumpAndSettle();
    });
  }
}
