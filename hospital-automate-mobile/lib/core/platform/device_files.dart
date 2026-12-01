import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:printing/printing.dart';

/// A file the user picked, read into memory for upload.
class PickedUpload {
  const PickedUpload({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;

  int get size => bytes.length;

  /// The extension without the dot, lower case ('' when there is none).
  String get extension {
    final dot = name.lastIndexOf('.');
    return dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  }

  @override
  String toString() => 'PickedUpload(<redacted>, $size bytes)';
}

/// The phone's file picker and print dialog. Screens use this, never the
/// plugins directly, so widget tests can stand in for the device.
abstract interface class DeviceFiles {
  /// Lets the user choose one file with one of [extensions] (no dot);
  /// null when they cancel.
  Future<PickedUpload?> pick(List<String> extensions);

  /// Opens the system print dialog for a PDF, which also saves or shares it.
  Future<void> showPdf(String name, Uint8List bytes);
}

/// [DeviceFiles] backed by file_picker and printing.
class PlatformDeviceFiles implements DeviceFiles {
  const PlatformDeviceFiles();

  @override
  Future<PickedUpload?> pick(List<String> extensions) async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: extensions,
    );
    if (file == null) return null;
    return PickedUpload(name: file.name, bytes: await file.readAsBytes());
  }

  @override
  Future<void> showPdf(String name, Uint8List bytes) =>
      Printing.layoutPdf(name: name, onLayout: (_) async => bytes);
}
