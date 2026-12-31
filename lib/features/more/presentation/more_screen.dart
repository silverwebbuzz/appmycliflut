import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/api_result.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_mode_provider.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_ui.dart';
import '../../app_update/data/app_update_repository.dart';
import '../../family/data/family_providers.dart';
import '../../family/data/family_repository.dart';
import '../../profile/data/profile_providers.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/presentation/profile_avatar.dart';
import '../../shop/data/points_providers.dart';
import 'logout_action.dart';
import 'push_settings_section.dart';

/// Profile & Settings: profile, alerts, family, shortcuts, appearance, legal
/// and sign-out. Opened from the Home avatar and the My Health gear.
///
/// Profile and family come from `profile.php` / `family.php`. Signed out (or
/// in test mode) the cards fall back to a sign-in prompt; the settings and
/// legal links still work.
class MoreScreen extends ConsumerStatefulWidget {
  const MoreScreen({super.key});

  @override
  ConsumerState<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends ConsumerState<MoreScreen> {
  ApiResult<ProfileResult>? _profile;
  ApiResult<FamilyListResult>? _family;

  /// Switch value while a save is in flight (optimistic); null otherwise.
  bool? _waPending;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final profileFuture = ref.read(profileRepositoryProvider).get();
    final family = await ref.read(familyRepositoryProvider).list();
    final profile = await profileFuture;
    if (!mounted) return;
    // Points can change between visits (delivery, expiry).
    ref.invalidate(pointsSummaryProvider);
    setState(() {
      _profile = profile;
      _family = family;
    });
  }

  Future<void> _push(String location) async {
    await context.push(location);
    // Edits happen on the pushed screen; refresh on return.
    if (mounted) _load();
  }

  /// Off stops every WhatsApp message to the login number (reminders,
  /// booking and order updates); the OTP still arrives.
  Future<void> _setWhatsApp(bool on) async {
    setState(() => _waPending = on);
    final r = await ref
        .read(profileRepositoryProvider)
        .save({ProfileFields.waOptIn: on});
    if (!mounted) return;
    switch (r) {
      case ApiSuccess(:final value):
        setState(() {
          _waPending = null;
          if (_profile case ApiSuccess(value: final old)) {
            _profile = ApiSuccess(ProfileResult(profile: value, options: old.options));
          }
        });
        showAppSnack(
          context,
          on
              ? 'WhatsApp updates are on.'
              : 'WhatsApp updates are off. You will still get login codes.',
        );
      case ApiFailure():
        setState(() => _waPending = null);
        showAppSnack(context, friendlyMessage(r));
    }
  }

  void _openLegal(String path) => launchUrl(
        Uri.parse('https://eclinicpro.com/$path'),
        mode: LaunchMode.externalApplication,
      );

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final mode = ref.watch(themeModeProvider);
    final family = _family;
    final version = switch (ref.watch(appVersionLabelProvider)) {
      AsyncData(:final value) => value,
      _ => null,
    };

