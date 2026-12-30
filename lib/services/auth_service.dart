import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  final _auth = FirebaseAuth.instance;
  final _google = GoogleSignIn.instance;
  Future<void>? _initialization;

  Stream<User?> get sessions => _auth.userChanges();

  Future<void> signIn(String email, String password) async {
    await _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  Future<void> register(String email, String password) async {
    await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  Future<void> reset(String email) =>
      _auth.sendPasswordResetEmail(email: email);

  Future<void> signInWithGoogle() async {
    await (_initialization ??= _google.initialize());
    final account = await _google.authenticate();
    final token = account.authentication.idToken;
    if (token == null) throw StateError('Google ID token unavailable');
    await _auth.signInWithCredential(
      GoogleAuthProvider.credential(idToken: token),
    );
  }

  Future<void> signOut() async {
    await _auth.signOut();
    if (_initialization != null) {
      try {
        await _google.signOut();
      } catch (_) {
        // Firebase has already closed the session.
      }
    }
  }
}
