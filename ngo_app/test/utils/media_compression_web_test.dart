@TestOn('browser')
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_image_compress/flutter_image_compress.dart'
    show FlutterImageCompressPlatform;
import 'package:flutter_image_compress_web/flutter_image_compress_web.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ngo_app/config/constants.dart';
import 'package:ngo_app/utils/media_utils.dart';

/// Renders a photo-like (gradient + soft blobs) PNG of [width] x [height].
///
/// A synthetic photo is used instead of a fixture so the test stays
/// self-contained while still being large enough to exercise the compression
/// and resize path.
Future<Uint8List> _photoPng({int width = 3000, int height = 2000}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);

  canvas.drawRect(
    ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    ui.Paint()
      ..shader = ui.Gradient.linear(
        ui.Offset.zero,
        ui.Offset(width.toDouble(), height.toDouble()),
        const [ui.Color(0xFF1E3A8A), ui.Color(0xFFF59E0B)],
      ),
  );

  for (var i = 0; i < 40; i++) {
    final dx = (i * 97) % width;
    final dy = (i * 53) % height;
    canvas.drawCircle(
      ui.Offset(dx.toDouble(), dy.toDouble()),
      80 + (i % 7) * 25,
      ui.Paint()
        ..color = ui.Color.fromARGB(90, 255 - (i * 5) % 200, 120, (i * 11) % 255)
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 40),
    );
  }

  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  picture.dispose();
  image.dispose();

  return data!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    // flutter test does not run the generated web plugin registrant, so wire
    // the canvas-based compressor up manually.
    FlutterImageCompressPlatform.instance = FlutterImageCompressWeb();
  });

  test('compressImage keeps a large photo within the upload budget', () async {
    final png = await _photoPng();
    final file = XFile.fromData(png, mimeType: 'image/png', name: 'photo.png');

    final compressed = await MediaUtils.compressImage(file);

    // JPEG output (SOI marker) and under the 400 KB cap.
    expect(compressed.length, lessThanOrEqualTo(AppConstants.imageTargetMaxBytes));
    expect(compressed[0], 0xFF);
    expect(compressed[1], 0xD8);
    // And much smaller than the source PNG.
    expect(compressed.length, lessThan(png.length));
  });

  test('generateThumbnail produces a small JPEG for grid tiles', () async {
    final png = await _photoPng(width: 1600, height: 1200);
    final file = XFile.fromData(png, mimeType: 'image/png', name: 'photo.png');

    final thumbnail = await MediaUtils.generateThumbnail(file);

    expect(thumbnail, isNotNull);
    expect(thumbnail!.length, lessThan(120 * 1024));
    expect(thumbnail[0], 0xFF);
    expect(thumbnail[1], 0xD8);
  });

  test('compressAvatar stays within the avatar budget', () async {
    final png = await _photoPng(width: 1600, height: 1600);
    final file = XFile.fromData(png, mimeType: 'image/png', name: 'avatar.png');

    final avatar = await MediaUtils.compressAvatar(file);

    expect(avatar.length, lessThanOrEqualTo(AppConstants.avatarTargetMaxBytes));
    expect(avatar[0], 0xFF);
    expect(avatar[1], 0xD8);
  });
}
