import 'package:firebase_auth/firebase_auth.dart'
    show FirebaseAuthException, User;
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../services/auth_service.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider(AuthService service)
    : _service = service,
      sessions = service.sessions;

  final AuthService _service;
  final Stream<User?> sessions;
  bool _busy = false;
  bool get busy => _busy;

  Future<String?> signIn(String email, String password) =>
      _run(() => _service.signIn(email, password));

  Future<String?> register(String email, String password) =>
      _run(() => _service.register(email, password));

  Future<String?> reset(String email) => _run(() => _service.reset(email));
  Future<String?> google() => _run(_service.signInWithGoogle);
  Future<String?> signOut() => _run(_service.signOut);

  Future<String?> _run(Future<void> Function() action) async {
    if (_busy) return 'Aguarda pela operação em curso.';
    _busy = true;
    notifyListeners();
    try {
      await action();
      return null;
    } on FirebaseAuthException catch (error) {
      return switch (error.code) {
        'network-request-failed' => 'Verifica a ligação à Internet.',
        'too-many-requests' =>
          'Aguarda alguns minutos antes de voltar a tentar.',
        'email-already-in-use' => 'Já existe uma conta com este email.',
        'weak-password' => 'Escolhe uma palavra-passe mais forte.',
        'invalid-email' => 'Indica um email válido.',
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' => 'Confirma o email e a palavra-passe.',
        'account-exists-with-different-credential' =>
          'Entra com o método que usaste ao criar a conta.',
        'operation-not-allowed' => 'Este método de acesso está desativado.',
        _ => 'Não foi possível concluir o pedido. Tenta novamente.',
      };
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) return null;
      return 'Não foi possível iniciar sessão com o Google.';
    } catch (_) {
      return 'Não foi possível concluir o pedido. Tenta novamente.';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
