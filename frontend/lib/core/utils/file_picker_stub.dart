import 'dart:typed_data';

class PickedCsvFile {
  const PickedCsvFile({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;
}

/// Non-web stub (used in VM unit tests where pickers are injected via override).
Future<PickedCsvFile?> pickCsvFile() async => null;
