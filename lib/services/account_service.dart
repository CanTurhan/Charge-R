import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../firebase_options.dart';
import 'service_configuration.dart';
import 'user_preferences.dart';

abstract final class AccountService {
  static bool available = false;
  static final changes = ValueNotifier<int>(0);
  static StreamSubscription<User?>? _subscription;
  static User? get user => available ? FirebaseAuth.instance.currentUser : null;
  static Future<void> initialize() async {
    if (!ServiceConfiguration.backendEnabled &&
        !ServiceConfiguration.useEmulators) {
      available = false;
      return;
    }
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      if (ServiceConfiguration.useEmulators) {
        await FirebaseAuth.instance.useAuthEmulator(
          ServiceConfiguration.firebaseEmulatorHost,
          9099,
        );
        FirebaseFirestore.instance.useFirestoreEmulator(
          ServiceConfiguration.firebaseEmulatorHost,
          8080,
        );
      }
      available = true;
      UserPreferences.setAccountScope(FirebaseAuth.instance.currentUser?.uid);
      await _subscription?.cancel();
      _subscription = FirebaseAuth.instance.idTokenChanges().listen((current) {
        UserPreferences.setAccountScope(current?.uid);
        changes.value++;
      });
    } catch (_) {
      available = false;
      UserPreferences.setAccountScope(null);
    }
  }

  static Future<void> signIn(String email, String password) async {
    if (!available) {
      throw const DataServiceException(
        'Account services are currently unavailable.',
      );
    }
    await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  static Future<void> register(
    String name,
    String email,
    String password,
  ) async {
    if (!available) {
      throw const DataServiceException(
        'Account services are currently unavailable.',
      );
    }
    final result = await FirebaseAuth.instance.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    await result.user!.updateDisplayName(name.trim());
    await result.user!.sendEmailVerification();
    await result.user!.getIdToken(true);
    changes.value++;
  }

  static Future<void> refresh() async {
    await user?.reload();
    await user?.getIdToken(true);
    changes.value++;
  }

  static Future<void> signOut() async {
    await FirebaseAuth.instance.signOut();
  }

  static Future<void> resetPassword(String email) async {
    if (!available) {
      throw const DataServiceException(
        'Account services are currently unavailable.',
      );
    }
    await FirebaseAuth.instance.sendPasswordResetEmail(email: email.trim());
  }

  static Future<void> deleteAccount(String password) async {
    final current = user;
    if (current == null || current.email == null) {
      throw const DataServiceException('Please sign in again.');
    }
    await current.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: current.email!, password: password),
    );
    final db = FirebaseFirestore.instance;
    while (true) {
      final reviews = await db
          .collectionGroup('reviews')
          .where('authorId', isEqualTo: current.uid)
          .where('status', isEqualTo: 'published')
          .limit(100)
          .get();
      if (reviews.docs.isEmpty) break;
      final batch = db.batch();
      for (final d in reviews.docs) {
        batch.delete(d.reference);
      }
      await batch.commit();
    }
    for (final name in ['blocks', 'reports']) {
      final collection = db
          .collection('users')
          .doc(current.uid)
          .collection(name);
      while (true) {
        final page = await collection.limit(100).get();
        if (page.docs.isEmpty) break;
        final batch = db.batch();
        for (final d in page.docs) {
          batch.delete(d.reference);
        }
        await batch.commit();
      }
    }
    await db.collection('users').doc(current.uid).delete();
    await current.delete();
    await UserPreferences.removeAccountProfile(current.uid);
  }

  static String errorMessage(Object error) {
    if (error is DataServiceException) return error.message;
    if (error is FirebaseAuthException) {
      return switch (error.code) {
        'weak-password' => 'Use a stronger password.',
        'invalid-email' => 'Enter a valid email address.',
        'too-many-requests' => 'Too many attempts. Please try later.',
        'network-request-failed' => 'Please check your internet connection.',
        'operation-not-allowed' =>
          'This sign-in method is currently unavailable.',
        _ =>
          'The account action could not be completed. Check your details and try again.',
      };
    }
    return 'The account action could not be completed. Please try again.';
  }
}
