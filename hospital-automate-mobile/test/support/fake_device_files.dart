import 'dart:typed_data';

import 'package:hms_mobile/core/platform/device_files.dart';

// Synthetic data only. Stands in for the phone's file picker and print
// dialog: [next] is what the picker returns, [pdfs] what was printed.
class FakeDeviceFiles implements DeviceFiles {
  PickedUpload? next;
  final List<List<String>> pickRequests = [];
  final List<(String, Uint8List)> pdfs = [];
  Object? printError;

  @override
  Future<PickedUpload?> pick(List<String> extensions) async {
    pickRequests.add(extensions);
    return next;
  }

  @override
  Future<void> showPdf(String name, Uint8List bytes) async {
    if (printError != null) throw printError!;
    pdfs.add((name, bytes));
  }
}
