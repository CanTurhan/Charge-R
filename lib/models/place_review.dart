import 'package:cloud_firestore/cloud_firestore.dart';

class PlaceReview {
  const PlaceReview({
    required this.authorId,
    required this.displayName,
    required this.rating,
    required this.text,
    required this.updatedAt,
  });
  final String authorId, displayName, text;
  final int rating;
  final DateTime? updatedAt;
  factory PlaceReview.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final d = document.data()!;
    return PlaceReview(
      authorId: d['authorId'] as String,
      displayName: d['displayName'] as String,
      rating: d['rating'] as int,
      text: d['text'] as String,
      updatedAt: (d['updatedAt'] as Timestamp?)?.toDate(),
    );
  }
}

class ReviewSummary {
  const ReviewSummary(this.count, this.average);
  final int count;
  final double? average;
}
