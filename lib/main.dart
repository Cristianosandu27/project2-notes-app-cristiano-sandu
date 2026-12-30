import 'language.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart' show FlutterQuillLocalizations;
import 'providers/app_lock.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'widgets/biometric_lock.dart';
import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:provider/provider.dart';

import 'providers/auth_provider.dart';
import 'providers/data_provider.dart';
import 'providers/settings_provider.dart';
import 'services/auth_service.dart';
import 'services/note_store.dart';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'screens/login_screen.dart';
import 'screens/notes_screen.dart';

import 'app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final language = AppLanguage();
  await language.load();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    runApp(
      ChangeNotifierProvider(
        create: (_) => AuthProvider(AuthService()),
        child: LanguageScope(language: language, child: const NotesApp()),
      ),
    );
  } catch (_) {
    runApp(
      MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        home: Scaffold(
          body: Center(child: Text(language.translate('Falha ao iniciar o Firebase.'))),
        ),
      ),
    );
  }
}

class NotesApp extends StatelessWidget {
  const NotesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: context.read<AuthProvider>().sessions,
      builder: (context, snapshot) {
        final language = context.appLanguage!;
        final user = snapshot.hasError ? null : snapshot.data;
        final Widget home;
        if (snapshot.hasError) {
          home = Scaffold(
            body: Center(child: Text(context.tr('Erro de autenticação.'))),
          );
        } else if (snapshot.connectionState == ConnectionState.waiting) {
          home = const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        } else {
          home = user == null ? const LoginScreen() : const NotesScreen();
        }

        final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
        final app = Builder(
          builder: (context) {
            final mode = user == null
                ? ThemeMode.system
                : context.select<SettingsProvider, ThemeMode>((s) => s.themeMode);
            return MaterialApp(
              builder: user != null && android
                  ? (context, child) => LockGate(child: child!)
                  : null,
              title: language.translate('Notas por Cadeira'),
              locale: language.locale,
              supportedLocales: AppLanguage.supported,
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              themeMode: mode,
              themeAnimationDuration: const Duration(milliseconds: 280),
              themeAnimationCurve: Curves.easeInOut,
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                FlutterQuillLocalizations.delegate,
              ],
              home: home,
            );
          },
        );
        if (user == null) return app;
        // A new account gets a fresh navigator and a separate notes stream.
        return MultiProvider(
          key: ValueKey(user.uid),
          providers: [
            if (android)
              ChangeNotifierProvider(
                create: (_) => AppLock(
                  user.uid,
                  device: DeviceLock(user.uid, translate: language.translate),
                ),
              ),
            Provider<User>.value(value: user),
            ChangeNotifierProvider(
              create: (_) => DataProvider(NoteStore(user.uid)),
            ),
            ChangeNotifierProvider(create: (_) => SettingsProvider(user.uid)),
          ],
          child: app,
        );
      },
    );
  }
}
