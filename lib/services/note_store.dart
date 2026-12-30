import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/note.dart';
import 'storage_service.dart';

class NoteStore {
  NoteStore(String uid)
    : _user = FirebaseFirestore.instance.collection('users').doc(uid),
      storage = StorageService(uid) {
    unawaited(_retryCleanup());
  }

  final StorageService storage;
  final DocumentReference<Map<String, dynamic>> _user;
  CollectionReference<Map<String, dynamic>> get _notes =>
      _user.collection('notes');
  CollectionReference<Map<String, dynamic>> get _queue =>
      _user.collection('imageCleanup');
  final _db = FirebaseFirestore.instance;

  Stream<List<Note>> watch() => _notes
      .orderBy('updatedAt', descending: true)
      .snapshots()
      .map((snapshot) => snapshot.docs.map(Note.fromFirestore).toList());

  Map<String, Object> _pending(String id) => {
    'noteId': id,
    'createdAt': FieldValue.serverTimestamp(),
  };

  // Reserve unique names before uploading. A successful transaction removes
  // these entries and queues only the files detached from the note.
  Future<void> save(
    Note? original,
    String title,
    String content,
    String subject,
    List<String> retained,
    List<Uint8List> additions,
    void Function(double) progress, {
    String? richText,
    required GeoPoint? location,
    required bool keepAudio,
    required Uint8List? recording,
  }) async {
    final doc = _notes.doc(original?.id);
    final data = Note.toFirestore(
      title: title,
      content: content,
      subject: subject,
      creating: original == null,
    );
    if (richText != null) {
      data['richText'] = richText;
    } else if (original?.richText != null) {
      data['richText'] = FieldValue.delete();
    }
    if (retained.length + additions.length > StorageService.limit) {
      throw ArgumentError('Demasiadas imagens.');
    }
    final photos = [for (final _ in additions) '${_queue.doc().id}.jpg'];
    final previous = original?.audio;
    final audio = recording != null
        ? '${_queue.doc().id}.m4a'
        : keepAudio
        ? previous
        : null;
    final added = [...photos, if (recording != null) audio!];
    final uploads = [...additions, ?recording];
    final removed =
        original?.images.where((name) => !retained.contains(name)).toList() ??
        <String>[];
    if (previous != null && previous != audio) removed.add(previous);
    if (added.isNotEmpty) {
      final batch = _db.batch();
      for (final name in added) {
        batch.set(_queue.doc(name), _pending(doc.id));
      }
      await batch.commit();
    }
    try {
      for (var i = 0; i < uploads.length; i++) {
        await storage.upload(
          doc.id,
          added[i],
          uploads[i],
          (fraction) => progress((i + fraction) / uploads.length),
        );
      }
      data['images'] = [...retained, ...photos];
      if (location != null) {
        data['location'] = location;
      } else if (original?.location != null) {
        data['location'] = FieldValue.delete();
      }
      if (audio != null) {
        data['audio'] = audio;
      } else if (previous != null) {
        data['audio'] = FieldValue.delete();
      }
      await _db.runTransaction((tx) async {
        final current = (await tx.get(doc)).data();
        if (original != null) {
          if (current == null ||
              current['location'] != original.location ||
              current['audio'] != previous ||
              current['title'] != original.title ||
              current['subject'] != original.subject ||
              current['richText'] != original.richText ||
              current['content'] != original.content ||
              !listEquals(
                List<String>.from(current['images'] as List? ?? const []),
                original.images,
              )) {
            throw StateError('A nota mudou. Volta a abri-la antes de editar.');
          }
        } else if (current != null) {
          throw StateError('Volta a criar a nota.');
        }
        for (final name in added) {
          if (!(await tx.get(_queue.doc(name))).exists) {
            throw StateError('O envio expirou. Tenta novamente.');
          }
        }
        tx.set(doc, data, SetOptions(merge: true));
        for (final name in added) {
          tx.delete(_queue.doc(name));
        }
        for (final name in removed) {
          tx.set(_queue.doc(name), _pending(doc.id));
        }
      });
    } catch (_) {
      for (final name in added) {
        await _clean(name);
      }
      rethrow;
    }
    for (final name in removed) {
      await _clean(name);
    }
  }

  Future<void> delete(String id) async {
    final doc = _notes.doc(id);
    final names = await _db.runTransaction((tx) async {
      final current = (await tx.get(doc)).data();
      final images = List<String>.from(current?['images'] as List? ?? const []);
      if (current?['audio'] case final String audio) images.add(audio);
      for (final name in images) {
        tx.set(_queue.doc(name), _pending(id));
      }
      tx.delete(doc);
      return images;
    });
    for (final name in names) {
      await _clean(name);
    }
  }

  Future<void> _clean(String name) async {
    try {
      final entry = _queue.doc(name);
      const server = GetOptions(source: Source.server);
      final pending = (await entry.get(server)).data();
      if (pending == null) return;
      final id = pending['noteId'] as String;
      final note = (await _notes.doc(id).get(server)).data();
      if (note?['audio'] == name) return;
      if ((note?['images'] as List? ?? const []).contains(name)) return;
      await storage.remove(id, name);
      await entry.delete();
    } catch (_) {
      debugPrint('Limpeza de anexo pendente.');
    }
  }

  Future<void> _retryCleanup() async {
    try {
      final cutoff = DateTime.now().subtract(const Duration(days: 1));
      final stale = await _queue
          .where('createdAt', isLessThan: Timestamp.fromDate(cutoff))
          .limit(50)
          .get();
      for (final entry in stale.docs) {
        await _clean(entry.id);
      }
    } catch (_) {
      debugPrint('Não foi possível consultar a fila de limpeza.');
    }
  }
}
