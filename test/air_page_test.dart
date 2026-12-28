import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:terax/app_controller.dart';
import 'package:terax/theme/terax_theme.dart';
import 'package:terax/ui/air_transfer_page.dart';

void main() {
  for (final size in [const Size(412, 892), const Size(1280, 800)]) {
    testWidgets(
      'air screen fits $size and camera requires explicit activation',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final controller = AppController();
        await tester.pumpWidget(
          MaterialApp(
            theme: TeraxTheme.build(
              size.width < 600 ? TeraxPlatform.android : TeraxPlatform.windows,
            ),
            home: AirTransferPage(
              controller: controller,
              chooseFile: () async => null,
              onSend: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Gestos en el aire · Prueba'), findsOneWidget);
        expect(find.byType(CameraPreview), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Soltar y recibir'));
        await tester.pumpAndSettle();
        expect(find.text('Elige un archivo para agarrar'), findsNothing);
        expect(find.byType(CameraPreview), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        controller.dispose();
      },
    );
  }
}
