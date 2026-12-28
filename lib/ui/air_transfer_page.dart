import 'dart:async';
import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import '../air/air_camera.dart';
import '../air/air_gesture.dart';
import '../air/air_receive_gate.dart';
import '../app_controller.dart';
import '../library/library_service.dart';
import '../theme/terax_theme.dart';
import 'components/terax_components.dart';
import 'transfer_scene.dart';
import 'air_vision_preview.dart';

class AirTransferPage extends StatefulWidget {
  const AirTransferPage({
    super.key,
    required this.controller,
    required this.chooseFile,
    required this.onSend,
  });
  final AppController controller;
  final Future<LibraryItem?> Function() chooseFile;
  final Future<void> Function() onSend;
  @override
  State<AirTransferPage> createState() => _AirTransferPageState();
}

class _AirTransferPageState extends State<AirTransferPage>
    with WidgetsBindingObserver {
  final camera = AirCamera();
  final clock = Stopwatch()..start();
  AirGestureSequence sequence = AirGestureSequence(receiving: false);
  AirReceiveGate? gate;
  Timer? ticker;
  bool receiving = false, grabbed = false, released = false, choosing = false;
  bool active = true, stopping = false;
  String? hint;
  String? _offerId;
  String? _destination;
  final mediaKey = GlobalKey();
  Rect? departureRect;
  AppController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    camera.onPose = _pose;
    camera.addListener(_cameraChanged);
    c.addListener(_controllerChanged);
    ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && gate?.offer != null) setState(() {});
    });
  }

  void _controllerChanged() {
    if (!mounted) return;
    if (gate != null &&
        (c.server != gate!.server || c.server?.accepting != true)) {
      _closeGate();
    }
    if (grabbed && c.peer?.fingerprint != _destination && c.busy) c.cancel();
    setState(() {});
  }

  void _cameraChanged() {
    if (!mounted) return;
    if (camera.ready &&
        receiving &&
        gate == null &&
        active &&
        c.server?.accepting == true) {
      gate = AirReceiveGate(c.server!)..addListener(_gateChanged);
    }
    if (!camera.ready && !camera.loading) _closeGate();
    setState(() {});
  }

  void _gateChanged() {
    if (!mounted) return;
    final id = gate?.offer?.id;
    if (id != _offerId) {
      _offerId = id;
      sequence.reset();
      released = false;
      hint = null;
    }
    setState(() {});
  }

  void _closeGate() {
    gate?.removeListener(_gateChanged);
    gate?.dispose();
    gate = null;
    _offerId = null;
    sequence.reset();
  }

  void _pose(AirPose pose) {
    if (!mounted || !active || !camera.ready || choosing) return;
    if (receiving) {
      if (gate?.offer == null) {
        sequence.reset();
        return;
      }
      if (sequence.add(pose, clock.elapsed)) {
        gate!.finish(true);
        released = true;
        hint = 'Soltado · recibiendo y verificando';
      }
    } else {
      if (!c.canSend ||
          c.incoming != null ||
          grabbed ||
          c.state != SendState.idle) {
        sequence.reset();
        return;
      }
      if (sequence.add(pose, clock.elapsed)) {
        final box = mediaKey.currentContext?.findRenderObject();
        departureRect = box is RenderBox && box.hasSize
            ? box.localToGlobal(Offset.zero) & box.size
            : null;
        grabbed = true;
        _destination = c.peer?.fingerprint;
        hint = 'Agarrado · abre la mano ante la cámara del receptor (9 s)';
        unawaited(widget.onSend());
      }
    }
    setState(() {});
  }

  Future<void> _stop() async {
    if (stopping) return;
    stopping = true;
    _closeGate();
    sequence.reset();
    if (grabbed && c.busy && c.progress < 1) c.cancel();
    await camera.stop();
    stopping = false;
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    active =
        state == AppLifecycleState.resumed ||
        (Platform.isWindows && state == AppLifecycleState.inactive);
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      unawaited(_stop());
    } else if (active) {
      _cameraChanged();
    }
  }

  Future<void> _choose() async {
    choosing = true;
    sequence.reset();
    await _stop();
    try {
      final item = await widget.chooseFile();
      if (!mounted) return;
      if (item != null) await c.selectLibraryItem(item);
      if (!mounted) return;
      c.dismissTransfer(received: false);
      setState(() {
        grabbed = released = false;
        hint = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() => hint = 'No se pudo abrir el archivo. Intenta de nuevo.');
      }
    } finally {
      if (mounted) setState(() => choosing = false);
    }
  }

  Future<void> _role(bool value) async {
    await _stop();
    if (!mounted) return;
    setState(() {
      receiving = value;
      sequence = AirGestureSequence(receiving: value);
      grabbed = released = false;
      hint = null;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ticker?.cancel();
    c.removeListener(_controllerChanged);
    camera.removeListener(_cameraChanged);
    camera.onPose = null;
    _closeGate();
    if (grabbed && c.busy && c.progress < 1) c.cancel();
    unawaited(camera.stop().whenComplete(camera.dispose));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = TeraxColors.of(context);
    final pending = gate?.offer;
    final status =
        (!receiving && grabbed && c.state == SendState.complete
            ? 'Recibido y verificado en el otro equipo'
            : receiving && released && c.receiveComplete
            ? 'Recibido y verificado'
            : !receiving && c.selected == null
            ? 'Elige un archivo antes de agarrar'
            : !receiving && !c.peerOnline
            ? 'Conecta tu otro equipo antes de agarrar'
            : null) ??
        hint ??
        (receiving
            ? pending != null
                  ? 'Muestra el puño y abre la mano · ${gate!.secondsLeft} s'
                  : 'Esperando que el otro equipo agarre un archivo'
            : sequence.armed
            ? 'Ahora cierra el puño para agarrarlo'
            : 'Muestra la palma abierta y después cierra el puño');
    return Scaffold(
      appBar: AppBar(title: const Text('Gestos en el aire · Prueba')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: TeraxSize.settingsWidth,
            ),
            child: ListView(
              padding: const EdgeInsets.all(TeraxSpace.s20),
              children: [
                Text('Agarra aquí. Suelta allá.', style: TeraxText.headline),
                const SizedBox(height: TeraxSpace.s8),
                Text(
                  'Activa Recibir y la cámara en el otro equipo primero. Mantén cada gesto medio segundo, con una sola mano bien iluminada. Tienes 9 segundos para soltar.',
                  style: TeraxText.body,
                ),
                const SizedBox(height: TeraxSpace.s16),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                      value: false,
                      icon: Icon(Icons.back_hand_outlined),
                      label: Text('Agarrar y enviar'),
                    ),
                    ButtonSegment(
                      value: true,
                      icon: Icon(Icons.pan_tool_outlined),
                      label: Text('Soltar y recibir'),
                    ),
                  ],
                  selected: {receiving},
                  onSelectionChanged: c.busy || c.incoming != null || stopping
                      ? null
                      : (v) => _role(v.single),
                ),
                const SizedBox(height: TeraxSpace.s16),
                if (!receiving) ...[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.insert_drive_file_outlined),
                    title: Text(
                      c.selectedName ?? 'Elige un archivo para agarrar',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      'Destino: ${c.peer?.name ?? 'sin equipo vinculado'}',
                    ),
                    trailing: TextButton(
                      onPressed: c.busy || c.picking || choosing
                          ? null
                          : _choose,
                      child: const Text('Elegir'),
                    ),
                  ),
                  if (c.outgoingPreview != null)
                    KeyedSubtree(
                      key: mediaKey,
                      child: AnimatedScale(
                        scale: grabbed ? .65 : 1,
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : TeraxMotion.previewExit,
                        child: Image.memory(
                          c.outgoingPreview!,
                          height: TeraxSize.dragPreview,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                ],
                if (pending != null)
                  ListTile(
                    leading: const Icon(Icons.pending_outlined),
                    title: Text(pending.name),
                    subtitle: Text(
                      'Pendiente · ${formatBytes(pending.size)} · ${gate!.secondsLeft} s',
                    ),
                  ),
                if (gate?.expired == true)
                  const ListTile(
                    leading: Icon(Icons.timer_off_outlined),
                    title: Text('Tiempo agotado'),
                    subtitle: Text('Vuelve a agarrar el archivo en el emisor.'),
                  ),
                const SizedBox(height: TeraxSpace.s12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(TeraxRadius.lg),
                  child: SizedBox(
                    height: TeraxSize.camera,
                    child: ColoredBox(
                      color: colors.surface,
                      child: camera.analyzedFrame != null
                          ? AirVisionPreview(
                              bytes: camera.analyzedFrame!,
                              points: camera.handPoints,
                              aspect: camera.frameAspect,
                            )
                          : camera.cameraOpen
                          ? Center(
                              child: AspectRatio(
                                aspectRatio: camera.camera!.value.aspectRatio,
                                child: CameraPreview(camera.camera!),
                              ),
                            )
                          : Center(
                              child: camera.loading
                                  ? const CircularProgressIndicator()
                                  : const Icon(
                                      Icons.videocam_off_outlined,
                                      size: TeraxSize.iconLg,
                                    ),
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: TeraxSpace.s12),
                if (camera.frames > 0)
                  Text(
                    'Vista analizada · imagen ${camera.frames}\n${camera.diagnostics}',
                    style: TeraxText.caption.copyWith(color: colors.textMuted),
                  ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    camera.error != null
                        ? Icons.error_outline
                        : camera.ready
                        ? Icons.videocam_outlined
                        : Icons.videocam_off_outlined,
                    color: colors.mint,
                  ),
                  title: Text(camera.observation, style: TeraxText.label),
                  subtitle: Text(
                    camera.error ??
                        (camera.ready ||
                                camera.loading ||
                                camera.cameraOpen ||
                                hint != null
                            ? status
                            : 'Cámara apagada · activa solo durante esta prueba'),
                    style: TeraxText.caption,
                  ),
                ),
                if (camera.cameras.length > 1 && !c.busy && pending == null)
                  DropdownButtonFormField<int>(
                    initialValue: camera.index,
                    decoration: const InputDecoration(labelText: 'Cámara'),
                    items: [
                      for (var i = 0; i < camera.cameras.length; i++)
                        DropdownMenuItem(
                          value: i,
                          child: Text(
                            'Cámara ${i + 1} · ${TeraxPlatform.of(context) == TeraxPlatform.windows ? camera.cameras[i].name : switch (camera.cameras[i].lensDirection) {
                                    CameraLensDirection.front => 'Frontal',
                                    CameraLensDirection.back => 'Trasera',
                                    CameraLensDirection.external => 'Externa',
                                  }}',
                          ),
                        ),
                    ],
                    onChanged: camera.loading || stopping
                        ? null
                        : (i) async {
                            await _stop();
                            if (mounted && active) {
                              await camera.start(cameraIndex: i);
                            }
                          },
                  ),
                TeraxPrimaryButton(
                  label: camera.cameraOpen
                      ? 'Apagar cámara y cancelar gesto'
                      : 'Activar cámara',
                  icon: camera.cameraOpen
                      ? Icons.stop_circle_outlined
                      : Icons.videocam_outlined,
                  onPressed: camera.loading || stopping || choosing
                      ? null
                      : camera.cameraOpen
                      ? _stop
                      : () async {
                          if (receiving &&
                              (c.server == null ||
                                  c.server?.accepting != true)) {
                            setState(
                              () => hint =
                                  'Activa la recepción de Terax primero.',
                            );
                            return;
                          }
                          sequence.reset();
                          await camera.stop();
                          if (mounted && active) await camera.start();
                        },
                ),
                if (Platform.isWindows && camera.error != null)
                  TextButton.icon(
                    icon: const Icon(Icons.settings_outlined),
                    label: const Text('Abrir permisos de cámara de Windows'),
                    onPressed: () async {
                      await Process.start('explorer.exe', [
                        'ms-settings:privacy-webcam',
                      ]);
                    },
                  ),
                if (grabbed && !c.busy)
                  TextButton.icon(
                    onPressed: () {
                      c.dismissTransfer(received: false);
                      setState(() {
                        grabbed = false;
                        hint = null;
                        sequence.reset();
                      });
                    },
                    icon: const Icon(Icons.refresh),
                    label: const Text('Preparar otro intento'),
                  ),
                if (c.error != null)
                  ListTile(
                    leading: const Icon(Icons.error_outline),
                    title: Text(c.error!),
                  ),
                if ((!receiving && (c.busy || c.state == SendState.complete)) ||
                    (receiving && c.incomingVisual != null))
                  TransferScene(
                    controller: c,
                    outbound: !receiving,
                    docked: true,
                    departureRect: departureRect,
                    onDismiss: () => c.dismissTransfer(
                      outgoing: !receiving,
                      received: receiving,
                    ),
                  ),
                const SizedBox(height: TeraxSpace.s12),
                Text(
                  'Reconocimiento local, sin micrófono ni envío de imágenes de cámara. Se analizan capturas temporales que se borran tras cada lectura. Al salir o cambiar de app se apaga la cámara. Usa ambas apps actualizadas.',
                  style: TeraxText.caption.copyWith(color: colors.textMuted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
