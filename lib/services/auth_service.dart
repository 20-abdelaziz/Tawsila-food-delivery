import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../app/config.dart';
import '../models/app_user.dart';

/// Owns the signed-in user and their Firestore profile (`users/{uid}`).
class AuthService extends ChangeNotifier {
  AuthService._();
  static final AuthService instance = AuthService._();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  StreamSubscription<User?>? _authSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _profileSub;

  User? _firebaseUser;
  AppUser? _profile;
  bool _ready = false;
  String? _profileError;
  bool _showWelcome = false;

  /// Name details from the signup form, used when the profile document is
  /// created. Only the auth listener creates the profile, so a fast auth event
  /// can no longer race the signup call (which used to fail with
  /// "permission denied" because the second write counted as an update).
  ({String firstName, String lastName, bool newsletter})? _pendingSignup;

  /// True once the first auth state (and profile, if signed in) has loaded.
  bool get ready => _ready;
  User? get firebaseUser => _firebaseUser;
  AppUser? get user => _profile;
  bool get isSignedIn => _firebaseUser != null;
  bool get isAdmin => _profile?.isAdmin ?? false;
  String? get profileError => _profileError;

  /// True right after the user signs in or signs up in this session, so the
  /// app can play the welcome animation once (not on a restored session).
  bool get showWelcome => _showWelcome && isSignedIn;

  void finishWelcome() {
    if (!_showWelcome) return;
    _showWelcome = false;
    notifyListeners();
  }

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) => _db.collection('users').doc(uid);

  void start() {
    _authSub ??= _auth.authStateChanges().listen(_onAuthChanged);
  }

  void _onAuthChanged(User? u) {
    _firebaseUser = u;
    _profileSub?.cancel();
    _profileSub = null;
    _profile = null;
    _profileError = null;
    if (u == null) {
      _ready = true;
      notifyListeners();
      return;
    }
    _profileSub = _userDoc(u.uid).snapshots().listen((snap) async {
      if (!snap.exists) {
        final pending = _pendingSignup;
        final (first, last) = pending != null ? (pending.firstName, pending.lastName) : _splitName(u.displayName);
        try {
          await _createProfile(u, firstName: first, lastName: last, newsletter: pending?.newsletter ?? false);
          _pendingSignup = null;
        } catch (e) {
          _profileError = 'Could not create your profile: $e';
          _profile = AppUser(uid: u.uid, email: u.email ?? '', firstName: first, lastName: last);
          _ready = true;
          notifyListeners();
        }
        return;
      }
      final data = snap.data()!;
      // Repair profiles saved without a name (from the old signup race).
      if (((data['firstName'] ?? '') as String).isEmpty) {
        final (first, last) = _pendingSignup != null
            ? (_pendingSignup!.firstName, _pendingSignup!.lastName)
            : _splitName(u.displayName);
        if (first.isNotEmpty) {
          _pendingSignup = null;
          _userDoc(u.uid).update({'firstName': first, 'lastName': last}).ignore();
        }
      }
      _profile = AppUser.fromMap(u.uid, data);
      _profileError = null;
      _ready = true;
      notifyListeners();
    }, onError: (Object e) {
      _profileError = 'Could not load your profile: $e';
      _profile = AppUser(uid: u.uid, email: u.email ?? '');
      _ready = true;
      notifyListeners();
    });
  }

  static (String, String) _splitName(String? displayName) {
    final parts = (displayName ?? '').trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return ('', '');
    return (parts.first, parts.skip(1).join(' '));
  }

  Future<void> _createProfile(User u, {required String firstName, required String lastName, bool newsletter = false}) {
    final email = (u.email ?? '').toLowerCase();
    return _userDoc(u.uid).set({
      'email': email,
      'firstName': firstName.trim(),
      'lastName': lastName.trim(),
      'phone': '',
      'role': AppConfig.isAdminEmail(email) ? UserRole.admin : UserRole.customer,
      'street': '',
      'area': '',
      'city': '',
      'favorites': <String>[],
      'newsletter': newsletter,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> signIn(String email, String password) async {
    _showWelcome = true;
    try {
      await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
    } catch (_) {
      _showWelcome = false;
      rethrow;
    }
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    bool newsletter = false,
  }) async {
    _showWelcome = true;
    _pendingSignup = (firstName: firstName.trim(), lastName: lastName.trim(), newsletter: newsletter);
    final UserCredential cred;
    try {
      cred = await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
    } catch (_) {
      _showWelcome = false;
      _pendingSignup = null;
      rethrow;
    }
    // The profile document is created by the auth listener from _pendingSignup.
    try {
      await cred.user!.updateDisplayName('$firstName $lastName'.trim());
    } catch (_) {
      // The display name is only a fallback; the profile holds the real name.
    }
  }

  Future<void> sendPasswordReset(String email) => _auth.sendPasswordResetEmail(email: email.trim());

  Future<void> signOut() {
    _showWelcome = false;
    return _auth.signOut();
  }

  Future<void> updateProfile(AppUser updated) async {
    final uid = _firebaseUser?.uid;
    if (uid == null) throw StateError('Not signed in');
    await _userDoc(uid).update(updated.profileMap());
  }

  /// Toggles a menu item in the user's favorites (optimistic UI update).
  Future<void> toggleFavorite(String itemId) async {
    final p = _profile;
    if (p == null) return;
    final isFav = p.favorites.contains(itemId);
    _profile = p.copyWith(
      favorites: isFav ? (List.of(p.favorites)..remove(itemId)) : [...p.favorites, itemId],
    );
    notifyListeners();
    try {
      await _userDoc(p.uid).update({
        'favorites': isFav ? FieldValue.arrayRemove([itemId]) : FieldValue.arrayUnion([itemId]),
      });
    } catch (e) {
      _profile = p; // roll back
      notifyListeners();
      rethrow;
    }
  }

  bool isFavorite(String itemId) => _profile?.favorites.contains(itemId) ?? false;
}

/// Maps Firebase Auth error codes to friendly messages.
String authErrorMessage(Object e) {
  if (e is FirebaseAuthException) {
    switch (e.code) {
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
      case 'INVALID_LOGIN_CREDENTIALS':
        return 'Incorrect email or password.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'email-already-in-use':
        return 'An account already exists with this email.';
      case 'weak-password':
        return 'Password is too weak. Use at least 8 characters with letters and numbers.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'network-request-failed':
        return 'No internet connection. Check your network and try again.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'operation-not-allowed':
        return 'Email/password sign-in is not enabled for this Firebase project.';
      default:
        return e.message ?? 'Authentication failed (${e.code}).';
    }
  }
  if (e is FirebaseException) {
    if (e.code == 'permission-denied') return 'Permission denied by the database security rules.';
    return e.message ?? 'Something went wrong (${e.code}).';
  }
  return 'Something went wrong. Please try again.';
}
