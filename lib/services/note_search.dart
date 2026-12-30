import 'package:shared_preferences/shared_preferences.dart';

import '../models/note.dart';

enum NoteOrder {
  updated('Última alteração'),
  created('Criação mais recente'),
  title('Título A–Z');

  const NoteOrder(this.label);
  final String label;
}

const _accented = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
const _plain = 'aaaaaeeeeiiiiooooouuuucn';
final _accents = RegExp('[$_accented]');
final _marks = RegExp(r'[\u0300-\u036f]');
final _spaces = RegExp(r'\s+');
final _tag = RegExp(r'#[\p{L}\p{N}_-]+', unicode: true);

String _fold(String value) => value.toLowerCase().replaceAll(_marks, '').replaceAllMapped(
  _accents,
  (match) => _plain[_accented.indexOf(match[0]!)],
);

Iterable<String> _tags(Note note) =>
    _tag.allMatches(_fold('${note.title} ${note.content}')).map((m) => m[0]!);

List<String> suggestions(Iterable<Note> notes, String query) {
  final items = notes.toList();
  final prefix = _fold(query.trim());
  return {
    ...items.expand(_tags),
    ...items.map((note) => note.title),
  }.where((text) => _fold(text).contains(prefix)).take(12).toList();
}

List<Note> findNotes(
  List<Note> notes,
  String query,
  String? subject,
  NoteOrder order,
) {
  final terms = _fold(query.trim()).split(_spaces);
  final result = notes.where((note) {
    if (subject != null && note.subject != subject) return false;
    if (query.trim().isEmpty) return true;
    final text = _fold('${note.title} ${note.subject} ${note.content}');
    return terms.every((term) => term.startsWith('#')
        ? _tags(note).contains(term)
        : text.contains(term));
  }).toList();

  int newest(DateTime? a, DateTime? b) {
    if (a == null) return b == null ? 0 : 1;
    return b == null ? -1 : b.compareTo(a);
  }

  result.sort((a, b) {
    final comparison = switch (order) {
      NoteOrder.title => _fold(a.title).compareTo(_fold(b.title)),
      NoteOrder.created => newest(a.createdAt, b.createdAt),
      NoteOrder.updated => newest(a.updatedAt, b.updatedAt),
    };
    return comparison == 0 ? a.id.compareTo(b.id) : comparison;
  });
  return result;
}

class SearchHistory {
  SearchHistory(String uid, {SharedPreferencesAsync? storage})
      : _key = 'noteSearch.$uid',
        _storage = storage ?? SharedPreferencesAsync();

  final String _key;
  final SharedPreferencesAsync _storage;
  Future<void> _pending = Future<void>.value();

  Future<List<String>> read() async {
    await _pending;
    return await _storage.getStringList(_key) ?? [];
  }

  // Serialise submissions so a slow write cannot undo a later clear.
  Future<bool> save(String? query) {
    final value = query?.trim().replaceAll(_spaces, ' ');
    final operation = _pending.then((_) async {
      try {
        if (value == null) {
          await _storage.setStringList(_key, const []);
        } else if (value.isNotEmpty) {
          final previous = await _storage.getStringList(_key) ?? [];
          final recent = [value, ...previous.where((q) => _fold(q) != _fold(value))];
          await _storage.setStringList(_key, recent.take(8).toList());
        }
        return true;
      } catch (_) {
        return false;
      }
    });
    _pending = operation.then<void>((_) {});
    return operation;
  }
}
