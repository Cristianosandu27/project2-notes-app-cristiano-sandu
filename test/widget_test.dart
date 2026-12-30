import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notas_por_cadeira/providers/auth_provider.dart';
import 'package:notas_por_cadeira/screens/login_screen.dart';
import 'package:notas_por_cadeira/services/auth_service.dart';
import 'package:provider/provider.dart';

class FakeAuth extends Fake implements AuthService {
  @override
  Stream<User?> get sessions => const Stream.empty();
  String? resetEmail;
  bool googleRequested = false;

  @override
  Future<void> reset(String email) async {
    resetEmail = email;
  }

  @override
  Future<void> signInWithGoogle() async {
    googleRequested = true;
  }
}

void main() {
  late FakeAuth service;
  setUp(() => service = FakeAuth());

  Future<void> openLogin(WidgetTester tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider(service),
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Valida os campos vazios no início de sessão', (tester) async {
    await openLogin(tester);
    await tester.tap(find.text('Entrar'));
    await tester.pump();
    expect(find.text('Indica um email válido.'), findsOneWidget);
    expect(find.text('Usa pelo menos seis caracteres.'), findsOneWidget);
  });

  testWidgets('Recuperação exige apenas um email válido', (tester) async {
    await openLogin(tester);
    final reset = find.text('Esqueci-me da palavra-passe');
    await tester.tap(reset);
    await tester.pumpAndSettle();
    expect(service.resetEmail, isNull);
    await tester.enterText(
      find.byType(TextFormField).first,
      ' estudante@example.org ',
    );
    await tester.tap(reset);
    await tester.pumpAndSettle();
    expect(service.resetEmail, 'estudante@example.org');
    expect(find.textContaining('Se a conta existir'), findsOneWidget);
  });

  testWidgets('Google funciona sem preencher os campos', (tester) async {
    await openLogin(tester);
    final google = find.text('Continuar com Google');
    await tester.ensureVisible(google);
    await tester.tap(google);
    await tester.pumpAndSettle();
    expect(service.googleRequested, isTrue);
  });
}