    return AppSubPage(
      title: 'Profile & Settings',
      onRefresh: _load,
      children: [
        _ProfileCard(
          result: _profile,
          onEdit: () => _push('/profile/edit'),
        ),
        const SizedBox(height: 18),

        // Alerts + family, as in the reference's first group.
        AppGroup(
          children: [
            if (_profile case ApiSuccess(:final value))
              AppGroupRow(
                glyph: AppGlyph.alerts,
                label: 'Appointment & order alerts',
                sub: 'WhatsApp reminders and updates',
                trailing: Switch.adaptive(
                  value: _waPending ?? value.profile.waOptIn,
                  onChanged: _waPending == null ? _setWhatsApp : null,
                ),
              ),
            if (family is ApiSuccess<FamilyListResult>) ...[
              for (final m in family.value.members.where((m) => !m.isSelf))
                AppGroupRow(
                  label: m.name,
                  sub: m.subtitle,
                  leading: AppInitialsTile(
                    text: m.initials ?? m.name[0],
                    size: 34,
                    tone: AppTone.warn,
                    circle: true,
                  ),
                  onTap: () => _push('/family/${m.id}'),
                ),
              if (family.value.canAdd)
                AppGroupRow(
                  glyph: AppGlyph.people,
                  label: 'Add family member',
                  sub: '${family.value.members.where((m) => !m.isSelf).length}'
                      ' of ${family.value.maxMembers} added',
                  last: true,
                  onTap: () => _push('/family/new'),
                )
              else
                AppGroupRow(
                  glyph: AppGlyph.people,
                  label: 'Family Members',
                  sub: 'Family is full (${family.value.maxMembers} max)',
                  last: true,
                ),
            ] else
              AppGroupRow(
                glyph: AppGlyph.people,
                label: 'Family Members',
                sub: 'Sign in to manage family profiles',
                last: true,
              ),
          ],
        ),

        const PushSettingsSection(),

        const AppSectionLabel('Health'),
        AppGroup(
          children: [
            AppGroupRow(
              glyph: AppGlyph.calendar,
              label: 'My visits',
              onTap: () => context.go('/appointments'),
            ),
            AppGroupRow(
              glyph: AppGlyph.clock,
              label: 'Live queue',
              onTap: () => context.push('/queue'),
            ),
            AppGroupRow(
              glyph: AppGlyph.bookmark,
              label: 'Saved doctors',
              onTap: () => context.push('/saved-doctors'),
            ),
            AppGroupRow(
              glyph: AppGlyph.spa,
              label: 'Health tips',
              sub: 'Recipes, exercises & everyday habits',
              onTap: () => context.push('/health-tips'),
            ),
            AppGroupRow(
              glyph: AppGlyph.bookmarkFilled,
              label: 'Saved health tips',
              last: true,
              onTap: () => context.push('/health-tips/saved'),
            ),
          ],
        ),

        const AppSectionLabel('Store'),
        AppGroup(
          children: [
            AppGroupRow(
              glyph: AppGlyph.receipt,
              label: 'My orders',
              onTap: () => context.push('/shop/orders'),
            ),
            // Only while the server has points switched on.
            if (ref.watch(pointsEntryVisibleProvider))
              AppGroupRow(
                glyph: AppGlyph.gift,
                label: 'Points & Refer',
                onTap: () => context.push('/shop/points'),
              ),
            AppGroupRow(
              glyph: AppGlyph.heart,
              label: 'Wishlist',
              onTap: () => context.push('/shop/wishlist'),
            ),
            AppGroupRow(
              glyph: AppGlyph.payments,
              label: 'Saved Addresses',
              last: true,
              onTap: () => context.push('/shop/addresses'),
            ),
          ],
        ),
        const SizedBox(height: 18),

        AppGroup(
          children: [
            AppGroupRow(
              glyph: AppGlyph.darkMode,
              label: 'Appearance',
              trailing: _ThemeModePicker(
                value: mode,
                onChanged: (m) => ref.read(themeModeProvider.notifier).set(m),
              ),
            ),
            AppGroupRow(
              glyph: AppGlyph.help,
              label: 'Help & Support',
              onTap: () => context.push('/help'),
            ),
            AppGroupRow(
              glyph: AppGlyph.policy,
              label: 'Privacy policy',
              onTap: () => _openLegal('privacy-policy'),
            ),
            AppGroupRow(
              glyph: AppGlyph.document,
              label: 'Terms of use',
              onTap: () => _openLegal('terms'),
            ),
            AppGroupRow(
              glyph: AppGlyph.receipt,
              label: 'Refund policy',
              onTap: () => _openLegal('refund-policy'),
            ),
            AppGroupRow(
              glyph: AppGlyph.info,
              label: version == null
                  ? 'About eClinicPro'
                  : 'About eClinicPro (v$version)',
              last: true,
              onTap: () => launchUrl(
                Uri.parse('https://eclinicpro.com/'),
                mode: LaunchMode.externalApplication,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        Material(
          color: t.redSoft,
          borderRadius: BorderRadius.circular(AppRadii.md),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadii.md),
            onTap: () => confirmAndLogout(context, ref),
            child: SizedBox(
              height: 50,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AppIcon(AppGlyph.logout, color: t.red, size: 20),
                  const SizedBox(width: 10),
                  Text(
                    'Sign Out of eClinicPro',
                    style: TextStyle(
                      fontFamily: kFontBody,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: t.red,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        // Google Play and the App Store require this to be easy to find.
        if (_profile is ApiSuccess<ProfileResult>) ...[
          const SizedBox(height: 14),
          AppGroup(
            children: [
              AppGroupRow(
                glyph: AppGlyph.trash,
                label: 'Delete account',
                sub: 'Close your account and erase your data',
                danger: true,
                last: true,
                onTap: () => context.push('/account/delete'),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _ProfileCard extends ConsumerWidget {
  const _ProfileCard({required this.result, required this.onEdit});

  final ApiResult<ProfileResult>? result;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final r = result;

    final (Widget avatar, String title, String? phone, String sub, bool canEdit) =
        switch (r) {
      ApiSuccess(:final value) => (
          ProfileAvatar(profile: value.profile),
          value.profile.name.isEmpty ? 'Your profile' : value.profile.name,
          value.profile.phone,
          [
            if ((value.profile.email ?? '').isNotEmpty) value.profile.email!,
            if (value.profile.summary.isNotEmpty) value.profile.summary,
          ].join(' · '),
          true,
        ),
      ApiFailure(:final isLoginRequired) => (
          const ProfileAvatarPlaceholder(),
          'Your profile',
          null,
          isLoginRequired
              ? 'Sign in with WhatsApp to edit your profile'
              : friendlyMessage(r),
          false,
        ),
      null => (const ProfileAvatarPlaceholder(), 'Loading…', null, '', false),
    };

    return AppCard(
      child: Row(
        children: [
          avatar,
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.titleLarge),
                if (phone != null && phone.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    phone,
                    style: AppText.mono(size: 13, color: t.sub),
                  ),
                ],
                if (sub.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(sub, style: text.bodySmall),
                ],
              ],
            ),
          ),
          if (canEdit)
            AppSoftButton(
              label: 'Edit',
              compact: true,
              height: 32,
              onTap: onEdit,
            ),
        ],
      ),
    );
  }
}

/// Three-way appearance control (Auto / Light / Dark).
///
/// A binary switch cannot express "follow the OS", which is the sensible
/// default and what the app starts in. A segmented picker keeps that state
/// reachable.
class _ThemeModePicker extends StatelessWidget {
  const _ThemeModePicker({required this.value, required this.onChanged});

  final ThemeMode value;
  final ValueChanged<ThemeMode> onChanged;

  static const _options = <(ThemeMode, String)>[
    (ThemeMode.system, 'Auto'),
    (ThemeMode.light, 'Light'),
    (ThemeMode.dark, 'Dark'),
  ];

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);

    return Container(
      decoration: BoxDecoration(
        color: t.field,
        borderRadius: BorderRadius.circular(AppRadii.sm),
      ),
      padding: const EdgeInsets.all(3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (mode, label) in _options)
            GestureDetector(
              onTap: () => onChanged(mode),
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                curve: Curves.easeOut,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: mode == value ? t.brand : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontFamily: kFontBody,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: mode == value ? t.onBrand : t.sub,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
