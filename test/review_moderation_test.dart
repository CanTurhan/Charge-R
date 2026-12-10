import 'package:flutter_test/flutter_test.dart';
import 'package:charge_r/services/review_moderation.dart';

void main() {
  for (final text in [
    'Çok güzel kahve, çalışanlar nazikti.',
    'Servis yavaştı ve şarj çalışmadı. Tekrar gelmem.',
    'Şık bir mekân, sık sık geliyorum.',
    'Great pictures, a classic stop near Scunthorpe.',
    'A picnic area and lovely coffee.',
    'Charging 80%, €2.50, great coffee 👍',
    'Çay ve café iyi, memnun kaldım.',
  ]) {
    test(
      'allows respectful TR/EN feedback: $text',
      () => expect(ReviewModeration.check(text), isNull),
    );
  }
  for (final text in [
    'Sen aptalsın.',
    'Gerizekâlısınız',
    'İDİOT',
    'you are an idiot',
    'f.u.c.k',
    's a l a k',
    'sh1t',
    'f\u200Buck',
    'i\u0307diot',
    'First line\nYou idiot\nNext line',
    'piçlik yapma',
  ]) {
    test(
      'rejects profanity/insults and evasion: $text',
      () => expect(ReviewModeration.check(text), ModerationIssue.offensive),
    );
  }
  test('validates empty, length and supported languages', () {
    expect(ReviewModeration.check(' \n '), ModerationIssue.empty);
    expect(ReviewModeration.check('x' * 1001), ModerationIssue.tooLong);
    expect(ReviewModeration.check('хорошо'), ModerationIssue.unsupportedText);
  });
  test('provides the requested Turkish warning', () {
    expect(
      ReviewModeration.message(ModerationIssue.offensive, turkish: true),
      'Küfür veya hakaret içeren bir yorum girdiniz. Lütfen yorumunuzu kontrol edip tekrar paylaşın.',
    );
  });
}
