import '../l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/account_service.dart';
import '../services/review_moderation.dart';
import '../services/review_repository.dart';
import '../theme/text_styles.dart';

class AccountPanel extends StatefulWidget {
  const AccountPanel({super.key});
  @override
  State<AccountPanel> createState() => _AccountPanelState();
}

class _AccountPanelState extends State<AccountPanel> {
  bool _busy = false;
  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  Future<void> _action(
    Future<void> Function() action, {
    String? success,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted && success != null) _message(success);
    } catch (error) {
      if (mounted) _message(context.t(AccountService.errorMessage(error)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final password = TextEditingController();
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(context.t('Delete account?')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.t(
                'Your saved cloud vehicle, reviews and account will be deleted. Enter your password to confirm.',
              ),
            ),
            TextField(
              controller: password,
              obscureText: true,
              decoration: InputDecoration(labelText: context.t('Password')),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(context.t('Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(context.t('Delete account')),
          ),
        ],
      ),
    );
    final value = password.text;
    password.dispose();
    if (accepted == true && mounted) {
      await _action(
        () => AccountService.deleteAccount(value),
        success: context.t('Account deleted.'),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: AccountService.changes,
    builder: (context, _, child) {
      final user = AccountService.user;
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(context.t('Account'), style: AppTextStyles.title),
              const SizedBox(height: 8),
              if (user == null) ...[
                Text(
                  context.t(
                    'Sign in to save your vehicle privately across devices and post reviews.',
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: _busy
                      ? null
                      : () async {
                          final registered = await Navigator.push<bool>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const AccountView(),
                            ),
                          );
                          if (registered == true && context.mounted) {
                            _message(
                              context.t(
                                'Check your email to verify your account before posting reviews.',
                              ),
                            );
                          }
                        },
                  child: Text(context.t('Sign in / Create account')),
                ),
              ] else ...[
                Text(user.displayName ?? context.t('Your account')),
                Text(user.email ?? ''),
                if (!user.emailVerified) ...[
                  Text(
                    context.t('Verify your email before publishing a review.'),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => _action(
                            () => user.sendEmailVerification(),
                            success: context.t('Verification email sent.'),
                          ),
                    child: Text(context.t('Resend verification email')),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => _action(AccountService.refresh),
                    child: Text(context.t('I have verified my email')),
                  ),
                ],
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const BlockedReviewersView(),
                          ),
                        ),
                  child: Text(context.t('Blocked reviewers')),
                ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => _action(AccountService.signOut),
                  child: Text(context.t('Sign out')),
                ),
                TextButton(
                  onPressed: _busy ? null : _delete,
                  child: Text(context.t('Delete account')),
                ),
              ],
              if (_busy) const LinearProgressIndicator(),
              TextButton(
                onPressed: () => showCommunityGuidelines(context),
                child: Text(context.t('Review guidelines & support')),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class AccountView extends StatefulWidget {
  const AccountView({super.key});
  @override
  State<AccountView> createState() => _AccountViewState();
}

class _AccountViewState extends State<AccountView> {
  final _name = TextEditingController(),
      _email = TextEditingController(),
      _password = TextEditingController();
  bool _register = false, _busy = false, _agreed = false;
  String? _error;
  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (_register &&
        (_name.text.trim().length < 2 ||
            ReviewModeration.check(_name.text.trim(), maximum: 36) != null)) {
      setState(
        () => _error = 'Choose a respectful display name of 2–36 characters.',
      );
      return;
    }
    if (_register && (!_agreed || _password.text.length < 8)) {
      setState(
        () => _error =
            'Use at least 8 password characters and accept the review guidelines.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_register) {
        await AccountService.register(_name.text, _email.text, _password.text);
      } else {
        await AccountService.signIn(_email.text, _password.text);
      }
      if (mounted) Navigator.pop(context, _register);
    } catch (error) {
      if (mounted) setState(() => _error = AccountService.errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    if (_email.text.trim().isEmpty) {
      setState(() => _error = 'Enter your email address first.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AccountService.resetPassword(_email.text);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.t(
                'If the account is eligible, a password reset email will arrive.',
              ),
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = AccountService.errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        _register ? context.t('Create account') : context.t('Sign in'),
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_register)
          TextField(
            controller: _name,
            maxLength: 36,
            decoration: InputDecoration(labelText: context.t('Display name')),
          ),
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          autofillHints: const [AutofillHints.email],
          decoration: InputDecoration(labelText: context.t('Email')),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _password,
          obscureText: true,
          decoration: InputDecoration(labelText: context.t('Password')),
        ),
        if (_register)
          CheckboxListTile(
            value: _agreed,
            onChanged: _busy
                ? null
                : (v) => setState(() => _agreed = v == true),
            title: Text(
              context.t(
                'I agree to the review guidelines and respectful participation.',
              ),
            ),
          ),
        TextButton(
          onPressed: () => showCommunityGuidelines(context),
          child: Text(context.t('Read review guidelines')),
        ),
        if (_register)
          Text(
            context.t(
              'Your vehicle profile is private to your account. Your display name, reviews and ratings are public. Location searches are sent to the map providers.',
            ),
          ),
        if (_error != null)
          Text(context.t(_error!), style: AppTextStyles.caption),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const CircularProgressIndicator()
              : Text(
                  _register
                      ? context.t('Create account')
                      : context.t('Sign in'),
                ),
        ),
        TextButton(
          onPressed: _busy
              ? null
              : () => setState(() {
                  _register = !_register;
                  _error = null;
                }),
          child: Text(
            _register
                ? context.t('Already have an account? Sign in')
                : context.t('Create an account'),
          ),
        ),
        if (!_register)
          TextButton(
            onPressed: _busy ? null : _reset,
            child: Text(context.t('Forgot password?')),
          ),
      ],
    ),
  );
}

