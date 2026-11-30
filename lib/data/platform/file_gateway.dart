import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

/// The files the app hands out or reads; tests swap it for a fake.
abstract class FileGateway {
  /// Saves [bytes] where the user chooses, offering [name]. False when the user
  /// backs out.
  Future<bool> save(String name, Uint8List bytes);

  /// The bytes of a file the user picks, or null when they back out.
  Future<Uint8List?> pick(List<String> extensions);

  /// Opens the system's share sheet with [text] as a file called [name].
  Future<void> share(String name, String text);
}

/// What kind of file [name] is, by its ending.
String mimeTypeOf(String name) => switch (name.split('.').last.toLowerCase()) {
  'csv' => 'text/csv',
  'json' => 'application/json',
  'md' => 'text/markdown',
  _ => 'application/octet-stream',
};

class PluginFileGateway implements FileGateway {
  @override
  Future<bool> save(String name, Uint8List bytes) async {
    final saved = await FilePicker.saveFile(
      fileName: name,
      bytes: bytes,
      mimeType: mimeTypeOf(name),
    );
    // A browser downloads the file and reports no place for it.
    return kIsWeb || saved != null;
  }

  @override
  Future<Uint8List?> pick(List<String> extensions) async {
    // Android knows few endings by type, so every file is offered and the
    // content decides whether it is usable.
    final file = await FilePicker.pickFile(
      type: kIsWeb ? FileType.custom : FileType.any,
      allowedExtensions: kIsWeb ? extensions : null,
    );
    return file?.readAsBytes();
  }

  @override
  Future<void> share(String name, String text) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(utf8.encode(text), mimeType: mimeTypeOf(name))],
        fileNameOverrides: [name],
      ),
    );
  }
}

final fileGatewayProvider = Provider<FileGateway>((ref) => PluginFileGateway());
