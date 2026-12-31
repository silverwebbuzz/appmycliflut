import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_result.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../core/widgets/app_ui.dart';
import '../data/doctor_location.dart';
import '../data/doctors_providers.dart';
import '../domain/doctor.dart';
import 'city_picker_sheet.dart';
import 'widgets/doctor_card.dart';

/// Specialty filter chips. The ids are the server's own specialty ids
/// (`config.php → specialty_groups`), sent as `doctors.php?action=search&spec=`.
const kDoctorSpecialties = <({String id, String label, AppGlyph glyph})>[
  (id: 'cardio', label: 'Cardiology', glyph: AppGlyph.heartPulse),
  (id: 'gp', label: 'Physician', glyph: AppGlyph.stethoscope),
  (id: 'derma', label: 'Dermatology', glyph: AppGlyph.face),
  (id: 'peds', label: 'Pediatrics', glyph: AppGlyph.child),
  (id: 'gyno', label: 'Gynecology', glyph: AppGlyph.heart),
  (id: 'dental', label: 'Dentist', glyph: AppGlyph.medication),
  (id: 'eye', label: 'Eye care', glyph: AppGlyph.eye),
  (id: 'ent', label: 'ENT', glyph: AppGlyph.healthSafety),
];

/// Result order, as `doctors.php?action=search&sort=`.
enum DoctorSort {
  relevance('Relevance'),
  distance('Nearest first'),
  rating('Top rated');

  const DoctorSort(this.label);
  final String label;
}

/// Filters from the Filters sheet.
class DoctorFilters {
  const DoctorFilters({
    this.sort = DoctorSort.relevance,
    this.minRating = 0,
    this.openToday = false,
  });

  final DoctorSort sort;
  final double minRating;
  final bool openToday;

  /// How many differ from the defaults (badge on the Filters button).
  int get active =>
      (sort != DoctorSort.relevance ? 1 : 0) +
      (minRating > 0 ? 1 : 0) +
      (openToday ? 1 : 0);
}

/// Doctors tab — `doctors.php?action=search`.
///
/// Searches one city: picked by hand, else the device's city (after the
/// patient allowed location), else [kDefaultCity]. Search never waits for a
/// location. See [DoctorLocation].
class DoctorsSearchScreen extends ConsumerStatefulWidget {
  const DoctorsSearchScreen({super.key, this.initialQuery, this.initialSpec});

  final String? initialQuery;

  /// Specialty id from [kDoctorSpecialties] (or any server spec id).
  final String? initialSpec;

  @override
  ConsumerState<DoctorsSearchScreen> createState() =>
      _DoctorsSearchScreenState();
}

class _DoctorsSearchScreenState extends ConsumerState<DoctorsSearchScreen> {
  final _qController = TextEditingController();
  String? _spec;
  DoctorFilters _filters = const DoctorFilters();
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  DoctorSearchResult? _result;
  List<Doctor> _items = const [];
  int? _total;
  int _request = 0;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _qController.text = widget.initialQuery ?? '';
    _spec = widget.initialSpec;
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  /// First search once saved choices are read; then, if the patient lets the
  /// app follow their location, refresh it quietly (no dialog is shown).
  void _start() {
    if (!mounted || _started) return;
    final loc = ref.read(doctorLocationProvider);
    if (!loc.restored) return; // the listener in build calls again
    _started = true;
    _search();
    if (loc.manual == null && loc.promptDone) {
      ref.read(doctorLocationProvider.notifier).useCurrentLocation(ask: false);
    }
  }

  @override
  void didUpdateWidget(DoctorsSearchScreen old) {
    super.didUpdateWidget(old);
    // The tab is kept alive; a new `?spec=`/`?q=` from Home re-filters it.
    if (widget.initialSpec != old.initialSpec ||
        widget.initialQuery != old.initialQuery) {
      // A chip tap on this screen already searched; only its route changed.
      if (widget.initialSpec == _spec && widget.initialQuery == null) return;
      _spec = widget.initialSpec;
      if (widget.initialQuery != null) _qController.text = widget.initialQuery!;
      _search();
    }
  }

