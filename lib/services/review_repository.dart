import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/place_review.dart';
import 'account_service.dart';
import 'moderation_policy.dart';
import 'review_moderation.dart';
import 'service_configuration.dart';

class ReviewRejected implements Exception {
  const ReviewRejected(this.issue);
  final ModerationIssue issue;
}

class ReviewRepository {
  bool get available => AccountService.available;
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> _reviews(String placeId) =>
      _db.collection('places').doc(placeId).collection('reviews');

  Stream<List<PlaceReview>> watch(String placeId) => _reviews(placeId)
      .where('status', isEqualTo: 'published')
      .orderBy('updatedAt', descending: true)
      .limit(50)
      .snapshots(includeMetadataChanges: true)
      .map(
        (s) => s.docs
            .where((d) => !d.metadata.hasPendingWrites)
            .map(PlaceReview.fromDocument)
            .toList(),
      );
  Future<ReviewSummary> summary(String placeId) async {
    final result = await _reviews(placeId)
        .where('status', isEqualTo: 'published')
        .aggregate(count(), average('rating'))
        .get();
    return ReviewSummary(result.count ?? 0, result.getAverage('rating'));
  }

  Future<void> submit(String placeId, int rating, String text) async {
    final issue = ReviewModeration.check(text);
    if (issue != null) throw ReviewRejected(issue);
    if (rating < 1 || rating > 5) throw ArgumentError('Choose 1–5 stars.');
    final user = AccountService.user;
    if (user == null || !user.emailVerified) {
      throw const DataServiceException(
        'Sign in and verify your email before posting a review.',
      );
    }
    final name = user.displayName?.trim() ?? '';
    if (name.length < 2 || ReviewModeration.check(name, maximum: 36) != null) {
      throw const DataServiceException(
        'Use a valid, respectful display name in your account.',
      );
    }
    final ref = _reviews(placeId).doc(user.uid);
    // Never display an optimistic public review. A successful commit means the
    // server rules checked the original text and the authenticated author.
    await _db.runTransaction((transaction) async {
      final previous = await transaction.get(ref);
      transaction.set(ref, {
        'authorId': user.uid,
        'displayName': name,
        'rating': rating,
        'text': text.trim(),
        'status': 'published',
        'moderationVersion': ModerationPolicy.version,
        'createdAt':
            previous.data()?['createdAt'] ?? FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> delete(String placeId) async {
    final uid = AccountService.user?.uid;
    if (uid == null) return;
    await _reviews(placeId).doc(uid).delete();
  }

  Stream<Set<String>> blockedUsers() {
    final uid = AccountService.user?.uid;
    if (uid == null) return Stream.value({});
    return _db
        .collection('users')
        .doc(uid)
        .collection('blocks')
        .snapshots()
        .map((s) => s.docs.map((d) => d.id).toSet());
  }

  Stream<Map<String, String>> blockedProfiles() {
    final uid = AccountService.user?.uid;
    if (uid == null) return Stream.value({});
    return _db
        .collection('users')
        .doc(uid)
        .collection('blocks')
        .snapshots()
        .map(
          (s) => {
            for (final d in s.docs)
              d.id: d.data()['displayName'] as String? ?? 'Blocked reviewer',
          },
        );
  }

  Future<void> block(String authorId, String displayName) async {
    final uid = AccountService.user?.uid;
    if (uid == null) {
      throw const DataServiceException('Please sign in to block a user.');
    }
    final ref = _db
        .collection('users')
        .doc(uid)
        .collection('blocks')
        .doc(authorId);
    if (!(await ref.get()).exists) {
      await ref.set({
        'createdAt': FieldValue.serverTimestamp(),
        'displayName': displayName,
      });
    }
  }

  Future<void> unblock(String authorId) async {
    final uid = AccountService.user?.uid;
    if (uid == null) return;
    await _db
        .collection('users')
        .doc(uid)
        .collection('blocks')
        .doc(authorId)
        .delete();
  }

  Future<void> report(String placeId, String authorId, String reason) async {
    final uid = AccountService.user?.uid;
    if (uid == null) {
      throw const DataServiceException('Please sign in to report a review.');
    }
    final ref = _db
        .collection('users')
        .doc(uid)
        .collection('reports')
        .doc('${placeId}_$authorId');
    if ((await ref.get()).exists) return;
    await ref.set({
      'placeId': placeId,
      'authorId': authorId,
      'reason': reason,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
