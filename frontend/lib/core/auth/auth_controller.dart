import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../errors/api_exception.dart';
import '../network/dio_client.dart';
import 'auth_repository.dart';
import 'user_profile.dart';

enum AuthStatus { initializing, authenticated, unauthenticated }

class AuthState {
  const AuthState({
    required this.status,
    this.user,
    this.preferences,
    this.error,
    this.infoMessage,
  });

  final AuthStatus status;
  final UserProfile? user;
  final UserPreferences? preferences;
  final ApiFailure? error;
  final String? infoMessage;

  bool get isAuthenticated =>
      status == AuthStatus.authenticated && user != null;
  bool get mustChangePassword => user?.mustChangePassword == true;

  const AuthState.initializing() : this(status: AuthStatus.initializing);

  AuthState copyWith({
    AuthStatus? status,
    UserProfile? user,
    bool clearUser = false,
    UserPreferences? preferences,
    ApiFailure? error,
    bool clearError = false,
    String? infoMessage,
    bool clearInfo = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      preferences: preferences ?? this.preferences,
      error: clearError ? null : (error ?? this.error),
      infoMessage: clearInfo ? null : (infoMessage ?? this.infoMessage),
    );
  }
}

final apiClientProvider = Provider<ScwmsApiClient>((ref) {
  return ScwmsApiClient();
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return RemoteAuthRepository(ref.watch(apiClientProvider));
});

final authControllerProvider = StateNotifierProvider<AuthController, AuthState>(
  (ref) {
    final client = ref.watch(apiClientProvider);
    final controller = AuthController(ref.watch(authRepositoryProvider));
    client.onUnauthorized = controller.handleSessionExpired;
    controller.bootstrap();
    return controller;
  },
);

class AuthController extends StateNotifier<AuthState> {
  AuthController(this._repo) : super(const AuthState.initializing());

  final AuthRepository _repo;

  Future<void> bootstrap() async {
    try {
      final user = await _repo.restoreSession();
      if (user == null) {
        state = const AuthState(status: AuthStatus.unauthenticated);
        return;
      }
      UserPreferences? prefs;
      if (!user.mustChangePassword) {
        try {
          prefs = await _repo.getPreferences();
        } catch (_) {
          // Preferences are optional if MongoDB is temporarily unavailable.
        }
      }
      state = AuthState(
        status: AuthStatus.authenticated,
        user: user,
        preferences: prefs,
      );
    } on ApiFailure catch (e) {
      state = AuthState(status: AuthStatus.unauthenticated, error: e);
    } catch (_) {
      state = const AuthState(status: AuthStatus.unauthenticated);
    }
  }

  Future<bool> login({required String email, required String password}) async {
    state = state.copyWith(clearError: true, clearInfo: true);
    try {
      final user = await _repo.login(email: email, password: password);
      UserPreferences? prefs;
      if (!user.mustChangePassword) {
        try {
          prefs = await _repo.getPreferences();
        } catch (_) {}
      }
      state = AuthState(
        status: AuthStatus.authenticated,
        user: user,
        preferences: prefs,
      );
      return true;
    } on ApiFailure catch (e) {
      state = AuthState(status: AuthStatus.unauthenticated, error: e);
      return false;
    }
  }

  Future<void> logout({String? infoMessage}) async {
    try {
      await _repo.logout();
    } catch (_) {
      // Clear local state regardless of server logout errors.
    }
    state = AuthState(
      status: AuthStatus.unauthenticated,
      infoMessage: infoMessage,
    );
  }

  Future<UserProfile> updateProfile({String? fullName, String? email}) async {
    final updated = await _repo.updateProfile(fullName: fullName, email: email);
    state = state.copyWith(user: updated, clearError: true);
    return updated;
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _repo.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
    // Backend invalidates the session; user must sign in again.
    state = const AuthState(
      status: AuthStatus.unauthenticated,
      infoMessage: 'Password updated successfully. Please sign in again.',
    );
  }

  Future<UserPreferences> refreshPreferences() async {
    final prefs = await _repo.getPreferences();
    state = state.copyWith(preferences: prefs, clearError: true);
    return prefs;
  }

  Future<UserPreferences> savePreferences(UserPreferences prefs) async {
    final saved = await _repo.savePreferences(prefs);
    state = state.copyWith(preferences: saved, clearError: true);
    return saved;
  }

  void handleSessionExpired() {
    state = const AuthState(
      status: AuthStatus.unauthenticated,
      infoMessage: 'Your session expired. Please sign in again.',
    );
  }
}
