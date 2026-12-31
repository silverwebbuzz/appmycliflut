import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/api_config.dart';
import '../../../core/network/api_result.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_ui.dart';
import '../../appointments/data/appointments_repository.dart';
import '../../appointments/domain/appointment.dart';
import '../../doctors/data/doctors_providers.dart';
import '../../doctors/domain/doctor.dart';
import '../../doctors/presentation/widgets/doctor_card.dart';
import '../../health_tips/data/health_tips_repository.dart';
import '../../health_tips/domain/health_tip.dart';
import '../../health_tips/presentation/health_tip_card.dart';
import '../../more/presentation/logout_action.dart';
import '../../profile/data/profile_providers.dart';
import '../../profile/domain/patient_profile.dart';
import '../../shop/data/store_repository.dart';
import '../../shop/domain/store_models.dart';
import '../../shop/presentation/shop_widgets.dart';
import 'dashboard_widgets.dart';

/// Home tab, after the Stitch dashboard: greeting header, search, four
/// quick tiles, the upcoming-appointment hero, popular specialties, featured
/// doctors, health tips and the store.
///
/// Everything shown is real: `home.php` for the next visit, the doctor
/// search for featured doctors, `health_tips.php` and `store.php` for the
/// rest. A section with no data is hidden rather than filled in.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _loading = true;
  String? _error;
  StoreHome? _store;
  HomeSummary? _summary;
  PatientProfile? _profile;
  List<Doctor> _doctors = const [];

  /// Latest Health Tips for the strip; empty (strip hidden) on any failure.
  List<HealthTipCard> _tips = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final homeFuture = ref.read(appointmentsRepositoryProvider).home();
    final tipsFuture = ref.read(healthTipsRepositoryProvider).list();
    final profileFuture = ref.read(profileRepositoryProvider).get();
    final doctorsFuture = ref
        .read(doctorsRepositoryProvider)
        .search(city: ref.read(selectedCityProvider), perPage: 3);
    final result = await ref.read(storeRepositoryProvider).home();
    final home = await homeFuture;
    final tips = await tipsFuture;
    final profile = await profileFuture;
    final doctors = await doctorsFuture;

    if (!mounted) return;
    // Signed out (or test mode) is normal here: the hero just prompts.
    _summary = home is ApiSuccess<HomeSummary> ? home.value : null;
    _tips = tips is ApiSuccess<HealthTipPage>
        ? tips.value.items.take(8).toList()
        : const [];
    if (profile case ApiSuccess(:final value)) _profile = value.profile;
    _doctors = doctors is ApiSuccess<DoctorSearchResult>
        ? doctors.value.items.take(3).toList()
        : const [];
    switch (result) {
      case ApiSuccess(:final value):
        setState(() {
          _store = value;
          _loading = false;
        });
      case ApiFailure(:final message, :final error):
        setState(() {
          _loading = false;
          _error = message ?? error;
        });
    }
  }

  /// The city was changed on the Doctors tab: refresh only the doctors here.
  Future<void> _reloadDoctors(String city) async {
    final r = await ref
        .read(doctorsRepositoryProvider)
        .search(city: city, perPage: 3);
    if (!mounted || city != ref.read(selectedCityProvider)) return;
    if (r case ApiSuccess(:final value)) {
      setState(() => _doctors = value.items.take(3).toList());
    }
  }

  /// The profile checklist behind "Patient Progress" and "See details".
  Future<void> _openProgress() async {
    final profile = _profile;
    if (profile != null) {
      final edit = await showProgressDetails(
        context,
        ProfileProgress.of(profile),
      );
      if (!edit || !mounted) return;
    }
    await context.push(profile == null ? '/more' : '/profile/edit');
    if (!mounted) return;
    // Show what was just added without reloading the whole page.
    final r = await ref.read(profileRepositoryProvider).get();
    if (!mounted) return;
    if (r case ApiSuccess(:final value)) {
      setState(() => _profile = value.profile);
    }
  }

  static String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(selectedCityProvider, (_, city) => _reloadDoctors(city));
    // A new booking changes "Upcoming appointment".
    ref.listen(bookingsChangedProvider, (_, _) => _load());
    final t = AppTokens.of(context);
    final next = _summary?.nextAppointment;
    final firstName =
        _summary?.firstName ??
        (_profile?.name.trim().isNotEmpty == true
            ? _profile!.name.trim().split(' ').first
            : null);

    return DecoratedBox(
      decoration: dashboardBackground(t),
      child: Column(
        children: [
          DashboardHeader(
            greeting: _greeting,
            firstName: firstName,
            profile: _profile,
            hasUpdates: next != null || (_summary?.pendingRequests ?? 0) > 0,
            onLogout: () => confirmAndLogout(context, ref),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
                children: [
                  DashboardSearch(onTap: () => context.go('/doctors')),
                  const SizedBox(height: 8),

                  if (kSkipWhatsAppOtp) ...[
                    const AppNote(
                      'Test mode: phone-only login, so there is no server '
                      'session. The shop and doctor search work; visits, records, '
                      'profile, orders and checkout need a real WhatsApp OTP sign-in.',
                    ),
                    const SizedBox(height: 14),
                  ],

                  DashboardShortcuts(
                    onProgress: _openProgress,
                    onRelate: () => context.push('/more'),
                  ),
                  const SizedBox(height: 8),
                  const DashboardSlides(),

                  DashboardHeading(
                    top: 2,
                    'Upcoming appointment',
                    actionLabel: 'View all',
                    onAction: () => context.go('/appointments'),
                  ),
                  if (next != null)
                    _UpcomingHero(appointment: next)
                  else if (_loading)
                    const AppLoadingView(count: 1)
                  else ...[
                    if ((_summary?.pendingRequests ?? 0) > 0) ...[
                      DashboardPendingRow(count: _summary!.pendingRequests),
                      const SizedBox(height: 6),
                    ],
                    const DashboardNoAppointment(),
                  ],

                  // Admin promo banners (/admin/store/banners), when any.
                  if (_store?.banners.isNotEmpty ?? false) ...[
                    const SizedBox(height: 16),
                    PromoBannerCarousel(banners: _store!.banners),
                  ],

                  if (_profile != null) ...[
                    DashboardHeading(
                      'Your Progress',
                      actionLabel: 'See details',
                      onAction: _openProgress,
                    ),
                    DashboardProgressCard(
                      progress: ProfileProgress.of(_profile!),
                      onTap: _openProgress,
                    ),
                  ],

                  DashboardHeading(
                    'Popular specialties',
                    actionLabel: 'See all',
                    onAction: () => context.go('/doctors'),
                  ),
                  const DashboardSpecialties(),

                  if (_doctors.isNotEmpty) ...[
                    AppSectionLabel(
                      'Featured doctors near you',
                      actionLabel: 'Explore',
                      onAction: () => context.go('/doctors'),
                    ),
                    for (final d in _doctors) _FeaturedDoctorCard(doctor: d),
                  ],

                  // Health Tips strip — only once there are published posts.
                  if (_tips.isNotEmpty) ...[
                    AppSectionLabel(
                      'Health tips',
                      actionLabel: 'See all',
                      onAction: () => context.push('/health-tips'),
                    ),
                    SizedBox(
                      height: 240,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        clipBehavior: Clip.none,
                        itemCount: _tips.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
                        itemBuilder: (_, i) => HealthTipMiniTile(tip: _tips[i]),
                      ),
                    ),
                  ],

                  AppSectionLabel(
                    'Featured products',
                    actionLabel: 'Shop all',
                    onAction: () => context.go('/shop'),
                  ),
                  if (_loading)
                    const AppLoadingView(count: 1)
                  else if (_error != null)
                    _InlineError(message: _error!, onRetry: _load)
                  else if (_store == null ||
                      _store!.featured.isEmpty && _store!.newArrivals.isEmpty)
                    Text(
                      'New products are on their way.',
                      style: Theme.of(context).textTheme.bodySmall,
                    )
                  else ...[
                    if (_store!.featured.isNotEmpty)
                      ProductGrid(products: _store!.featured.take(4).toList()),
                    if (_store!.newArrivals.isNotEmpty) ...[
                      const AppSectionLabel('New arrivals'),
                      ProductStrip(products: _store!.newArrivals),
                    ],
                  ],
                  const SizedBox(height: 14),
                  _StorePromoCard(onTap: () => context.go('/shop')),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The dark gradient hero: the real next visit from `home.php`.
class _UpcomingHero extends StatelessWidget {
  const _UpcomingHero({required this.appointment});

  final Appointment appointment;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final a = appointment;
    final onBrand = t.onBrand;

    return Container(
      decoration: t.heroDecoration(),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: t.accent, width: 2),
                ),
                child: Text(
                  a.initials,
                  style: TextStyle(
                    fontFamily: kFontHeading,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: onBrand,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      a.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: kFontHeading,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: onBrand,
                      ),
                    ),
                    if (a.subtitle != null)
                      Text(
                        a.subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: kFontBody,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: t.accent,
                        ),
                      ),
                  ],
                ),
              ),
              if (a.whenDate != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                  ),
                  child: Text(
                    a.tokenNumber != null
                        ? 'Token ${a.tokenNumber}'
                        : a.statusLabel,
                    style: const TextStyle(
                      fontFamily: kFontBody,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColorsLight.ink,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppRadii.md),
            ),
            child: Row(
              children: [
                AppIcon(AppGlyph.clock, color: onBrand, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    a.whenLabel.isEmpty ? 'Time to be confirmed' : a.whenLabel,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.mono(size: 13, color: onBrand),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: t.accent,
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => a.isLead
                        ? context.go('/appointments')
                        : context.push('/queue?appointment_id=${a.id}'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      child: Text(
                        a.isLead ? 'View' : 'Track token',
                        style: TextStyle(
                          fontFamily: kFontBody,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: t.onMint,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact doctor row for Home ("Dr. Rajesh Kulkarni · ★ 4.8 · ₹500").
class _FeaturedDoctorCard extends StatelessWidget {
  const _FeaturedDoctorCard({required this.doctor});

  final Doctor doctor;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final d = doctor;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        onTap: () => context.push('/doctors/${d.id}'),
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            DoctorPhoto(doctor: d, size: 60),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          d.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: kFontHeading,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: t.ink,
                          ),
                        ),
                      ),
                      if ((d.rating ?? 0) > 0) RatingPill(rating: d.rating!),
                    ],
                  ),
                  if (d.specLabel != null)
                    Text(
                      d.specLabel!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: kFontBody,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: t.sub,
                      ),
                    ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          d.fee == null || d.fee == 0
                              ? d.feeLabel
                              : '${d.feeLabel} consult',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: d.fee == null || d.fee == 0
                              ? Theme.of(
                                  context,
                                ).textTheme.labelMedium?.copyWith(color: t.ink)
                              : AppText.mono(size: 13, color: t.ink),
                        ),
                      ),
                      if (d.nextLabel != null)
                        Flexible(
                          child: Text(
                            d.nextLabel!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: kFontBody,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: t.brand,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StorePromoCard extends StatelessWidget {
  const _StorePromoCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return AppCard(
      onTap: onTap,
      color: t.brandSoft,
      borderColor: t.brand.withValues(alpha: 0.25),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'eClinicPro Health Store',
                  style: TextStyle(
                    fontFamily: kFontHeading,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: t.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Wellness essentials and health devices, delivered home.',
                  style: TextStyle(
                    fontFamily: kFontBody,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: t.sub,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          AppIcon(AppGlyph.pharmacy, color: t.brand, size: 32),
        ],
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        children: [
          const AppIconTile(
            AppGlyph.error,
            tone: AppTone.err,
            size: 40,
            circle: true,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(message, style: Theme.of(context).textTheme.bodySmall),
          ),
          AppSoftButton(label: 'Retry', compact: true, onTap: onRetry),
        ],
      ),
    );
  }
}
