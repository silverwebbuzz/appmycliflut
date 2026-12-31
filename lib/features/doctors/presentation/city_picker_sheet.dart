import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_ui.dart';
import '../data/doctor_location.dart';

/// Shown first in the picker, in this order, when listed in the data.
const kPopularCities = [
  'Ahmedabad',
  'Vadodara',
  'Surat',
  'Rajkot',
  'Gandhinagar',
  'Mumbai',
  'Delhi',
  'Pune',
];

/// What the patient chose in the city picker.
sealed class CityPick {
  const CityPick();
}

/// Search this city (the device's own location is kept as it is).
class PickedCity extends CityPick {
  const PickedCity(this.city);
  final CityChoice city;
}

/// "Use my current location".
class PickedCurrentLocation extends CityPick {
  const PickedCurrentLocation();
}

/// Opens the city picker; null when closed without a choice.
Future<CityPick?> showCityPicker(BuildContext context) {
  return showModalBottomSheet<CityPick>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    builder: (_) => const CityPickerSheet(),
  );
}

class CityPickerSheet extends ConsumerStatefulWidget {
  const CityPickerSheet({super.key});

  @override
  ConsumerState<CityPickerSheet> createState() => _CityPickerSheetState();
}

class _CityPickerSheetState extends ConsumerState<CityPickerSheet> {
  final _search = TextEditingController();
  String _query = '';
  String? _state;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _pick(CityChoice c) => Navigator.of(context).pop(PickedCity(c));

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final loc = ref.watch(doctorLocationProvider);
    final cities = ref.watch(doctorCitiesProvider);
    final selected = loc.searchCity;
    final gpsLine = switch (loc.gps) {
      null => 'Find doctors near you',
      final g when loc.usingGps => 'Now showing ${g.choice.city}',
      final g => 'Last found: ${g.choice.label}',
    };

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.88,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Choose a city', style: text.titleLarge),
                    const SizedBox(height: 4),
                    Text(
                      'See doctors in any city. Your own location stays as it is.',
                      style: text.bodySmall?.copyWith(color: t.sub),
                    ),
                    const SizedBox(height: 12),
                    AppCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      borderColor: loc.usingGps ? t.brand : null,
                      onTap: () => Navigator.of(
                        context,
                      ).pop(const PickedCurrentLocation()),
                      child: Semantics(
                        button: true,
                        label: 'Use my current location',
                        excludeSemantics: true,
                        child: Row(
                          children: [
                            AppIcon(
                              AppGlyph.myLocation,
                              color: t.brand,
                              size: 22,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Use my current location',
                                    style: text.titleSmall?.copyWith(
                                      color: t.brand,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    gpsLine,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: text.bodySmall?.copyWith(
                                      color: t.sub,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (loc.usingGps)
                              AppIcon(
                                AppGlyph.checkCircle,
                                color: t.brand,
                                size: 22,
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    AppSearchBar(
                      controller: _search,
                      hint: 'Search city',
                      outlined: true,
                      onChanged: (v) =>
                          setState(() => _query = v.trim().toLowerCase()),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: switch (cities) {
                  AsyncData(:final value) => _list(context, value, selected),
                  AsyncError() => Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const AppNote(
                          'Could not load the list of cities. Check your connection and try again.',
                          tone: AppTone.err,
                        ),
                        const SizedBox(height: 12),
                        AppPrimaryButton(
                          label: 'Try again',
                          onPressed: () => ref.invalidate(doctorCitiesProvider),
                        ),
                      ],
                    ),
                  ),
                  _ => const Padding(
                    padding: EdgeInsets.all(16),
                    child: AppLoadingView(count: 3),
                  ),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _list(
    BuildContext context,
    List<CityCount> all,
    CityChoice? selected,
  ) {
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final states = {
      for (final c in all) c.choice.state,
    }.where((s) => s.isNotEmpty).toList()..sort();
    final shown = all.where((c) {
      if (_state != null && c.choice.state != _state) return false;
      if (_query.isEmpty) return true;
      return c.choice.city.toLowerCase().contains(_query) ||
          c.choice.state.toLowerCase().contains(_query);
    }).toList();
    final byName = {for (final c in all) c.choice.city.toLowerCase(): c};
    final popular = [
      for (final name in kPopularCities) ?byName[name.toLowerCase()],
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      children: [
        if (_query.isEmpty && popular.isNotEmpty) ...[
          const AppSectionLabel('Popular cities', top: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in popular)
                ChoiceChip(
                  label: Text(
                    c.choice.city,
                    style: TextStyle(
                      color: selected == c.choice ? t.onBrand : t.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  showCheckmark: false,
                  selectedColor: t.brand,
                  selected: selected == c.choice,
                  onSelected: (_) => _pick(c.choice),
                ),
            ],
          ),
        ],
        const AppSectionLabel('State', top: 16),
        AppChoiceChips<String?>(
          options: [null, ...states],
          selected: _state,
          scroll: true,
          labelOf: (s) => s ?? 'All states',
          onSelected: (s) => setState(() => _state = s),
        ),
        AppSectionLabel(
          _state == null ? 'All cities' : 'Cities in $_state',
          top: 16,
        ),
        if (shown.isEmpty)
          AppNote(
            _query.isEmpty
                ? 'No cities listed here yet.'
                : 'No city matches "${_search.text.trim()}". Doctors are listed in ${all.length} cities so far.',
            tone: AppTone.muted,
          )
        else
          for (final c in shown)
            _CityRow(
              city: c,
              selected: selected == c.choice,
              onTap: () => _pick(c.choice),
              t: t,
              text: text,
            ),
      ],
    );
  }
}

class _CityRow extends StatelessWidget {
  const _CityRow({
    required this.city,
    required this.selected,
    required this.onTap,
    required this.t,
    required this.text,
  });

  final CityCount city;
  final bool selected;
  final VoidCallback onTap;
  final AppTokens t;
  final TextTheme text;

  @override
  Widget build(BuildContext context) {
    final c = city.choice;
    return Semantics(
      button: true,
      selected: selected,
      label: '${c.label}, ${formatCount(city.count)} doctors',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Row(
            children: [
              AppIcon(
                AppGlyph.pin,
                color: selected ? t.brand : t.sub,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.city,
                      style: text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: selected ? t.brand : t.ink,
                      ),
                    ),
                    Text(
                      '${c.state.isEmpty ? '' : '${c.state} · '}${formatCount(city.count)} doctors',
                      style: text.bodySmall?.copyWith(color: t.sub),
                    ),
                  ],
                ),
              ),
              if (selected) AppIcon(AppGlyph.check, color: t.brand, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

/// 4221 → "4,221" (Indian grouping is not needed below a lakh).
String formatCount(int n) {
  final s = n.toString();
  final out = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
    out.write(s[i]);
  }
  return out.toString();
}
