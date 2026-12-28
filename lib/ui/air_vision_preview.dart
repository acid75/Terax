import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../theme/terax_theme.dart';

/// Paint the landmarks over the exact analyzed JPEG, never over a newer live
/// frame. This avoids misleading tracking caused by inference/camera latency.
class AirVisionPreview extends StatefulWidget {
  const AirVisionPreview({
    super.key,
    required this.bytes,
    required this.points,
    required this.aspect,
  });
  final Uint8List bytes;
  final List<Offset> points;
  final double aspect;
  @override
  State<AirVisionPreview> createState() => _AirVisionPreviewState();
}

class _AirVisionPreviewState extends State<AirVisionPreview> {
  ImageProvider _provider(Uint8List bytes) =>
      ResizeImage(MemoryImage(bytes), width: 640);
  @override
  void didUpdateWidget(covariant AirVisionPreview old) {
    super.didUpdateWidget(old);
    if (!identical(old.bytes, widget.bytes)) unawaitedEviction(old.bytes);
  }

  void unawaitedEviction(Uint8List bytes) {
    _provider(bytes).evict();
  }

  @override
  void dispose() {
    unawaitedEviction(widget.bytes);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
    child: AspectRatio(
      aspectRatio: widget.aspect,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image(
            image: _provider(widget.bytes),
            fit: BoxFit.contain,
            gaplessPlayback: false,
          ),
          IgnorePointer(
            child: CustomPaint(
              painter: _HandPainter(
                widget.points,
                TeraxColors.of(context).mint,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _HandPainter extends CustomPainter {
  _HandPainter(this.points, this.color);
  final List<Offset> points;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    if (points.length != 21) return;
    Offset p(int i) =>
        Offset(points[i].dx * size.width, points[i].dy * size.height);
    final pen = Paint()
      ..color = color
      ..strokeWidth = TeraxSize.focusBorder;
    for (final chain in [
      [0, 1, 2, 3, 4],
      [0, 5, 6, 7, 8],
      [5, 9, 10, 11, 12],
      [9, 13, 14, 15, 16],
      [13, 17, 18, 19, 20],
      [17, 0],
    ]) {
      for (var i = 1; i < chain.length; i++) {
        canvas.drawLine(p(chain[i - 1]), p(chain[i]), pen);
      }
    }
    for (var i = 0; i < 21; i++) {
      canvas.drawCircle(p(i), TeraxSpace.s4, pen);
    }
  }

  @override
  bool shouldRepaint(covariant _HandPainter old) =>
      old.points != points || old.color != color;
}