Future<void> showCommunityGuidelines(BuildContext context) => showDialog<void>(
  context: context,
  builder: (dialog) => AlertDialog(
    title: Text(context.t('Review guidelines')),
    content: SingleChildScrollView(
      child: Text(
        context.t(
          'Share your own experience with the place. Respectful negative feedback is welcome. Profanity, personal insults, harassment, threats, private personal information and spam are not allowed. Turkish and English reviews are screened before publication. Filtering has limits: report inappropriate reviews and block their authors. Reports are reviewed by the operator. You can edit or delete your own review. Ratings reflect Charge-R community reviews, not a provider rating. Support: can.turhan.web@gmail.com.',
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () =>
            launchUrl(Uri(scheme: 'mailto', path: 'can.turhan.web@gmail.com')),
        child: Text(context.t('Contact support')),
      ),
      TextButton(
        onPressed: () => Navigator.pop(dialog),
        child: Text(context.t('Close')),
      ),
    ],
  ),
);

class BlockedReviewersView extends StatelessWidget {
  const BlockedReviewersView({super.key});
  @override
  Widget build(BuildContext context) {
    final repository = ReviewRepository();
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Blocked reviewers'))),
      body: StreamBuilder<Map<String, String>>(
        stream: repository.blockedProfiles(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text(context.t('Blocked reviewers could not be loaded.')),
            );
          }
          final blocked = snapshot.data;
          if (blocked == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (blocked.isEmpty) {
            return Center(child: Text(context.t('No blocked reviewers.')));
          }
          return ListView(
            children: [
              for (final entry in blocked.entries)
                ListTile(
                  title: Text(entry.value),
                  trailing: TextButton(
                    onPressed: () async {
                      try {
                        await repository.unblock(entry.key);
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                context.t(
                                  'Could not unblock the reviewer. Please try again.',
                                ),
                              ),
                            ),
                          );
                        }
                      }
                    },
                    child: Text(context.t('Unblock')),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
