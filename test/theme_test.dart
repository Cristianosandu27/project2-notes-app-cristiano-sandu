import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notas_por_cadeira/app_theme.dart';
import 'package:notas_por_cadeira/providers/settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeStorage extends Fake implements SharedPreferencesAsync {
  final values = <String, Object>{};
  final failingKeys = <String>{};

  @override
  Future<bool?> getBool(String key) async => values[key] as bool?;

  @override
  Future<String?> getString(String key) async => values[key] as String?;

  @override
  Future<void> setString(String key, String value) async {
    if (failingKeys.contains(key)) throw StateError('write');
    values[key] = value;
  }
}

void main() {
  late ThemeStorage storage;
  setUp(() => storage = ThemeStorage());

  Future<SettingsProvider> open(String uid) async {
    final settings = SettingsProvider(uid, storage: storage);
    addTearDown(settings.dispose);
    await Future<void>.delayed(Duration.zero);
    expect(settings.ready, isTrue);
    return settings;
  }

  test('Contas antigas usam o sistema e mantêm a pré-visualização', () async {
    storage.values['showPreview.A'] = false;
    final settings = await open('A');
    expect(settings.themeMode, ThemeMode.system);
    expect(settings.preview, isFalse);
  });

  test('A escolha persiste por conta e pode voltar ao sistema', () async {
    final first = await open('A');
    expect(await first.setTheme(ThemeMode.dark), isTrue);
    expect((await open('B')).themeMode, ThemeMode.system);
    final second = await open('A');
    expect(second.themeMode, ThemeMode.dark);
    await second.setTheme(ThemeMode.light);
    expect((await open('A')).themeMode, ThemeMode.light);
    await second.setTheme(ThemeMode.system);
    expect((await open('A')).themeMode, ThemeMode.system);
  });

  test('Falha ao guardar preserva o tema e permite repetir', () async {
    final settings = await open('A');
    storage.failingKeys.add('themeMode.A');
    expect(await settings.setTheme(ThemeMode.dark), isFalse);
    expect(settings.themeMode, ThemeMode.system);
    storage.failingKeys.clear();
    expect(await settings.setTheme(ThemeMode.dark), isTrue);
  });

  testWidgets('O modo automático acompanha a luminosidade do sistema', (
    tester,
  ) async {
    final platform = tester.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.light;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: ThemeMode.system,
        home: Builder(
          builder: (context) => Text(Theme.of(context).brightness.name),
        ),
      ),
    );
    expect(find.text('light'), findsOneWidget);
    platform.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(find.text('dark'), findsOneWidget);
  });

  test('Contraste de texto nos dois temas', () {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      final colors = theme.colorScheme;
      for (final (ink, background) in [
        (colors.onSurface, colors.surface),
        (colors.onSurfaceVariant, colors.surfaceContainerLow),
        (colors.onPrimary, colors.primary),
        (colors.onSecondaryContainer, colors.secondaryContainer),
      ]) {
        final levels = [ink.computeLuminance(), background.computeLuminance()]
          ..sort();
        expect(
          (levels.last + 0.05) / (levels.first + 0.05),
          greaterThanOrEqualTo(4.5),
        );
      }
    }
  });
}
