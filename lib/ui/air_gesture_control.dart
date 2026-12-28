import 'package:camera/camera.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import '../air/air_session.dart';
import '../theme/terax_theme.dart';
import 'air_vision_preview.dart';
import 'air_parcel_card.dart';
export 'air_parcel_card.dart';

class AirGestureControl extends StatelessWidget {
  const AirGestureControl({
    super.key,
    required this.session,
    this.compact = false,
    this.cardKey,
  });
  final AirSession session;
  final bool compact;
  final GlobalKey? cardKey;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) {
      final control = SizedBox(
        width: compact ? TeraxSize.handoffPreview : TeraxSize.sidePanel,
        child: Row(
          children: [
            const Icon(Icons.back_hand_outlined, size: TeraxSize.iconSm),
            const SizedBox(width: TeraxSpace.s8),
            Expanded(
              child: Text(
                compact ? 'Gestos' : 'Gestos en el aire',
                style: TeraxText.labelSm,
              ),
            ),
            Switch(value: session.enabled, onChanged: session.setEnabled),
          ],
        ),
      );
      if (compact) {
        return Tooltip(
          message: session.status,
          child: SizedBox(width: TeraxSize.handoffPreview, child: control),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          control,
          AirParcelCard(session: session, key: cardKey),
          if (session.enabled) ...[
            Text(
              session.status,
              style: TeraxText.caption.copyWith(
                color: TeraxColors.of(context).textMuted,
              ),
            ),
            TextButton.icon(
              onPressed: () => showAirCamera(context, session),
              icon: const Icon(Icons.videocam_outlined),
              label: const Text('Ver cámara'),
            ),
          ],
        ],
      );
    },
  );
}

Future<void> showAirCamera(BuildContext context, AirSession session) =>
    showDialog<void>(
      context: context,
      builder: (context) => ListenableBuilder(
        listenable: Listenable.merge([session, session.camera]),
        builder: (context, _) {
          final camera = session.camera;
          return AlertDialog(
            title: const Text('Cámara de gestos'),
            content: SizedBox(
              width: TeraxSize.settingsWidth,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AirGestureControl(session: session, compact: true),
                    Text(session.status, style: TeraxText.body),
                    const SizedBox(height: TeraxSpace.s12),
                    SizedBox(
                      height: TeraxSize.camera,
                      child: camera.analyzedFrame != null
                          ? AirVisionPreview(
                              bytes: camera.analyzedFrame!,
                              points: camera.handPoints,
                              aspect: camera.frameAspect,
                            )
                          : camera.cameraOpen
                          ? CameraPreview(camera.camera!)
                          : Center(
                              child: camera.loading
                                  ? const CircularProgressIndicator()
                                  : const Icon(Icons.videocam_off_outlined),
                            ),
                    ),
                    Text(camera.diagnostics, style: TeraxText.caption),
                    if (camera.cameras.isNotEmpty)
                      DropdownButtonFormField<int>(
                        initialValue: camera.index,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Cámara'),
                        items: [
                          for (var i = 0; i < camera.cameras.length; i++)
                            DropdownMenuItem(
                              value: i,
                              child: Text(
                                camera.cameras[i].name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: camera.loading || session.controller.busy
                            ? null
                            : (i) {
                                session.preferredCamera = i;
                                session.setEnabled(true);
                              },
                      ),
                    if (Platform.isWindows && camera.error != null)
                      TextButton(
                        onPressed: () => Process.start('explorer.exe', [
                          'ms-settings:privacy-webcam',
                        ]),
                        child: const Text(
                          'Abrir permisos de cámara de Windows',
                        ),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cerrar'),
              ),
            ],
          );
        },
      ),
    );
