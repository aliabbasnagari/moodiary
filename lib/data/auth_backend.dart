/// Sign-in backend abstraction — UI never talks to an SDK directly.
///
/// Decision: **Supabase** (Postgres + Auth + Row-Level Security,
/// self-hostable, free tier covers the beta; SQL fits the relational mood
/// data and RLS enforces per-user isolation server-side). Encapsulated here
/// so Firebase stays a drop-in alternative. The SDK wiring lands with the
/// first Supabase project; until then the app runs local-only via
/// [LocalOnlyAuthBackend] (no account required — a Phase-2 invariant).
enum AuthStatus { signedOut, signedIn }

abstract interface class AuthBackend {
  AuthStatus get currentStatus;

  /// Cloud user id, or null when signed out / local-only.
  String? get userId;

  Future<void> sendEmailOtp(String email);

  Future<void> signInWithGoogle();

  /// Required by Apple whenever other third-party sign-in is offered.
  Future<void> signInWithApple();

  Future<void> signOut();

  /// Store requirement: account deletion must wipe cloud data (after an
  /// explicit in-app confirm; local data goes with it).
  Future<void> deleteAccount();
}

/// Local-only mode: no account, nothing to sign into. Sign-in attempts fail
/// loudly so a mis-wired UI surfaces in tests instead of silently doing
/// nothing.
class LocalOnlyAuthBackend implements AuthBackend {
  const LocalOnlyAuthBackend();

  @override
  AuthStatus get currentStatus => AuthStatus.signedOut;

  @override
  String? get userId => null;

  @override
  Future<void> sendEmailOtp(String email) async =>
      throw UnsupportedError('Sign-in requires a cloud backend');

  @override
  Future<void> signInWithGoogle() async =>
      throw UnsupportedError('Sign-in requires a cloud backend');

  @override
  Future<void> signInWithApple() async =>
      throw UnsupportedError('Sign-in requires a cloud backend');

  @override
  Future<void> signOut() async {}

  @override
  Future<void> deleteAccount() async {}
}