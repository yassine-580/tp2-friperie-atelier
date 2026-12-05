import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

const _sampleSide = 48;

Future<({Uint8List preview, String sample})> preparePhoto(
  Uint8List input,
) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(input);
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      final ratio = math.min(
        1.0,
        720 / math.max(descriptor.width, descriptor.height),
      );
      final codec = await descriptor.instantiateCodec(
        targetWidth: math.max(1, (descriptor.width * ratio).round()),
        targetHeight: math.max(1, (descriptor.height * ratio).round()),
      );
      try {
        final image = (await codec.getNextFrame()).image;
        try {
          final preview = await image.toByteData(
            format: ui.ImageByteFormat.png,
          );
          final sample = await _sample(image);
          if (preview == null) {
            throw const FormatException('L’image ne peut pas être lue.');
          }
          return (
            preview: preview.buffer.asUint8List(),
            sample: base64Encode(sample),
          );
        } finally {
          image.dispose();
        }
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}

Future<Uint8List> _sample(ui.Image image) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final side = _sampleSide.toDouble();
  canvas.drawColor(const ui.Color(0xFFFFFFFF), ui.BlendMode.src);
  final ratio = side / math.max(image.width, image.height);
  final width = image.width * ratio;
  final height = image.height * ratio;
  canvas.drawImageRect(
    image,
    ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
    ui.Rect.fromLTWH((side - width) / 2, (side - height) / 2, width, height),
    ui.Paint()..filterQuality = ui.FilterQuality.medium,
  );
  final picture = recorder.endRecording();
  try {
    final sampled = await picture.toImage(_sampleSide, _sampleSide);
    try {
      final rgba = await sampled.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (rgba == null) {
        throw const FormatException('L’image ne peut pas être analysée.');
      }
      final rgb = Uint8List(_sampleSide * _sampleSide * 3);
      for (var index = 0; index < _sampleSide * _sampleSide; index++) {
        rgb[index * 3] = rgba.getUint8(index * 4);
        rgb[index * 3 + 1] = rgba.getUint8(index * 4 + 1);
        rgb[index * 3 + 2] = rgba.getUint8(index * 4 + 2);
      }
      return rgb;
    } finally {
      sampled.dispose();
    }
  } finally {
    picture.dispose();
  }
}
