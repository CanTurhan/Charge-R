import 'moderation_policy.dart';

enum ModerationIssue { empty, tooLong, unsupportedText, offensive }

abstract final class ReviewModeration {
  static const rejectionMessageTr =
      'Küfür veya hakaret içeren bir yorum girdiniz. Lütfen yorumunuzu kontrol edip tekrar paylaşın.';
  static const rejectionMessageEn =
      'Your review contains profanity or insulting language. Please check it and try again.';
  static final _blocked = RegExp(
    ModerationPolicy.blockedPattern,
    unicode: true,
  );
  static final _supported = RegExp(r'^[a-z0-9\s\p{P}\p{S}]+$', unicode: true);
  static ModerationIssue? check(String input, {int maximum = 1000}) {
    if (input.trim().isEmpty) return ModerationIssue.empty;
    if (input.length > maximum) return ModerationIssue.tooLong;
    final normalized = ModerationPolicy.normalize(input);
    if (_blocked.hasMatch(normalized)) return ModerationIssue.offensive;
    if (!_supported.hasMatch(normalized)) {
      return ModerationIssue.unsupportedText;
    }
    return null;
  }

  static String message(ModerationIssue issue, {required bool turkish}) =>
      switch (issue) {
        ModerationIssue.offensive =>
          turkish ? rejectionMessageTr : rejectionMessageEn,
        ModerationIssue.empty =>
          turkish ? 'Lütfen bir yorum yazın.' : 'Please write a review.',
        ModerationIssue.tooLong =>
          turkish
              ? 'Yorum en fazla 1000 karakter olabilir.'
              : 'Reviews can contain up to 1000 characters.',
        ModerationIssue.unsupportedText =>
          turkish
              ? 'Lütfen yorumunuzu Türkçe veya İngilizce olarak yazın.'
              : 'Please write your review in Turkish or English.',
      };
}
