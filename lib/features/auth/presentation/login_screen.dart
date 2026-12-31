import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/api_config.dart';
import '../../../core/network/api_result.dart';
import '../../../core/network/providers.dart';
import '../../../core/theme/app_assets.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_ui.dart';
import '../data/auth_providers.dart';

/// Login — WhatsApp OTP in production; phone-only when [kSkipWhatsAppOtp].
///
/// Stitch "Welcome back": centred logo and headline over one rounded card
/// holding the mobile field and the OTP action. The reference's Doctor tab
/// and password links are left out: this app signs patients in by OTP only.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _phoneController = TextEditingController();
  bool _loading = false;
  String? _error;

  /// Problem with the number itself, shown under the field.
  String? _phoneError;

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    final phone = _phoneController.text.trim();
    if (phone.length < 10) {
      setState(() {
        _phoneError = phone.isEmpty
            ? 'Please enter your mobile number.'
            : 'Enter all 10 digits of your mobile number.';
        _error = null;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
      _phoneError = null;
    });

    // TEST: phone only — do not call send_otp (avoids WhatsApp spam).
    if (kSkipWhatsAppOtp) {
      await ref.read(sessionStorageProvider).saveTestSession(phone);
      if (!mounted) return;
      setState(() => _loading = false);
      context.go('/home');
      return;
    }

    final result = await ref.read(authRepositoryProvider).sendOtp(phone: phone);

    if (!mounted) return;

    setState(() => _loading = false);

    switch (result) {
      case ApiSuccess(:final value):
        context.push('/otp', extra: {
          'phone': phone,
          'exists': value.exists,
          'nameHint': value.nameHint,
          'devCode': value.devCode,
        });
      case ApiFailure(:final error, :final message):
        setState(() {
          if (error == 'invalid_phone') {
            _phoneError = _friendlyError(error, message);
          } else {
            _error = _friendlyError(error, message);
          }
        });
    }
  }

  void _openLegal(String path) => launchUrl(
        Uri.parse('https://eclinicpro.com/$path'),
        mode: LaunchMode.externalApplication,
      );

  String _friendlyError(String code, String? message) {
    return switch (code) {
      'invalid_phone' => 'That phone number looks invalid.',
      'account_not_found' => 'No account found for this number.',
      'account_exists' => 'An account already exists. Try signing in.',
      'resend_too_soon' => 'Please wait a moment before requesting another code.',
      'otp_locked' => 'Too many attempts. Try again later.',
      'network_error' => message ?? 'Check your internet connection.',
      _ => message ?? 'Could not send code. Please try again.',
    };
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: t.bg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 20),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight - 44),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Image.asset(
                        t.isDark ? AppAssets.logoOnDark : AppAssets.logo,
                        height: 34,
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      'Welcome back',
                      textAlign: TextAlign.center,
                      style: text.displaySmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Sign in to manage consultations, prescriptions, '
                      'orders and your family’s health.',
                      textAlign: TextAlign.center,
                      style: text.bodyLarge?.copyWith(color: t.sub),
                    ),
                    const SizedBox(height: 22),
                    Container(
                      decoration: t.cardDecoration.copyWith(
                        borderRadius: BorderRadius.circular(26),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (kSkipWhatsAppOtp) ...[
                            const AppNote(
                              'TEST MODE: WhatsApp OTP is off. Enter any '
                              '10-digit number to continue.',
                            ),
                            const SizedBox(height: 6),
                          ],
                          const AppFieldLabel('Mobile number', top: 0, required: true),
                          TextField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            autofillHints: const [AutofillHints.telephoneNumber],
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(10),
                            ],
                            onSubmitted: (_) => _continue(),
                            onChanged: (_) {
                              if (_phoneError != null) {
                                setState(() => _phoneError = null);
                              }
                            },
                            style: AppText.mono(size: 16, color: t.ink),
                            decoration: InputDecoration(
                              fillColor: t.card,
                              hintText: '98765 43210',
                              hintStyle: AppText.mono(size: 16, color: t.sub),
                              prefixIcon: Padding(
                                padding: const EdgeInsets.only(left: 14, right: 8),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    AppIcon(AppGlyph.phone, color: t.sub, size: 20),
                                    const SizedBox(width: 10),
                                    Text(
                                      '+91',
                                      style: AppText.mono(size: 16, color: t.ink),
                                    ),
                                  ],
                                ),
                              ),
                            ).withFieldError(context, _phoneError),
                          ),
                          AppFieldError(_phoneError),
                          const SizedBox(height: 8),
                          Text(
                            kSkipWhatsAppOtp
                                ? 'No code is sent in test mode.'
                                : 'We will send a 6-digit verification code '
                                    'to your WhatsApp',
                            style: text.bodySmall,
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            AppNote(_error!, tone: AppTone.err),
                          ],
                          const SizedBox(height: 16),
                          AppPrimaryButton(
                            label: kSkipWhatsAppOtp
                                ? 'Continue (test)'
                                : 'Continue with OTP',
                            trailingGlyph: AppGlyph.arrowForward,
                            busy: _loading,
                            onPressed: _continue,
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    const SizedBox(height: 24),
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: t.brandSoft,
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AppIcon(AppGlyph.healthSafety, color: t.brand, size: 16),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Your health records stay private to you',
                                style: TextStyle(
                                  fontFamily: kFontBody,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: t.brand,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text.rich(
                      TextSpan(
                        text: 'New to eClinicPro? ',
                        children: [
                          TextSpan(
                            text: 'Enter your number to create an account',
                            style: TextStyle(
                              color: t.brand,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      textAlign: TextAlign.center,
                      style: text.bodySmall,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'By continuing, you agree to our',
                      textAlign: TextAlign.center,
                      style: text.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 16,
                      children: [
                        AppLinkText(
                          'Terms of use',
                          onTap: () => _openLegal('terms'),
                        ),
                        AppLinkText(
                          'Privacy policy',
                          onTap: () => _openLegal('privacy-policy'),
                        ),
                      ],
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
