import 'dart:convert';

import 'package:web/web.dart' as web;

void exportCsv(String csv, String filename) {
  final data = base64Encode(utf8.encode('\ufeff$csv'));
  final anchor = web.document.createElement('a') as web.HTMLAnchorElement;
  anchor.href = 'data:text/csv;charset=utf-8;base64,$data';
  anchor.download = filename;
  anchor.click();
}
