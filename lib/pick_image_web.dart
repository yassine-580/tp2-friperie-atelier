import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

Future<Uint8List?> chooseImage() {
  final picker = web.HTMLInputElement()
    ..type = 'file'
    ..accept = 'image/jpeg,image/png,image/webp';
  final result = Completer<Uint8List?>();

  Future<void> readFile() async {
    final file = picker.files?.item(0);
    if (file == null) {
      result.complete(null);
      return;
    }
    if (file.size > 12 * 1024 * 1024) {
      result.completeError(
        const FormatException('Choisissez une image de 12 Mo au maximum.'),
      );
      return;
    }
    try {
      final bytes = (await file.arrayBuffer().toDart).toDart.asUint8List();
      result.complete(bytes);
    } catch (_) {
      result.completeError(
        const FormatException('Impossible de lire cette image.'),
      );
    }
  }

  picker.addEventListener(
    'change',
    ((web.Event event) {
      unawaited(readFile());
    }).toJS,
  );
  picker.addEventListener(
    'cancel',
    ((web.Event event) {
      result.complete(null);
    }).toJS,
  );
  picker.click();
  return result.future;
}
