import 'package:flutter_test/flutter_test.dart';
import 'package:notas_por_cadeira/models/note.dart';
import 'package:notas_por_cadeira/services/note_search.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Preferences extends Fake implements SharedPreferencesAsync {
  final values = <String, List<String>>{};

  @override
  Future<List<String>?> getStringList(String key) async => values[key];

  @override
  Future<void> setStringList(String key, List<String> value) async {
    values[key] = List.of(value);
  }
}

void main() {
  final early = DateTime.utc(2026, 1);
  final lateDate = DateTime.utc(2026, 2);
  final a = Note('1', 'Revisão', 'Ação #exame', 'SME', early, lateDate);
  final b = Note('2', 'Álgebra', 'Ação #exames', 'DM', lateDate, early);
  final notes = [a, b];

  test('Combina palavras sem acentos em vários campos', () {
    expect(findNotes(notes, ' ACAO sme  revisao ', null, NoteOrder.title), [a]);
  });

  test('Respeita a cadeira e distingue etiquetas completas', () {
    expect(findNotes(notes, 'ação', 'DM', NoteOrder.updated), [b]);
    expect(findNotes(notes, '#EXAME', null, NoteOrder.updated), [a]);
    expect(findNotes(notes, '#exame', 'DM', NoteOrder.updated), isEmpty);
  });

  test('Ordena sem modificar os dados de origem', () {
    expect(findNotes(notes, '', null, NoteOrder.created), [b, a]);
    expect(findNotes(notes, '', null, NoteOrder.title), [b, a]);
    expect(findNotes(notes, '', null, NoteOrder.updated), [a, b]);
    expect(notes, [a, b]);
  });

  test('Aceita notas com datas pendentes', () {
    const pending = Note('3', 'Nota', '', 'SME', null, null);
    expect(findNotes([pending, a], '', null, NoteOrder.created), [a, pending]);
  });

  test('Sugere etiquetas e títulos sem repetir', () {
    expect(suggestions([a, a], '#ex'), ['#exame']);
    expect(suggestions(notes, 'alge'), ['Álgebra']);
  });

  test('Guarda por conta e elimina pesquisas equivalentes', () async {
    final prefs = _Preferences();
    final history = SearchHistory('A', storage: prefs);
    await history.save('Ação');
    await history.save('  acao ');
    expect(await SearchHistory('A', storage: prefs).read(), ['acao']);
    expect(await SearchHistory('B', storage: prefs).read(), isEmpty);
  });

  test('Limita a oito pesquisas e respeita a ordem das operações', () async {
    final history = SearchHistory('A', storage: _Preferences());
    await Future.wait([for (var i = 0; i < 10; i++) history.save('item $i')]);
    final recent = await history.read();
    expect(recent.length, 8);
    expect(recent.first, 'item 9');
    await Future.wait([history.save('outra'), history.save(null)]);
    expect(await history.read(), isEmpty);
  });
}
