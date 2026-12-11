import '../l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import '../models/place_review.dart';
import '../pages/account_view.dart';
import '../services/account_service.dart';
import '../services/review_repository.dart';
import '../services/review_moderation.dart';
import '../theme/text_styles.dart';

class ReviewsPanel extends StatefulWidget {
  const ReviewsPanel({super.key, required this.placeId, this.repository});
  final String placeId;
  final ReviewRepository? repository;
  @override
  State<ReviewsPanel> createState() => _ReviewsPanelState();
}

class _ReviewsPanelState extends State<ReviewsPanel> {
  late final ReviewRepository _repository;
  final _text = TextEditingController();
  final _editorKey = GlobalKey();
  Stream<List<PlaceReview>>? _reviews;
  Stream<Set<String>>? _blocked;
  Future<ReviewSummary>? _summary;
  int _rating = 5;
  bool _busy = false;
  String? _editingReviewId;
  String? _error, _accountId;
  bool get _turkish => AppLocalizations.of(context).isTurkish;
  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? ReviewRepository();
    AccountService.changes.addListener(_accountChanged);
    _connect();
  }

  void _connect() {
    _accountId = AccountService.user?.uid;
    if (_repository.available) {
      _reviews = _repository.watch(widget.placeId);
      _blocked = _repository.blockedUsers();
      _summary = _repository.summary(widget.placeId);
    }
  }

  void _accountChanged() {
    if (!mounted) return;
    setState(() {
      if (_accountId != AccountService.user?.uid) {
        _text.clear();
        _error = null;
        _editingReviewId = null;
        _connect();
      }
    });
  }

  @override
  void dispose() {
    AccountService.changes.removeListener(_accountChanged);
    _text.dispose();
    super.dispose();
  }

  void _message(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));
  Future<void> _submit() async {
    if (_busy) return;
    final issue = ReviewModeration.check(_text.text);
    if (issue != null) {
      setState(
        () => _error = ReviewModeration.message(issue, turkish: _turkish),
      );
      return;
    }
    if (AccountService.user == null) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const AccountView()),
      );
      if (!mounted || AccountService.user == null) return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final publishingUser = AccountService.user?.uid;
    try {
      final wasEditing = _editingReviewId != null;
      await _repository.submit(widget.placeId, _rating, _text.text);
      if (!mounted || AccountService.user?.uid != publishingUser) return;
      _text.clear();
      setState(() => _editingReviewId = null);
      setState(() => _summary = _repository.summary(widget.placeId));
      _message(
        wasEditing
            ? (_turkish ? 'Yorumunuz güncellendi.' : 'Your review was updated.')
            : (_turkish
                  ? 'Yorumunuz yayınlandı.'
                  : 'Your review has been published.'),
      );
    } on ReviewRejected catch (error) {
      if (mounted) {
        setState(
          () =>
              _error = ReviewModeration.message(error.issue, turkish: _turkish),
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = AccountService.errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _moderate(String action, PlaceReview review) async {
    try {
      if (AccountService.user == null) {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AccountView()),
        );
        if (!mounted || AccountService.user == null) return;
      }
      if (action == 'block') {
        await _repository.block(review.authorId, review.displayName);
        if (mounted) {
          _message(context.t('Reviewer blocked. Their reviews are hidden.'));
        }
      } else if (action == 'delete') {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(_turkish ? 'Yorum silinsin mi?' : 'Delete review?'),
            content: Text(
              _turkish
                  ? 'Bu işlem yorumunuzu ve puanınızı kaldırır.'
                  : 'This removes your review and rating.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(_turkish ? 'Vazgeç' : context.t('Cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(_turkish ? 'Sil' : context.t('Delete')),
              ),
            ],
          ),
        );
        if (confirmed != true || !mounted) return;
        await _repository.delete(widget.placeId);
        if (mounted) {
          if (_editingReviewId == review.authorId) {
            _text.clear();
            setState(() => _editingReviewId = null);
          }
          setState(() => _summary = _repository.summary(widget.placeId));
          _message(
            _turkish ? 'Yorumunuz silindi.' : 'Your review was deleted.',
          );
        }
      } else if (action == 'edit') {
        setState(() {
          _editingReviewId = review.authorId;
          _text.text = review.text;
          _rating = review.rating;
          _error = null;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final editorContext = _editorKey.currentContext;
          if (mounted && editorContext != null) {
            Scrollable.ensureVisible(
              editorContext,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
            );
          }
        });
      } else {
        await _repository.report(widget.placeId, review.authorId, action);
        if (mounted) _message(context.t('Report received. Thank you.'));
      }
    } catch (_) {
      if (mounted) {
        _message(
          context.t('The action could not be completed. Please try again.'),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(context.t('Charge-R community reviews'), style: AppTextStyles.title),
      const SizedBox(height: 8),
      if (!_repository.available)
        Text(context.t('Community reviews are currently unavailable.'))
      else ...[
        FutureBuilder<ReviewSummary>(
          future: _summary,
          builder: (context, snapshot) {
            final result = snapshot.data;
            if (result == null) {
              return Text(
                snapshot.hasError
                    ? context.t('Rating summary could not be loaded.')
                    : context.t('Loading ratings…'),
              );
            }
            return Text(
              result.count == 0
                  ? context.t('No ratings yet.')
                  : context.t('{average} / 5 · {count} rating(s)', {
                      'average': result.average!.toStringAsFixed(1),
                      'count': result.count,
                    }),
            );
          },
        ),
        const SizedBox(height: 8),
        StreamBuilder<Set<String>>(
          stream: _blocked,
          builder: (context, blocked) => StreamBuilder<List<PlaceReview>>(
            stream: _reviews,
            builder: (context, snapshot) {
              if (snapshot.hasError || blocked.hasError) {
                return Text(
                  context.t(
                    'Reviews could not be loaded. Please try again later.',
                  ),
                );
              }
              if (!snapshot.hasData) return const LinearProgressIndicator();
              final reviews = snapshot.data!
                  .where((r) => !(blocked.data ?? {}).contains(r.authorId))
                  .toList();
              if (reviews.isEmpty) {
                return Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(context.t('No visible reviews yet.')),
                );
              }
              return Column(
                children: [
                  for (final review in reviews)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('${review.displayName} · ${review.rating}/5'),
                      subtitle: Text(review.text),
                      isThreeLine: false,
                      trailing: PopupMenuButton<String>(
                        onSelected: (action) => _moderate(action, review),
                        itemBuilder: (_) =>
                            AccountService.user?.uid == review.authorId
                            ? [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text(
                                    _turkish
                                        ? 'Yorumumu düzenle'
                                        : 'Edit my review',
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text(
                                    _turkish
                                        ? 'Yorumumu sil'
                                        : 'Delete my review',
                                  ),
                                ),
                              ]
                            : [
                                PopupMenuItem(
                                  value: 'offensive',
                                  child: Text(
                                    context.t('Report offensive content'),
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'spam',
                                  child: Text(context.t('Report spam')),
                                ),
                                PopupMenuItem(
                                  value: 'block',
                                  child: Text(context.t('Block reviewer')),
                                ),
                              ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        const Divider(),
        Text(
          _editingReviewId == null
              ? (_turkish
                    ? 'Şarj istasyonunu puanla ve yorumunu paylaş.'
                    : 'Rate this charging station and share a review.')
              : (_turkish
                    ? 'Yorumunu düzenliyorsun.'
                    : 'You are editing your review.'),
        ),
        Row(
          children: [
            for (var star = 1; star <= 5; star++)
              Flexible(
                child: IconButton(
                  tooltip: context.t('{count} stars', {'count': star}),
                  onPressed: _busy
                      ? null
                      : () => setState(() => _rating = star),
                  icon: Icon(star <= _rating ? Icons.star : Icons.star_border),
                ),
              ),
          ],
        ),
        TextField(
          key: _editorKey,
          controller: _text,
          maxLength: 1000,
          minLines: 2,
          maxLines: 6,
          decoration: InputDecoration(
            labelText: _turkish
                ? 'Türkçe veya İngilizce yorum'
                : 'Review in Turkish or English',
          ),
        ),
        if (_error != null)
          Text(context.t(_error!), style: AppTextStyles.caption),
        ElevatedButton(
          onPressed: _busy ? null : _submit,
          child: Text(
            _busy
                ? (_turkish ? 'Kaydediliyor…' : context.t('Saving…'))
                : _editingReviewId == null
                ? (_turkish ? 'Yorumu yayınla' : 'Publish review')
                : (_turkish ? 'Değişiklikleri kaydet' : 'Save changes'),
          ),
        ),
        if (_editingReviewId != null)
          TextButton(
            onPressed: _busy
                ? null
                : () => setState(() {
                    _editingReviewId = null;
                    _text.clear();
                    _error = null;
                  }),
            child: Text(_turkish ? 'Düzenlemeyi iptal et' : 'Cancel editing'),
          ),
        TextButton(
          onPressed: () => showCommunityGuidelines(context),
          child: Text(context.t('Review guidelines & support')),
        ),
      ],
    ],
  );
}
