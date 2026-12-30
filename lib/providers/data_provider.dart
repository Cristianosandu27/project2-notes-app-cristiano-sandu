import 'package:flutter/foundation.dart';

import '../models/note.dart';
import '../services/note_search.dart';
import '../services/note_store.dart';

class DataProvider extends ChangeNotifier {
  DataProvider(this.store);
  final NoteStore store;
  late final Stream<List<Note>> notes = store.watch();
  late final history = SearchHistory(store.storage.uid);
  String query = '';
  String? subject;
  NoteOrder order = NoteOrder.updated;

  void search(String value) {
    query = value;
    notifyListeners();
  }

  void sortBy(NoteOrder value) {
    order = value;
    notifyListeners();
  }

  void select(String? value) {
    subject = value;
    notifyListeners();
  }

  List<Note> filter(List<Note> items, String? activeSubject) =>
      findNotes(items, query, activeSubject, order);
}
