import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_image_compress/flutter_image_compress.dart';

/// [photo] re-encoded as JPEG with its shorter side at most [maxSide] (never enlarged), and its size. Re-encoding also
/// drops the photo's hidden details (EXIF), such as where it was taken.
Future<({Uint8List bytes, int width, int height})> compressPhoto(Uint8List photo, {required int maxSide, required int quality}) async {
  final bytes = await FlutterImageCompress.compressWithList(photo, minWidth: maxSide, minHeight: maxSide, quality: quality);
  // A codec, not ui.ImageDescriptor: the descriptor is not implemented on the web.
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  final size = (bytes: bytes, width: frame.image.width, height: frame.image.height);
  frame.image.dispose();
  codec.dispose();
  return size;
}
