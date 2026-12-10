import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:charge_r/components/reviews_panel.dart';
import 'package:charge_r/models/place_review.dart';
import 'package:charge_r/services/review_repository.dart';
import 'package:charge_r/services/review_moderation.dart';

class PreviewReviews extends ReviewRepository {
  var submissions = 0;
  @override
  bool get available => true;
  @override
  Stream<List<PlaceReview>> watch(String placeId) => Stream.value([
    const PlaceReview(
      authorId: 'visible',
      displayName: 'Visible reviewer',
      rating: 4,
      text: 'Good coffee.',
      updatedAt: null,
    ),
    const PlaceReview(
      authorId: 'blocked',
      displayName: 'Blocked reviewer',
      rating: 3,
      text: 'A hidden review.',
      updatedAt: null,
    ),
  ]);
  @override
  Stream<Set<String>> blockedUsers() => Stream.value({'blocked'});
  @override
  Future<ReviewSummary> summary(String placeId) async =>
      const ReviewSummary(2, 3.5);
  @override
  Future<void> submit(String placeId, int rating, String text) async {
    submissions++;
  }
}

void main() {
  testWidgets(
    'Turkish profanity shows the requested warning without publishing',
    (tester) async {
      tester.platformDispatcher.localeTestValue = const Locale('tr');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);
      final repository = PreviewReviews();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ReviewsPanel(placeId: 'ocm_1', repository: repository),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Sen aptalsın.');
      await tester.ensureVisible(find.text('Yorumu yayınla'));
      await tester.tap(find.text('Yorumu yayınla'));
      await tester.pumpAndSettle();
      expect(find.text(ReviewModeration.rejectionMessageTr), findsOneWidget);
      expect(repository.submissions, 0);
      expect(find.text('Your review has been published.'), findsNothing);
    },
  );
  testWidgets(
    'blocked reviewers are hidden while the community rating remains labelled',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ReviewsPanel(
                placeId: 'ocm_1',
                repository: PreviewReviews(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Good coffee.'), findsOneWidget);
      expect(find.text('A hidden review.'), findsNothing);
      expect(find.text('3.5 / 5 · 2 rating(s)'), findsOneWidget);
    },
  );
}