  @override
  void dispose() {
    _qController.dispose();
    super.dispose();
  }

  /// Distances and "nearest first" need the device inside the searched city.
  static bool _canUseDistance(DoctorLocation loc) =>
      loc.usingGps && loc.gps!.insideCity;

  Future<void> _search({int page = 1}) async {
    if (!_started) return;
    final request = ++_request;
    final loc = ref.read(doctorLocationProvider);
    final city = loc.searchCity;
    final gps = _canUseDistance(loc) ? loc.gps : null;
    if (gps == null && _filters.sort == DoctorSort.distance) {
      _filters = DoctorFilters(
        minRating: _filters.minRating,
        openToday: _filters.openToday,
      );
    }
    setState(() {
      if (page == 1) {
        _loading = true;
        _loadingMore = false;
      } else {
        _loadingMore = true;
      }
      _error = null;
    });

    final result = await ref
        .read(doctorsRepositoryProvider)
        .search(
          q: _qController.text,
          city: city?.city ?? kDefaultCity,
          state: city?.state,
          spec: _spec,
          lat: gps?.lat,
          lng: gps?.lng,
          sort: _filters.sort.name,
          minRating: _filters.minRating,
          openToday: _filters.openToday,
          page: page,
        );

    // A newer search (another city, specialty or term) has replaced this one.
    if (!mounted || request != _request) return;

    switch (result) {
      case ApiSuccess(:final value):
        setState(() {
          _result = value;
          // The server counts the total on page 1 only.
          if (page == 1) _total = value.total;
          if (page == 1) {
            _items = value.items;
          } else {
            // Never list a doctor twice when ranking shifts between pages.
            final seen = {for (final d in _items) d.id};
            _items = [..._items, ...value.items.where((d) => seen.add(d.id))];
          }
          _loading = false;
          _loadingMore = false;
        });
      case ApiFailure(:final message, :final error):
        setState(() {
          _loading = false;
          _loadingMore = false;
          if (page == 1) {
            _error = message ?? error;
          } else {
            showAppSnack(context, 'Could not load more. Please try again.');
          }
        });
    }
  }

