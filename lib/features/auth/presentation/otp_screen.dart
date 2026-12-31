import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_result.dart';
import '../../../core/network/providers.dart';
import '../../../core/push/push_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_ui.dart';
import '../data/auth_providers.dart';

/// OTP — code arrives on WhatsApp.
///
/// Stitch "Verify your mobile number": one card with six code boxes, a
/// resend countdown with "Change number", and the verify action. New
/// accounts also give their name (and an optional referral code) here.
class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({
    super.key,
    required this.phone,
    required this.exists,
    this.nameHint,
    this.devCode,
  });

  final String phone;
  final bool exists;
  final String? nameHint;
  final String? devCode;

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
  static const _codeLength = 6;
  static const _resendSeconds = 30;

  final _codeController = TextEditingController();
  final _codeFocus = FocusNode();
  final _nameController = TextEditingController();
  final _referralController = TextEditingController();
  bool _loading = false;
  bool _resending = false;
  String? _error;

  /// Shown under the code boxes and the name field.
  String? _codeError;
  String? _nameError;
  Timer? _timer;
  int _secondsLeft = _resendSeconds;

  @override
  void initState() {
    super.initState();
    if (widget.nameHint != null) {
      _nameController.text = widget.nameHint!;
    }
    if (widget.devCode != null) {
      _codeController.text = widget.devCode!;
    }
    _codeController.addListener(() => setState(() {
          // Typing a new code clears the old message.
          if (_codeController.text.length < _codeLength) _codeError = null;
        }));
    _startCountdown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _codeController.dispose();
    _codeFocus.dispose();
    _nameController.dispose();
    _referralController.dispose();
    super.dispose();
  }

  void _startCountdown() {
    _timer?.cancel();
    setState(() => _secondsLeft = _resendSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (tm) {
      if (!mounted) return;
      if (_secondsLeft <= 1) {
        tm.cancel();
        setState(() => _secondsLeft = 0);
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  Future<void> _resend() async {
    setState(() {
      _resending = true;
      _error = null;
    });
    final r = await ref.read(authRepositoryProvider).sendOtp(phone: widget.phone);
    if (!mounted) return;
    setState(() => _resending = false);
    switch (r) {
      case ApiSuccess():
        showAppSnack(context, 'A new code is on its way to WhatsApp.');
        _startCountdown();
      case ApiFailure(:final error, :final message):
        setState(() => _error = switch (error) {
              'resend_too_soon' =>
                'Please wait a moment before requesting another code.',
              'otp_locked' || 'too_many_requests' =>
                'Too many codes requested. Please try again later.',
              _ => message ?? 'Could not resend the code. Please try again.',
            });
    }
  }

  Future<void> _verify() async {
    final code = _codeController.text.trim();
    final needsName = !widget.exists;
    final name = _nameController.text.trim();

    // Check every field at once so all problems show together.
    final codeError = code.length < 4
        ? 'Enter the 6-digit code from WhatsApp.'
        : null;
    final nameError =
        needsName && name.isEmpty ? 'Please enter your name.' : null;
    if (codeError != null || nameError != null) {
      setState(() {
        _codeError = codeError;
        _nameError = nameError;
        _error = null;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
      _codeError = null;
      _nameError = null;
    });

    final referral = _referralController.text.trim();
    final result = await ref
        .read(authRepositoryProvider)
        .verifyOtp(
          phone: widget.phone,
          code: code,
          name: needsName ? name : null,
          referralCode: needsName && referral.isNotEmpty ? referral : null,
        );

    if (!mounted) return;
    setState(() => _loading = false);

    switch (result) {
      case ApiSuccess(:final value):
        if (value.deletionCancelled) {
          showAppSnack(
            context,
            'Welcome back. Your account won’t be deleted.',
          );
        }
        context.go('/home');
        // A notification tapped while signed out opens now.
        PushService.instance.openPendingIfAny();
        PushService.instance.onSignedIn(ref.read(apiClientProvider));
      case ApiFailure(:final error, :final message):
        setState(() {
          // Wrong or old codes belong under the code boxes.
          if (const {'invalid_code', 'expired', 'no_code_issued'}
              .contains(error)) {
            _codeError = _friendlyError(error, message);
          } else {
            _error = _friendlyError(error, message);
          }
        });
    }
  }

  String _friendlyError(String code, String? message) {
    return switch (code) {
      'invalid_code' => 'That code is incorrect. Check WhatsApp and try again.',
      'expired' => 'Code expired. Request a new one below.',
      'no_code_issued' => 'No code was sent. Request a new one below.',
      'too_many_attempts' => 'Too many attempts. Please wait and try again.',
      'account_disabled' =>
        'This account is closed. Please contact support.',
      'network_error' => message ?? 'Check your internet connection.',
      _ => message ?? 'Could not verify. Please try again.',
    };
  }

  String get _prettyPhone {
    final p = widget.phone;
    return p.length == 10 ? '+91 ${p.substring(0, 5)} ${p.substring(5)}' : '+91 $p';
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final needsName = !widget.exists;

    return Scaffold(
      backgroundColor: t.bg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight - 28),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: t.line),
                        ),
                        child: Material(
                          color: t.card,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => context.canPop()
                                ? context.pop()
                                : context.go('/login'),
                            child: SizedBox(
                              width: 42,
                              height: 42,
                              child: Center(
                                child: AppIcon(
                                  AppGlyph.chevronLeft,
                                  color: t.ink,
                                  size: 22,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const Spacer(),
                    const SizedBox(height: 24),
                    Container(
                      decoration: t.cardDecoration.copyWith(
                        borderRadius: BorderRadius.circular(22),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const AppIconTile(AppGlyph.chat, size: 48),
                          const SizedBox(height: 14),
                          Text('Verify your mobile number', style: text.headlineMedium),
                          const SizedBox(height: 4),
                          Text.rich(
                            TextSpan(
                              text: 'Enter the 6-digit code sent on WhatsApp to ',
                              children: [
                                TextSpan(
                                  text: _prettyPhone,
                                  style: AppText.mono(size: 14, color: t.ink),
                                ),
                              ],
                            ),
                            style: text.bodyMedium?.copyWith(color: t.sub),
                          ),
                          const SizedBox(height: 16),
                          _CodeBoxes(
                            controller: _codeController,
                            focusNode: _codeFocus,
                            length: _codeLength,
                          ),
                          AppFieldError(_codeError),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _secondsLeft > 0
                                    ? Text.rich(
                                        TextSpan(
                                          text: 'Resend code in ',
                                          children: [
                                            TextSpan(
                                              text:
                                                  '00:${_secondsLeft.toString().padLeft(2, '0')}',
                                              style: AppText.mono(
                                                size: 13,
                                                weight: FontWeight.w600,
                                                color: t.ink,
                                              ),
                                            ),
                                          ],
                                        ),
                                        style: text.bodySmall,
                                      )
                                    : _resending
                                        ? Text('Sending…', style: text.bodySmall)
                                        : AppLinkText('Resend code', onTap: _resend),
                              ),
                              AppLinkText(
                                'Change number',
                                onTap: () => context.canPop()
                                    ? context.pop()
                                    : context.go('/login'),
                              ),
                            ],
                          ),
                          if (needsName) ...[
                            const AppFieldLabel('Your name', required: true),
                            TextField(
                              controller: _nameController,
                              textCapitalization: TextCapitalization.words,
                              onChanged: (_) {
                                if (_nameError != null) {
                                  setState(() => _nameError = null);
                                }
                              },
                              decoration: const InputDecoration(
                                hintText: 'As on clinic records',
                              ).withFieldError(context, _nameError),
                            ),
                            AppFieldError(_nameError),
                            // Refer & Earn: new accounts only, never required.
                            const AppFieldLabel('Referral code (optional)'),
                            TextField(
                              controller: _referralController,
                              textCapitalization: TextCapitalization.characters,
                              autocorrect: false,
                              style: AppText.mono(size: 15, color: t.ink),
                              inputFormatters: [
                                FilteringTextInputFormatter.deny(RegExp(r'\s')),
                                _UpperCaseFormatter(),
                                LengthLimitingTextInputFormatter(20),
                              ],
                              decoration: const InputDecoration(
                                hintText: 'From a friend, e.g. ECP-…',
                              ),
                            ),
                          ],
                          if (widget.devCode != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              'Dev mode code prefilled: ${widget.devCode}',
                              style: text.bodySmall,
                            ),
                          ],
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            AppNote(_error!, tone: AppTone.err),
                          ],
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: AppPrimaryButton(
                              label: 'Verify & Continue',
                              trailingGlyph: AppGlyph.checkCircle,
                              busy: _loading,
                              onPressed: _verify,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    const SizedBox(height: 24),
                    Text(
                      'Never share this code with anyone, including clinic staff.',
                      textAlign: TextAlign.center,
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Six single-digit boxes over one hidden text field, so paste, autofill
/// and backspace all behave like a normal input.
class _CodeBoxes extends StatelessWidget {
  const _CodeBoxes({
    required this.controller,
    required this.focusNode,
    required this.length,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final int length;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final code = controller.text;

    return GestureDetector(
      onTap: () => focusNode.requestFocus(),
      behavior: HitTestBehavior.opaque,
      child: Stack(
        children: [
          Row(
            children: [
              for (var i = 0; i < length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 0.9,
                    child: ListenableBuilder(
                      listenable: focusNode,
                      builder: (context, _) {
                        final filled = i < code.length;
                        final active = focusNode.hasFocus &&
                            (i == code.length ||
                                (i == length - 1 && code.length == length));
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 120),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: filled ? t.field : t.card,
                            borderRadius: BorderRadius.circular(AppRadii.md),
                            border: Border.all(
                              color: active || filled ? t.brand : t.fieldLine,
                              width: active ? 2 : 1.2,
                            ),
                          ),
                          child: Text(
                            filled ? code[i] : '',
                            style: TextStyle(
                              fontFamily: kFontBody,
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              color: t.ink,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ],
          ),
          Positioned.fill(
            child: Opacity(
              opacity: 0,
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                autofocus: true,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                showCursor: false,
                enableInteractiveSelection: false,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(length),
                ],
                decoration: const InputDecoration(
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue old,
    TextEditingValue next,
  ) => next.copyWith(text: next.text.toUpperCase());
}
