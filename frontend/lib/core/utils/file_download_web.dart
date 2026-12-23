import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('document')
external JSObject get _document;

/// CSP-safe, zero-eval browser CSV download using standard `dart:js_interop`.
void downloadCsvFile(String filename, String csvContent) {
  final encoded = Uri.encodeComponent(csvContent);
  final anchor = _document.callMethod<JSObject>('createElement'.toJS, 'a'.toJS);
  anchor.setProperty('href'.toJS, 'data:text/csv;charset=utf-8,$encoded'.toJS);
  anchor.setProperty('download'.toJS, filename.toJS);
  final body = _document.getProperty<JSObject?>('body'.toJS);
  body?.callMethod('appendChild'.toJS, anchor);
  anchor.callMethod('click'.toJS);
  body?.callMethod('removeChild'.toJS, anchor);
}