  Future<void> _useCurrentLocation() async {
    final outcome = await ref
        .read(doctorLocationProvider.notifier)
        .useCurrentLocation();
    if (!mounted || outcome == LocateOutcome.found) return;
    final locator = ref.read(deviceLocatorProvider);
    final action = switch (outcome) {
      LocateOutcome.deniedForever => SnackBarAction(
        label: 'Settings',
        onPressed: locator.openAppSettings,
      ),
      LocateOutcome.serviceOff => SnackBarAction(
        label: 'Turn on',
        onPressed: locator.openLocationSettings,
      ),
      _ => null,
    };
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(locateProblemMessage(outcome)), action: action),
      );
  }

  Future<void> _chooseCity() async {
    final pick = await showCityPicker(context);
    if (!mounted || pick == null) return;
    switch (pick) {
      case PickedCity(:final city):
        await ref.read(doctorLocationProvider.notifier).chooseCity(city);
      case PickedCurrentLocation():
        await _useCurrentLocation();
    }
  }

  Future<void> _selectManually() async {
    await ref.read(doctorLocationProvider.notifier).dismissPrompt();
    if (mounted) await _chooseCity();
  }

  Future<void> _openFilters() async {
    final loc = ref.read(doctorLocationProvider);
    final f = await showModalBottomSheet<DoctorFilters>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (_) => _FilterSheet(
        initial: _filters,
        canSortByDistance: _canUseDistance(loc),
      ),
    );
    if (f == null || !mounted) return;
    _filters = f;
    _search();
  }

  @override
  Widget build(BuildContext context) {
    final loc = ref.watch(doctorLocationProvider);
    ref.listen(doctorLocationProvider, (prev, next) {
      if (!_started) {
        _start();
        return;
      }
      if (prev?.searchCity != next.searchCity ||
          prev?.usingGps != next.usingGps ||
          prev?.gps?.lat != next.gps?.lat ||
          prev?.gps?.lng != next.gps?.lng) {
        _search();
      }
    });

    final total = _total;
    final city = loc.searchCity;
    final cityLabel = city?.label ?? kDefaultCity;
    final subtitle = [
      if (total != null) '$total ${total == 1 ? 'doctor' : 'doctors'}',
      if (_filters.active > 0)
        '${_filters.active} ${_filters.active == 1 ? 'filter' : 'filters'}',
    ].join(' • ');
    final gps = loc.gps;

    return RefreshIndicator(
      onRefresh: _search,
      child: AppTabPage(
        title: 'Find Doctors',
        subtitle: subtitle.isEmpty ? null : subtitle,
        actions: [
          AppCircleButton(
            glyph: AppGlyph.tune,
            tooltip: 'Filters',
            onTap: _openFilters,
            badge: _filters.active > 0 ? _CountBadge(_filters.active) : null,
          ),
        ],
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LocationSelector(
              label: cityLabel,
              caption: loc.locating
                  ? 'Finding your location…'
                  : loc.usingGps
                  ? 'Your current location'
                  : loc.manual != null
                  ? 'Selected city'
                  : 'Default city',
              usingGps: loc.usingGps,
              busy: loc.locating,
              onTap: _chooseCity,
            ),
            const SizedBox(height: 10),
            AppSearchBar(
              controller: _qController,
              hint: 'Search doctor, clinic or specialization',
              onSubmitted: (_) => _search(),
            ),
            const SizedBox(height: 12),
            AppChoiceChips<String?>(
              options: [null, ...kDoctorSpecialties.map((s) => s.id)],
              selected: _spec,
              scroll: true,
              labelOf: (id) => id == null
                  ? 'All'
                  : kDoctorSpecialties.firstWhere((s) => s.id == id).label,
              onSelected: (id) {
                // Tapping the active chip clears it back to All.
                setState(() => _spec = id);
                _search();
                // Keep the route in step, so that picking the same specialty on
                // Home again later is seen as a change by didUpdateWidget.
                context.go(id == null ? '/doctors' : '/doctors?spec=$id');
              },
            ),
          ],
        ),
        children: [
          if (loc.showPrompt)
            LocationPromptCard(
              busy: loc.locating,
              onAllow: _useCurrentLocation,
              onManual: _selectManually,
            ),
          if (loc.usingGps && gps != null && !gps.same && gps.nearCity != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AppNote(
                'No doctors are listed in ${gps.nearCity} yet. Showing ${gps.choice.city}, '
                'the nearest city with doctors (${gps.distanceKm?.round() ?? '?'} km).',
                tone: AppTone.info,
              ),
            ),
          if (_loading)
            const AppLoadingView(label: 'Loading doctors…', count: 3)
          else if (_error != null)
            AppPlaceholder(
              icon: AppGlyph.stethoscope,
              tone: AppTone.err,
              title: 'Could not load doctors',
              message: _error!,
              action: AppPrimaryButton(label: 'Try again', onPressed: _search),
            )
          else if (_items.isEmpty)
            AppPlaceholder(
              icon: AppGlyph.stethoscope,
              title: 'No doctors found in ${city?.city ?? kDefaultCity}',
              message: _filters.active > 0
                  ? 'Try fewer filters, another specialty or search term, or a different city.'
                  : 'Try another specialty or search term, or choose a different city.',
              action: AppPrimaryButton(
                label: 'Change city',
                onPressed: _chooseCity,
              ),
              secondary: _filters.active > 0
                  ? AppSoftButton(
                      label: 'Clear filters',
                      onTap: () {
                        _filters = const DoctorFilters();
                        _search();
                      },
                    )
                  : null,
            )
          else ...[
            for (final d in _items) DoctorCard(doctor: d),
            if (_result?.hasMore ?? false)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: AppSoftButton(
                  label: 'Load more doctors',
                  busy: _loadingMore,
                  onTap: () => _search(page: (_result?.page ?? 1) + 1),
                ),
              ),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// "📍 Ahmedabad, Gujarat ▾" at the top of Find Doctors; opens the city picker.
class LocationSelector extends StatelessWidget {
  const LocationSelector({
    super.key,
    required this.label,
    required this.caption,
    required this.onTap,
    this.usingGps = false,
    this.busy = false,
  });

  final String label;
  final String caption;
  final VoidCallback onTap;
  final bool usingGps;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      label: 'Location: $label. $caption. Change city',
      excludeSemantics: true,
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        onTap: onTap,
        child: Row(
          children: [
            if (busy)
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: t.brand,
                ),
              )
            else
              AppIcon(
                usingGps ? AppGlyph.myLocation : AppGlyph.pin,
                color: t.brand,
                size: 22,
              ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(caption, style: text.labelSmall?.copyWith(color: t.sub)),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: t.ink,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text('Change', style: text.labelLarge?.copyWith(color: t.brand)),
            AppIcon(AppGlyph.expand, color: t.brand, size: 20),
          ],
        ),
      ),
    );
  }
}

