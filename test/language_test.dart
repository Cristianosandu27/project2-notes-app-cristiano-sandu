import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notas_por_cadeira/language.dart';
import 'package:notas_por_cadeira/providers/auth_provider.dart';
import 'package:notas_por_cadeira/screens/login_screen.dart';
import 'package:notas_por_cadeira/services/auth_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Preferences extends Fake implements SharedPreferencesAsync {
  final values = <String, String>{};
  final errors = <String>{};

  @override
  Future<String?> getString(String key) async {
    if (errors.contains('read')) throw StateError('read');
    return values[key];
  }

  @override
  Future<void> setString(String key, String value) async {
    if (errors.contains('write')) throw StateError('write');
    values[key] = value;
  }
}

class _Auth extends Fake implements AuthService {
  @override
  Stream<User?> get sessions => const Stream.empty();
}

void main() {
  late _Preferences storage;
  late AppLanguage language;

  setUp(() {
    storage = _Preferences();
    language = AppLanguage(storage: storage);
    addTearDown(language.dispose);
  });

  test('Usa português de Portugal por defeito e se a leitura falhar', () async {
    await language.load();
    expect(language.locale, const Locale('pt', 'PT'));
    storage.errors.add('read');
    await language.load();
    expect(language.translate('Guardar'), 'Guardar');
  });

  test('Recupera o idioma ao reiniciar e permite voltar ao português', () async {
    expect(await language.select(AppLanguage.englishUK), isTrue);
    final next = AppLanguage(storage: storage);
    addTearDown(next.dispose);
    await next.load();
    expect(next.locale, const Locale('en', 'GB'));
    expect(next.translate('Nova nota'), 'New note');
    await next.select(AppLanguage.portuguese);
    await language.load();
    expect(language.locale, AppLanguage.portuguese);
  });

  test('Uma falha de escrita mantém a escolha e permite tentar de novo', () async {
    storage.errors.add('write');
    expect(await language.select(AppLanguage.englishUK), isFalse);
    expect(language.locale, AppLanguage.portuguese);
    expect(language.saving, isFalse);
    storage.errors.clear();
    expect(await language.select(AppLanguage.englishUK), isTrue);
  });

  test('Traduz avisos compostos da API e preserva texto desconhecido', () async {
    await language.select(AppLanguage.englishUK);
    expect(
      language.translate('ZenQuotes indisponível. Tenta novamente. '
          'A mostrar a última seleção guardada.'),
      'ZenQuotes unavailable. Try again. Showing the last saved selection.',
    );
    expect(language.translate('SME'), 'SME');
  });

  testWidgets('O login muda de idioma e valida os campos em inglês', (tester) async {
    await tester.pumpWidget(LanguageScope(
      language: language,
      child: ChangeNotifierProvider(
        create: (_) => AuthProvider(_Auth()),
        child: const MaterialApp(home: LoginScreen()),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Entrar'), findsOneWidget);
    await language.select(AppLanguage.englishUK);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pump();
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(find.text('Use at least six characters.'), findsOneWidget);
  });
}
