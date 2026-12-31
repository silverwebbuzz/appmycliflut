import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_result.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_ui.dart';
import '../../more/presentation/logout_action.dart';
import '../data/account_repository.dart';

/// Profile & Settings → Delete account (doc 15 §3; required by the stores).
///
/// Shows everything the server says is deleted and kept, sends a WhatsApp
/// code, and closes the account once the code is confirmed.
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() =>
      _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  final _code = TextEditingController();
  final _reason = TextEditingController();

  ApiResult<DeleteInfo>? _info;
  bool _codeSent = false;
  bool _busy = false;
  String? _codeError;
  String? _error;

  /// The server's closing message; set once the account is closed.
  String? _closed;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _code.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final r = await ref.read(accountRepositoryProvider).deleteInfo();
    if (mounted) setState(() => _info = r);
  }

  Future<void> _sendCode() async {
    setState(() {
      _busy = true;
      _error = null;
      _codeError = null;
    });
    final r = await ref.read(accountRepositoryProvider).sendDeleteCode();
    if (!mounted) return;
    setState(() {
      _busy = false;
      switch (r) {
        case ApiSuccess():
          _codeSent = true;
          _code.clear();
        case ApiFailure():
          _error = _message(r);
      }
    });
    if (r is ApiSuccess) showAppSnack(context, 'Code sent on WhatsApp.');
  }

  Future<void> _delete() async {
    final code = _code.text.trim();
    if (code.length != 6) {
      setState(() => _codeError = 'Enter the 6-digit code from WhatsApp.');
      return;
    }
    // Taken now: the account may close after the person has left this screen,
    // and this phone must still be cleared.
    final container = ProviderScope.containerOf(context, listen: false);
    final ok = await confirmAction(
      context,
      title: 'Delete your account?',
      message: 'Your account closes now and you are signed out on every device.',
      confirmLabel: 'Delete account',
    );
    if (!ok || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
      _codeError = null;
    });
    final r = await container
        .read(accountRepositoryProvider)
        .confirmDelete(code: code, reason: _reason.text.trim());
    if (r is ApiSuccess<String>) await clearPhoneAfterDeletion(container);
    if (!mounted) return;
    setState(() {
      _busy = false;
      switch (r) {
        case ApiSuccess(:final value):
          _closed = value;
        case ApiFailure(:final error):
          if (const {'invalid_code', 'expired', 'no_code_issued'}
              .contains(error)) {
            _codeError = _message(r);
          } else {
            _error = _message(r);
          }
      }
    });
  }

  String _message(ApiFailure<Object?> f) => switch (f.error) {
        'invalid_code' => 'That code is incorrect. Check WhatsApp and try again.',
        'expired' ||
        'no_code_issued' => 'This code no longer works. Request a new one.',
        'resend_too_soon' =>
          'Please wait a moment before requesting another code.',
        'otp_locked' => 'Too many codes requested. Please try again later.',
        'not_available' =>
          'Account deletion is not available right now. Please contact support.',
        _ => friendlyMessage(f),
      };

  @override
  Widget build(BuildContext context) {
    final closed = _closed;
    if (closed != null) return _ClosedView(message: closed);

    return AppSubPage(
      title: 'Delete account',
      fallbackRoute: '/more',
      children: switch (_info) {
        null => const [AppLoadingView(count: 3)],
        final ApiFailure<DeleteInfo> f => [
            if (f.error == 'not_available')
              AppNote(_message(f), tone: AppTone.err)
            else
              AppFailureView(
                failure: f,
                signInMessage: 'Sign in to delete your account.',
                onRetry: () {
                  setState(() => _info = null);
                  _load();
                },
              ),
          ],
        ApiSuccess(:final value) => _form(value),
      },
    );
  }

  List<Widget> _form(DeleteInfo info) {
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    return [
      Text(
        'Your account closes as soon as you confirm. You then have '
        '${info.waitDays} days to change your mind: sign in again to keep it. '
        'After that, your data is deleted.',
        style: text.bodyMedium,
      ),
      if (info.warnings.isNotEmpty) ...[
        const SizedBox(height: 14),
        AppNote(info.warnings.join('\n\n')),
      ],
      const AppSectionLabel('What we delete'),
      _Lines(info.deleted),
      const AppSectionLabel('What we must keep'),
      _Lines(info.kept),
      const AppFieldLabel('Why are you leaving? (optional)'),
      TextField(
        controller: _reason,
        maxLength: 500,
        minLines: 1,
        maxLines: 3,
        textCapitalization: TextCapitalization.sentences,
      ),
      if (_codeSent) ...[
        AppFieldLabel('Code sent on WhatsApp to ${info.phone}', required: true),
        TextField(
          key: const Key('delete_code'),
          controller: _code,
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
          style: AppText.mono(size: 18, color: t.ink),
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          onChanged: (_) {
            if (_codeError != null) setState(() => _codeError = null);
          },
          decoration: const InputDecoration(hintText: '6-digit code')
              .withFieldError(context, _codeError),
        ),
        AppFieldError(_codeError),
        const SizedBox(height: 10),
        AppLinkText('Send a new code', onTap: _busy ? () {} : _sendCode),
      ],
      if (_error != null) ...[
        const SizedBox(height: 12),
        AppNote(_error!, tone: AppTone.err),
      ],
      const SizedBox(height: 18),
      FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: t.redSoft,
          foregroundColor: t.red,
        ),
        onPressed: _busy ? null : (_codeSent ? _delete : _sendCode),
        child: Text(
          _busy
              ? 'Please wait…'
              : _codeSent
                  ? 'Delete my account'
                  : 'Send code on WhatsApp',
        ),
      ),
    ];
  }
}

class _Lines extends StatelessWidget {
  const _Lines(this.lines);

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final l in lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('•  ', style: text.bodyMedium),
                  Expanded(child: Text(l, style: text.bodyMedium)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// After closing: the server's message, and only one way on, to Login.
class _ClosedView extends StatelessWidget {
  const _ClosedView({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go('/login');
      },
      child: Scaffold(
        backgroundColor: t.bg,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: AppIconTile(AppGlyph.check, size: 56)),
                  const SizedBox(height: 18),
                  Text(
                    'Your account is closed',
                    textAlign: TextAlign.center,
                    style: text.headlineSmall,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: text.bodyMedium,
                  ),
                  const SizedBox(height: 24),
                  AppPrimaryButton(
                    label: 'Done',
                    onPressed: () => context.go('/login'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
