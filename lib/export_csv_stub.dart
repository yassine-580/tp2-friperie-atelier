import 'package:flutter/services.dart';

void exportCsv(String csv, String filename) {
  Clipboard.setData(ClipboardData(text: csv));
}