/// Asked once, before any system location dialog.
class LocationPromptCard extends StatelessWidget {
  const LocationPromptCard({
    super.key,
    required this.onAllow,
    required this.onManual,
    this.busy = false,
  });

  final VoidCallback onAllow;
  final VoidCallback onManual;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        borderColor: t.brand.withValues(alpha: 0.35),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: t.brandSoft,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: AppIcon(AppGlyph.myLocation, color: t.brand, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Find doctors near you',
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Allow location access to discover doctors and clinics near your location.',
              style: text.bodyMedium?.copyWith(color: t.sub),
            ),
            const SizedBox(height: 14),
            AppPrimaryButton(
              label: 'Allow Location',
              busy: busy,
              onPressed: busy ? null : onAllow,
            ),
            const SizedBox(height: 10),
            AppSoftButton(
              label: 'Select City Manually',
              onTap: busy ? null : onManual,
            ),
          ],
        ),
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge(this.count);

  final int count;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Container(
      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: t.brand,
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.center,
      child: Text(
        '$count',
        style: TextStyle(
          color: t.onBrand,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Sort, rating and "Open today". Pops the new filters, or null when closed.
class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.initial, required this.canSortByDistance});

  final DoctorFilters initial;
  final bool canSortByDistance;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late DoctorSort _sort = widget.initial.sort;
  late double _rating = widget.initial.minRating;
  late bool _openToday = widget.initial.openToday;

  static const _ratings = [0.0, 3.5, 4.0, 4.5];

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final sorts = [
      DoctorSort.relevance,
      if (widget.canSortByDistance) DoctorSort.distance,
      DoctorSort.rating,
    ];
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Filters', style: text.headlineSmall),
            const AppSectionLabel('Sort by'),
            AppChoiceChips<DoctorSort>(
              options: sorts,
              selected: _sort,
              labelOf: (s) => s.label,
              onSelected: (s) =>
                  setState(() => _sort = s ?? DoctorSort.relevance),
            ),
            if (!widget.canSortByDistance) ...[
              const SizedBox(height: 8),
              Text(
                '"Nearest first" is offered when showing doctors at your current location.',
                style: text.bodySmall?.copyWith(color: t.sub),
              ),
            ],
            const AppSectionLabel('Rating'),
            AppChoiceChips<double>(
              options: _ratings,
              selected: _rating,
              labelOf: (r) => r == 0
                  ? 'Any'
                  : '${r == r.roundToDouble() ? r.toStringAsFixed(0) : r}+',
              onSelected: (r) => setState(() => _rating = r ?? 0),
            ),
            const AppSectionLabel('Availability'),
            AppChoiceChips<bool>(
              options: const [false, true],
              selected: _openToday,
              labelOf: (o) => o ? 'Open today' : 'Any day',
              onSelected: (o) => setState(() => _openToday = o ?? false),
            ),
            const SizedBox(height: 20),
            AppPrimaryButton(
              label: 'Show doctors',
              onPressed: () => Navigator.of(context).pop(
                DoctorFilters(
                  sort: _sort,
                  minRating: _rating,
                  openToday: _openToday,
                ),
              ),
            ),
            const SizedBox(height: 10),
            AppSoftButton(
              label: 'Reset filters',
              onTap: () => Navigator.of(context).pop(const DoctorFilters()),
            ),
          ],
        ),
      ),
    );
  }
}
