import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import 'browser.dart';

/// Lets the user choose where a file is saved, and which file to open, with
/// the phone's own file screen. That includes Google Drive or iCloud Drive
/// when the phone has them.
class UserFiles {
  /// Returns false when the user cancels.
  Future<bool> save(String name, String mimeType, Uint8List bytes) async =>
      await shareFile(name, mimeType, bytes) ??
      await FilePicker.saveFile(
            fileName: name,
            mimeType: mimeType,
            bytes: bytes,
          ) !=
          null;

  /// Returns null when the user cancels.
  Future<Uint8List?> open() async =>
      (await FilePicker.pickFile())?.readAsBytes();
}
