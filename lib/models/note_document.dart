import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;

import 'note.dart';

class NoteDocument {
  NoteDocument.open(Note? note, {bool readOnly = false})
      : controller = quill.QuillController(
          document: _read(note?.content ?? '', note?.richText),
          selection: const TextSelection.collapsed(offset: 0),
          readOnly: readOnly,
        );

  static const limit = 10000;
  static const _maxJson = 180000;
  final quill.QuillController controller;

  // Quill always ends the document with one structural newline.
  String get text {
    final raw = controller.document.toPlainText();
    return raw.endsWith('\n') ? raw.substring(0, raw.length - 1) : raw;
  }

  static const _allowed = <String, Set<Object>>{
    'bold': {true},
    'italic': {true},
    'underline': {true},
    'header': {1, 2},
    'list': {'ordered', 'bullet'},
  };

  static List<Map<String, dynamic>> _operations(List<dynamic> input) {
    final result = <Map<String, dynamic>>[];
    for (final item in input) {
      if (item is! Map || item['insert'] is! String) {
        throw const FormatException('Só é permitido texto no editor.');
      }
      final value = item['insert'] as String;
      if (value.isEmpty) continue;
      final attributes = item['attributes'] as Map?;
      final styles = <String, dynamic>{};
      if (attributes != null) {
        for (final entry in _allowed.entries) {
          final style = attributes[entry.key];
          if (entry.value.contains(style)) styles[entry.key] = style;
        }
      }
      result.add({
        'insert': value,
        if (styles.isNotEmpty) 'attributes': styles,
      });
    }
    return result;
  }

  static quill.Document _read(String content, String? json) {
    final plain = '$content\n';
    if (json != null && json.length <= _maxJson) {
      try {
        final ops = _operations(jsonDecode(json) as List);
        if (ops.map((op) => op['insert']).join() == plain) {
          final doc = quill.Document.fromJson(ops);
          if (doc.toPlainText() == plain) return doc;
        }
      } catch (_) {
        // Old clients may have updated only the plain text.
      }
    }
    return quill.Document.fromJson([
      <String, dynamic>{'insert': plain},
    ]);
  }

  String? encode() {
    final ops = _operations(controller.document.toDelta().toJson());
    if (!ops.any((op) => op.containsKey('attributes'))) return null;
    return jsonEncode(ops);
  }

  String? validate() {
    final value = text;
    if (value.trim().isEmpty) return 'Preenche este campo.';
    if (value.runes.length > limit) return 'Máximo de 10 000 caracteres.';
    try {
      if ((encode()?.length ?? 0) > _maxJson) {
        return 'Reduz a quantidade de formatação nesta nota.';
      }
    } on FormatException catch (error) {
      return error.message;
    }
    return null;
  }

  void append(String suffix) {
    final end = controller.document.length - 1;
    controller.replaceText(
      end,
      0,
      suffix,
      TextSelection.collapsed(offset: end + suffix.length),
    );
  }
}
