import '../language.dart';
import '../providers/app_lock.dart';
import '../widgets/biometric_lock.dart';
import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/settings_provider.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final language = context.appLanguage!;
    final user = context.watch<User>();
    final settings = context.watch<SettingsProvider>();
    final auth = context.watch<AuthProvider>();
    final methods = user.providerData
        .map(
          (item) => switch (item.providerId) {
            'google.com' => 'Google',
            'password' => context.tr('Email e palavra-passe'),
            _ => item.providerId,
          },
        )
        .toSet();

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('O meu perfil'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            ListTile(
              title: Text(user.displayName ?? context.tr('Conta')),
              subtitle: Text(user.email ?? context.tr('Email indisponível')),
              leading: const Icon(Icons.person_outline),
            ),
            ListTile(
              title: Text(context.tr('Métodos de acesso')),
              subtitle: Text(methods.join(', ')),
              leading: const Icon(Icons.key_outlined),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.language),
              title: Text(context.tr('Idioma')),
              subtitle: DropdownButton<Locale>(
                isExpanded: true,
                value: language.locale,
                items: const [
                  DropdownMenuItem(
                    value: AppLanguage.portuguese,
                    child: Text('Português (Portugal)'),
                  ),
                  DropdownMenuItem(
                    value: AppLanguage.englishUK,
                    child: Text('English (UK)'),
                  ),
                ],
                onChanged: language.saving
                    ? null
                    : (locale) async {
                        if (locale == null) return;
                        final saved = await language.select(locale);
                        if (!saved && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(context.tr('Erro ao guardar o idioma.'))),
                          );
                        }
                      },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: DropdownButtonFormField<ThemeMode>(
                key: ValueKey((settings.themeMode, settings.ready)),
                initialValue: settings.themeMode,
                decoration: InputDecoration(
                  labelText: context.tr('Tema da aplicação'),
                  prefixIcon: const Icon(Icons.palette_outlined),
                ),
                items: [
                  DropdownMenuItem(value: ThemeMode.system, child: Text(context.tr('Sistema'))),
                  DropdownMenuItem(value: ThemeMode.light, child: Text(context.tr('Claro'))),
                  DropdownMenuItem(value: ThemeMode.dark, child: Text(context.tr('Escuro'))),
                ],
                onChanged: !settings.ready
                    ? null
                    : (mode) async {
                        if (mode == null || mode == settings.themeMode) return;
                        final saved = await settings.setTheme(mode);
                        if (!saved && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(context.tr('Erro ao guardar o tema.'))),
                          );
                        }
                      },
              ),
            ),
            SwitchListTile(
              title: Text(context.tr('Pré-visualizar notas')),
              subtitle: Text(
                context.tr('Mostrar o início do texto na lista desta conta.'),
              ),
              value: settings.preview,
              onChanged: !settings.ready
                  ? null
                  : (value) async {
                      final saved = await settings.toggle(value);
                      if (!saved && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              context.tr('Não foi possível guardar a preferência.'),
                            ),
                          ),
                        );
                      }
                    },
            ),
            if (context.watch<AppLock?>() != null) const LockSwitch(),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              icon: const Icon(Icons.logout),
              label: Text(context.tr('Terminar sessão')),
              onPressed: auth.busy
                  ? null
                  : () async {
                      final error = await auth.signOut();
                      if (error != null && context.mounted) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(context.tr(error))));
                      }
                    },
            ),
          ],
        ),
      ),
    );
  }
}
