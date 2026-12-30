import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:notas_por_cadeira/services/quote_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MemoryPreferences extends Fake implements SharedPreferencesAsync {
  final values = <String, Object>{};

  @override
  Future<String?> getString(String key) async => values[key] as String?;

  @override
  Future<void> setString(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<List<String>?> getStringList(String key) async =>
      values[key] as List<String>?;

  @override
  Future<void> setStringList(String key, List<String> value) async {
    values[key] = value;
  }
}

void main() {
  const valid = '[{"q":"Ação","a":"Ana"}]';
  const quote = '«Ação» — Ana';
  late MemoryPreferences prefs;
  late QuoteService service;
  late List<String> paths;
  late int status;

  setUp(() {
    prefs = MemoryPreferences();
    paths = [];
    status = 200;
    service = QuoteService(
      storage: prefs,
      client: MockClient((request) async {
        paths.add(request.url.path);
        return http.Response.bytes(utf8.encode(valid), status);
      }),
    );
  });

  test('Valida as respostas e elimina duplicados', () {
    expect(QuoteService.parse(
      '[null,{},{"q":"Ação","a":"Ana"},{"q":"Ação","a":"Ana"}]',
    ), [quote]);
    expect(() => QuoteService.parse('[]'), throwsFormatException);
    expect(() => QuoteService.parse('{}'), throwsFormatException);
    expect(() => QuoteService.parse('[{"q":"limit","a":"zenquotes.io"}]'),
        throwsFormatException);
  });

  test('Pesquisa no texto e no autor sem distinguir maiúsculas', () {
    expect(QuoteService.search([quote], ' ANA '), [quote]);
    expect(QuoteService.search([quote], 'ação'), [quote]);
    expect(QuoteService.search([quote], 'xyz'), isEmpty);
  });

  test('Usa três endpoints e lê a seleção guardada após reiniciar', () async {
    for (final feed in QuoteFeed.values) {
      expect((await service.load(feed)).items, [quote]);
    }
    expect(paths, ['/api/today', '/api/quotes', '/api/random']);
    final next = QuoteService(storage: prefs, client: MockClient((_) async {
      throw StateError('Pedido inesperado');
    }));
    final cached = await next.load(QuoteFeed.quotes);
    expect(cached.items, [quote]);
    expect(cached.notice, isNull);
  });

  test('Partilha um pedido simultâneo', () async {
    await Future.wait([
      service.load(QuoteFeed.today),
      service.load(QuoteFeed.today),
    ]);
    expect(paths, ['/api/today']);
  });

  test('Mantém a última sugestão em caso de falha', () async {
    await service.load(QuoteFeed.random);
    status = 503;
    final result = await service.load(QuoteFeed.random);
    expect(result.items, [quote]);
    expect(result.notice, isNotNull);
  });

  test('Respeita o bloqueio após HTTP 429', () async {
    status = 429;
    final result = await service.load(QuoteFeed.today);
    expect(result.notice, contains('Limite'));
    await service.load(QuoteFeed.random);
    expect(paths.length, 1);
  });

  test('Limita pedidos repetidos de citações aleatórias', () async {
    for (var i = 0; i < 6; i++) {
      await service.load(QuoteFeed.random);
    }
    expect(paths.length, 5);
  });

  test('As favoritas são independentes por utilizador', () async {
    await service.saveFavorites('A', [quote]);
    expect(await service.favorites('A'), [quote]);
    expect(await service.favorites('B'), isEmpty);
    await service.saveFavorites('A', []);
    expect(await service.favorites('A'), isEmpty);
  });
}
