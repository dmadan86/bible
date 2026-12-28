import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The system's own windows for saving and opening a file, which reach whatever
/// the person has set up there, such as a cloud drive.
abstract interface class BackupFiles {
  /// False when the person changed their mind.
  Future<bool> save(Uint8List bytes, {required String name});

  /// Null when the person changed their mind. Throws a [FormatException] for a
  /// file far too large to be a backup.
  Future<Uint8List?> open();
}

class DeviceBackupFiles implements BackupFiles {
  /// A note on every verse of the Bible would still fit.
  static const _largest = 50 * 1024 * 1024;

  @override
  Future<bool> save(Uint8List bytes, {required String name}) async =>
      await FilePicker.saveFile(
        fileName: name,
        bytes: bytes,
        mimeType: 'application/json',
      ) !=
      null;

  @override
  Future<Uint8List?> open() async {
    // Any type: some systems don't know JSON and would grey the backup out.
    final file = await FilePicker.pickFile();
    if (file == null) return null;
    try {
      if ((await file.length() ?? 0) > _largest) {
        throw const FormatException('Too large');
      }
      return await file.readAsBytes();
    } finally {
      await _forgetCopy();
    }
  }

  /// Phones hand over a copy of the file, which holds the notes.
  static Future<void> _forgetCopy() async {
    try {
      await FilePicker.clearTemporaryFiles();
    } on UnimplementedError {
      // Desktops open the file itself.
    } on MissingPluginException {
      // The same, said in another way.
    }
  }
}

final backupFilesProvider = Provider<BackupFiles>((ref) => DeviceBackupFiles());
