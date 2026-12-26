import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:rupee_rise/app/config.dart';
import 'package:rupee_rise/model/auth_state.dart';

/// Abstraction over authentication so controllers and screens are unit- and
/// widget-testable without live Firebase credentials.
abstract interface class AuthRepository {
  AuthUser? get currentUser;
  Stream<AuthUser?> authStateChanges();
  Future<AuthUser?> signInWithGoogle();
  Future<void> signOut();
}

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({
    FirebaseAuth? firebaseAuth,
    GoogleSignIn? googleSignIn,
  }) : _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance,
       _googleSignIn = googleSignIn ?? GoogleSignIn();

  final FirebaseAuth _firebaseAuth;
  final GoogleSignIn _googleSignIn;

  @override
  AuthUser? get currentUser => _mapUser(_firebaseAuth.currentUser);

  @override
  Stream<AuthUser?> authStateChanges() {
    return _firebaseAuth.authStateChanges().map(_mapUser);
  }

  @override
  Future<AuthUser?> signInWithGoogle() async {
    try {
      final account = await _googleSignIn.signIn();
      if (account == null) {
        return null;
      }

      final googleAuth = await account.authentication;
      final idToken = googleAuth.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const AuthException(AuthFailure.unavailable);
      }

      final credential = GoogleAuthProvider.credential(
        idToken: idToken,
        accessToken: googleAuth.accessToken,
      );
      final userCredential = await _firebaseAuth.signInWithCredential(
        credential,
      );
      return _mapUser(userCredential.user);
    } on AuthException {
      rethrow;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'network-request-failed') {
        throw const AuthException(AuthFailure.offline);
      }
      throw const AuthException(AuthFailure.unavailable);
    } catch (_) {
      throw const AuthException(AuthFailure.unavailable);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
    } catch (_) {
      // Proceed to Firebase sign-out even if Google client session was already cleared.
    }
    await _firebaseAuth.signOut();
  }

  static AuthUser? _mapUser(User? user) {
    if (user == null) {
      return null;
    }
    final rawName = (user.displayName ?? '').trim();
    final sanitized = rawName.isEmpty
        ? 'Member'
        : rawName.length > AppConfig.maxDisplayNameLength
        ? rawName.substring(0, AppConfig.maxDisplayNameLength).trim()
        : rawName;
    return AuthUser(uid: user.uid, displayName: sanitized);
  }
}
