import 'dart:typed_data';
import '../library/library_service.dart';

class AirParcel {
  const AirParcel({required this.item, this.preview});
  final LibraryItem item;
  final Uint8List? preview;
}
