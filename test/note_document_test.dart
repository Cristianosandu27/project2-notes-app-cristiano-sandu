import 'dart:convert';

import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';
import 'package:notas_por_cadeira/models/note.dart';
import 'package:notas_por_cadeira/models/note_document.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  NoteDocument open(String text, [String? richText]) {
    final note = Note.fromMap('id', {
      'title': 'Aula',
      'subject': 'SME',
      'content': text,
      'richText': richText,
    });
    final document = NoteDocument.open(note);
    addTearDown(document.controller.dispose);
    return document;
  }

  test('Preserva texto antigo, símbolos e linhas vazias', () {
    const text = 'Ação 📚\n\n**literal**\n';
    final doc = open(text);
    expect(doc.text, text);
    expect(doc.encode(), isNull);
  });

  test('Combina estilos e mantém a formatação ao inserir uma citação', () {
    final doc = open('Aula');
    for (final attr in [
      quill.Attribute.bold,
      quill.Attribute.italic,
      quill.Attribute.underline,
    ]) {
      doc.controller.formatText(0, 4, attr);
    }
    doc.append('\n\nCitação');
    final saved = open(doc.text, doc.encode());
    expect(saved.text, 'Aula\n\nCitação');
    final ops = jsonDecode(saved.encode()!) as List;
    expect(ops.first['attributes'], {
      'bold': true,
      'italic': true,
      'underline': true,
    });
  });

  test('Volta a abrir títulos, subtítulos e os dois tipos de lista', () {
    for (final style in [
      {'header': 1},
      {'header': 2},
      {'list': 'bullet'},
      {'list': 'ordered'},
    ]) {
      final doc = open('Texto', jsonEncode([
        {'insert': 'Texto'},
        {'insert': '\n', 'attributes': style},
      ]));
      final ops = jsonDecode(doc.encode()!) as List;
      expect(ops.last['attributes'], style);
    }
  });

  test('Recupera o texto se os estilos estiverem inválidos ou desatualizados', () {
    for (final json in ['{', '[{"insert":"antigo\\n"}]', '[{"insert":{}}]']) {
      final doc = open('Atual', json);
      expect(doc.text, 'Atual');
      expect(doc.encode(), isNull);
    }
  });

  test('Rejeita texto vazio e respeita o limite de conteúdo', () {
    expect(open('  ').validate(), isNotNull);
    expect(open('a' * 10000).validate(), isNull);
    expect(open('a' * 10001).validate(), isNotNull);
  });

  test('Remover o último estilo volta a produzir texto simples', () {
    final doc = open('Texto');
    doc.controller.formatText(0, 5, quill.Attribute.bold);
    expect(doc.encode(), isNotNull);
    doc.controller.formatText(0, 5, quill.Attribute.clone(quill.Attribute.bold, null));
    expect(doc.encode(), isNull);
  });
}
