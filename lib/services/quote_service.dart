import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

enum QuoteFeed { today, quotes, random }

class QuoteResult {
  const QuoteResult(this.items, [this.notice]);
  final List<String> items;
  final String? notice;
}

class QuoteService {
  QuoteService({SharedPreferencesAsync? storage, this._client})
      : _storage = storage ?? SharedPreferencesAsync();

  static final shared = QuoteService();
  final SharedPreferencesAsync _storage;
  final http.Client? _client;
  final _pending = <QuoteFeed, Future<QuoteResult>>{};
  final _requests = <DateTime>[];
  DateTime? _blockedUntil;

  static List<String> parse(String body) {
    final rows = jsonDecode(body);
    if (rows is! List) throw const FormatException();
    final items = <String>{};
    for (final row in rows) {
      if (row is! Map) continue;
      final text = row['q'];
      final author = row['a'];
      if (text is! String || author is! String) continue;
      if (text.trim().isEmpty || author.trim().isEmpty) continue;
      if (author.toLowerCase().contains('zenquotes.io')) {
        throw const FormatException('limit');
      }
      items.add('«${text.trim()}» — ${author.trim()}');
    }
    if (items.isEmpty) throw const FormatException();
    return items.toList();
  }

  static List<String> search(Iterable<String> items, String query) {
    final term = query.trim().toLowerCase();
    return items.where((q) => q.toLowerCase().contains(term)).toList();
  }

  Future<QuoteResult> load(QuoteFeed feed) {
    return _pending.putIfAbsent(feed, () => _fetch(feed).whenComplete(() {
      _pending.remove(feed);
    }));
  }

  bool _fresh(QuoteFeed feed, DateTime saved, DateTime now) {
    if (saved.isAfter(now)) return false;
    final age = now.difference(saved);
    return switch (feed) {
      QuoteFeed.today => now.year == saved.year &&
          now.month == saved.month && now.day == saved.day,
      QuoteFeed.quotes => age < const Duration(hours: 1),
      QuoteFeed.random => false,
    };
  }

  Future<QuoteResult> _fetch(QuoteFeed feed) async {
    final key = 'zen.v1.${feed.name}';
    final now = DateTime.now();
    var cached = <String>[];
    try {
      final raw = await _storage.getString(key);
      if (raw != null) {
        final data = jsonDecode(raw) as Map;
        final saved = DateTime.parse(data['saved'] as String);
        cached = List<String>.from(data['items'] as List);
        if (cached.isNotEmpty && _fresh(feed, saved, now)) {
          return QuoteResult(cached);
        }
      }
    } catch (_) {
      // A damaged cache can be replaced by the next successful response.
    }

    QuoteResult fallback(String reason) => QuoteResult(
      cached,
      cached.isEmpty ? reason : '$reason A mostrar a última seleção guardada.',
    );

    const limit = 'Limite de pedidos atingido. Tenta novamente em 30 segundos.';
    _requests.removeWhere((time) => now.difference(time).inSeconds >= 30);
    if (_requests.length >= 5 || (_blockedUntil?.isAfter(now) ?? false)) {
      return fallback(limit);
    }
    _requests.add(now);
    final uri = Uri.https('zenquotes.io', '/api/${feed.name}');
    try {
      final response = await (_client?.get(uri) ?? http.get(uri))
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 429) throw const FormatException('limit');
      if (response.statusCode != 200) {
        return fallback('ZenQuotes indisponível. Tenta novamente.');
      }
      final items = parse(utf8.decode(response.bodyBytes));
      try {
        await _storage.setString(key, jsonEncode({
          'saved': now.toIso8601String(),
          'items': items,
        }));
      } catch (_) {
        return QuoteResult(items, 'Não foi possível guardar a seleção localmente.');
      }
      return QuoteResult(items);
    } on FormatException catch (error) {
      if (error.message == 'limit') {
        _blockedUntil = DateTime.now().add(const Duration(seconds: 30));
        return fallback(limit);
      }
      return fallback('O serviço devolveu uma resposta inválida.');
    } catch (_) {
      return fallback('Sem resposta do serviço. Verifica a ligação.');
    }
  }

  Future<List<String>> favorites(String uid) async =>
      await _storage.getStringList('quotes.favorites.$uid') ?? [];

  Future<void> saveFavorites(String uid, List<String> items) =>
      _storage.setStringList('quotes.favorites.$uid', items);
}
