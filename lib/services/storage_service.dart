import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';

class StorageService {
  StorageService(this.uid);
  final String uid;
  static const limit = 6;
  final _picker = ImagePicker();

  Future<List<Uint8List>> pick(ImageSource source, int available) async {
    final files = <XFile>[];
    if (source == ImageSource.gallery && available > 1) {
      files.addAll(await _picker.pickMultiImage(limit: available));
    } else {
      final file = await _picker.pickImage(source: source);
      if (file != null) files.add(file);
    }
    if (files.length > available) {
      throw const FormatException('Seleciona menos imagens.');
    }
    final result = <Uint8List>[];
    for (final file in files) {
      final bytes = await FlutterImageCompress.compressWithFile(
        file.path,
        minWidth: 1280,
        minHeight: 1280,
        quality: 80,
        format: CompressFormat.jpeg,
        keepExif: false,
      );
      if (bytes == null || bytes.isEmpty || bytes.length > 5 * 1024 * 1024) {
        throw const FormatException(
          'Escolhe uma imagem mais pequena ou outro formato.',
        );
      }
      result.add(bytes);
    }
    return result;
  }

  Reference _file(String noteId, String name) {
    if (!RegExp(r'^[a-zA-Z0-9]{20}[.](jpg|m4a)$').hasMatch(name) ||
        !RegExp(r'^[a-zA-Z0-9]{20}$').hasMatch(noteId)) {
      throw const FormatException('Referência inválida.');
    }
    final path = name.endsWith('.m4a') ? 'audio/$name' : name;
    return FirebaseStorage.instance.ref('users/$uid/items/$noteId/$path');
  }

  Future<String> url(String noteId, String name) async =>
      _file(noteId, name).getDownloadURL();

  Future<void> upload(
    String noteId,
    String name,
    Uint8List bytes,
    void Function(double) progress,
  ) async {
    final task = _file(noteId, name).putData(
      bytes,
      SettableMetadata(
        contentType: name.endsWith('.m4a') ? 'audio/mp4' : 'image/jpeg',
      ),
    );
    final subscription = task.snapshotEvents.listen(
      (event) {
        if (event.totalBytes > 0) {
          progress(event.bytesTransferred / event.totalBytes);
        }
      },
      onError: (Object _) {
        // The awaited task below propagates the upload failure.
      },
    );
    try {
      await task;
    } finally {
      await subscription.cancel();
    }
  }

  Future<void> remove(String noteId, String name) async {
    try {
      await _file(noteId, name).delete();
    } on FirebaseException catch (error) {
      if (error.code != 'object-not-found') rethrow;
    }
  }
}
