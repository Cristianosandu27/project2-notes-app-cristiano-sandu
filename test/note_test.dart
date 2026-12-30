import 'package:cloud_firestore/cloud_firestore.dart' show GeoPoint;
import 'package:flutter_test/flutter_test.dart';
import 'package:notas_por_cadeira/models/note.dart';

void main() {
  const fields = {'title': 'Aula', 'subject': 'SME', 'content': 'Exemplo'};

  test('Uma nota antiga abre sem imagens', () {
    final note = Note.fromMap('id', fields);
    expect(note.content, 'Exemplo');
    expect(note.images, isEmpty);
    expect(note.audio, isNull);
    expect(note.location, isNull);
  });

  test('Lê as coordenadas guardadas com a nota', () {
    const point = GeoPoint(38.759, -9.153);
    final note = Note.fromMap('id', {...fields, 'location': point});
    expect(note.location, point);
  });

  test('A nota lê voz e fotografias em simultâneo', () {
    const audio = '12345678901234567890.m4a';
    const images = ['abcdefghijklmnopqrst.jpg'];
    final note = Note.fromMap('id', {
      ...fields,
      'audio': audio,
      'images': images,
    });
    expect(note.audio, audio);
    expect(note.images, images);
  });

  test('A nota mantém a ordem das imagens', () {
    const names = ['abcdefghijklmnopqrst.jpg', '12345678901234567890.jpg'];
    final note = Note.fromMap('id', {...fields, 'images': names});
    expect(note.images, names);
  });
}
