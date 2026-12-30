import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

class PickedCsvFile {
  const PickedCsvFile({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;
}

@JS('document')
external JSObject get _document;

/// CSP-safe, zero-dependency browser CSV file picker using `dart:js_interop`.
Future<PickedCsvFile?> pickCsvFile() async {
  final completer = Completer<PickedCsvFile?>();
  final input = _document.callMethod<JSObject>('createElement'.toJS, 'input'.toJS);
  input.setProperty('type'.toJS, 'file'.toJS);
  input.setProperty('accept'.toJS, '.csv,text/csv'.toJS);
  input.setProperty('multiple'.toJS, false.toJS);

  void completeOnce(PickedCsvFile? file) {
    if (!completer.isCompleted) {
      completer.complete(file);
    }
  }

  final onChange =
      ((JSAny? _) {
        final files = input.getProperty<JSObject?>('files'.toJS);
        final length =
            (files?.getProperty<JSNumber?>('length'.toJS)?.toDartInt) ?? 0;
        if (files == null || length == 0) {
          completeOnce(null);
          return;
        }
        final file = files.callMethod<JSObject?>('item'.toJS, 0.toJS);
        if (file == null) {
          completeOnce(null);
          return;
        }
        final name =
            file.getProperty<JSString?>('name'.toJS)?.toDart ?? 'products.csv';
        final promise = file.callMethod<JSPromise<JSArrayBuffer>>(
          'arrayBuffer'.toJS,
        );
        promise.toDart
            .then((buffer) {
              final bytes = buffer.toDart.asUint8List();
              completeOnce(PickedCsvFile(name: name, bytes: bytes));
            })
            .catchError((_) {
              completeOnce(null);
            });
      }).toJS;

  final onCancel = ((JSAny? _) => completeOnce(null)).toJS;

  input.callMethod('addEventListener'.toJS, 'change'.toJS, onChange);
  input.callMethod('addEventListener'.toJS, 'cancel'.toJS, onCancel);
  input.callMethod('click'.toJS);

  return completer.future;
}
