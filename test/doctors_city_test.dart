// Find Doctors: GPS city + manual city selection, against a fake server and a
// fake device location (no network, no real GPS).
import 'dart:async';

import 'package:eclinicpro_patient/core/network/api_result.dart';
import 'package:eclinicpro_patient/core/theme/app_theme.dart';
import 'package:eclinicpro_patient/features/doctors/data/doctor_location.dart';
import 'package:eclinicpro_patient/features/doctors/data/doctors_providers.dart';
import 'package:eclinicpro_patient/features/doctors/data/doctors_repository.dart';
import 'package:eclinicpro_patient/features/doctors/domain/doctor.dart';
import 'package:eclinicpro_patient/features/doctors/presentation/doctors_search_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Real city centres (same as directory_cities).
const _centres = {
  'Ahmedabad': (23.0225, 72.5714),
  'Vadodara': (22.3072, 73.1812),
  'Rajkot': (22.3039, 70.8022),
  'Surat': (21.1702, 72.8311),
};

typedef _Search = ({
  String? city,
  String? state,
  String? spec,
  double? lat,
  String? sort,
  bool open,
  double? rating,
});

/// Answers each search with one clinic named after the city. A city listed in
/// [held] waits until its completer is completed; one in [empty] has none.
class _FakeDoctors implements DoctorsRepository {
  final searches = <_Search>[];
  int pages = 1;
  bool duplicatePages = false;
  bool locateFails = false;
  final held = <String, Completer<void>>{};
  final empty = <String>{};

  List<String?> get cityLog => [for (final s in searches) s.city];

  @override
  Future<ApiResult<DoctorSearchResult>> search({
    String? q,
    String? city,
    String? state,
    String? spec,
    double? lat,
    double? lng,
    String? sort,
    double? minRating,
    bool openToday = false,
    int page = 1,
    int perPage = 20,
  }) async {
    searches.add((
      city: city,
      state: state,
      spec: spec,
      lat: lat,
      sort: sort,
      open: openToday,
      rating: minRating,
    ));
    await held[city]?.future;
    final none = empty.contains(city);
    return ApiSuccess(
      DoctorSearchResult.fromJson({
        'items': none
            ? []
            : [
                {
                  // Page 2 repeats doctor 1 when [duplicatePages]: shown once.
                  'id': duplicatePages ? 1 : page,
                  'name': '$city Clinic $page',
                  'clinicName': '$city Clinic $page',
                  'city': city,
                  if (lat != null) 'distance_km': 2.4,
                  'opening_hours': [
                    for (final d in [
                      'Monday',
                      'Tuesday',
                      'Wednesday',
                      'Thursday',
                      'Friday',
                      'Saturday',
                      'Sunday',
                    ])
                      '$d: 9:00 AM – 1:00 PM',
                  ],
                },
              ],
        'page': page,
        'per_page': 20,
        'has_more': page < pages,
        // Like the server: counted on page 1 only.
        'total': page == 1 ? (none ? 0 : pages) : null,
      }),
    );
  }

  @override
  Future<ApiResult<List<CityCount>>> cities() async => ApiSuccess([
    for (final c in ['Ahmedabad', 'Gandhinagar', 'Rajkot', 'Surat', 'Vadodara'])
      CityCount(
        choice: CityChoice(city: c, state: 'Gujarat'),
        count: 100,
      ),
    const CityCount(
      choice: CityChoice(city: 'Mumbai', state: 'Maharashtra'),
      count: 900,
    ),
    const CityCount(
      choice: CityChoice(city: 'Pune', state: 'Maharashtra'),
      count: 600,
    ),
  ]);

  @override
  Future<ApiResult<Map<String, dynamic>>> locate({
    required double lat,
    required double lng,
  }) async {
    if (locateFails) {
      return const ApiFailure(error: 'db_unavailable', statusCode: 503);
    }
    for (final e in _centres.entries) {
      if ((e.value.$1 - lat).abs() < 0.3 && (e.value.$2 - lng).abs() < 0.3) {
        return ApiSuccess({
          'city': e.key,
          'state': 'Gujarat',
          'distance_km': 1.2,
          'near_city': e.key,
          'same': true,
        });
      }
    }
    // Far from any listed city: nearest one, 70 km away.
    return const ApiSuccess({
      'city': 'Ahmedabad',
      'state': 'Gujarat',
      'distance_km': 70.0,
      'near_city': 'Mehsana',
      'near_km': 2.0,
      'same': false,
    });
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The device's position; records every request and whether it could ask.
class _FakeLocator implements DeviceLocator {
  _FakeLocator([this.fix = const DeviceFix(LocateOutcome.denied)]);

  DeviceFix fix;
  final asks = <bool>[];

  static DeviceFix at(String city) => DeviceFix(
    LocateOutcome.found,
    lat: _centres[city]!.$1,
    lng: _centres[city]!.$2,
  );

  @override
  Future<DeviceFix> locate({required bool ask}) async {
    asks.add(ask);
    return fix;
  }

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<bool> openLocationSettings() async => true;
}

/// Lets animations run without waiting for the loading skeleton to stop.
Future<void> frames(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<({_FakeDoctors repo, _FakeLocator gps, ProviderContainer box})> open(
    WidgetTester tester, {
    _FakeDoctors? repo,
    _FakeLocator? gps,
  }) async {
    final r = repo ?? _FakeDoctors();
    final g = gps ?? _FakeLocator();
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          doctorsRepositoryProvider.overrideWithValue(r),
          deviceLocatorProvider.overrideWithValue(g),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: GoRouter(
            initialLocation: '/doctors',
            routes: [
              GoRoute(
                path: '/doctors',
                builder: (_, s) => Scaffold(
                  body: DoctorsSearchScreen(
                    initialSpec: s.uri.queryParameters['spec'],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final box = ProviderScope.containerOf(
      tester.element(find.byType(DoctorsSearchScreen)),
    );
    return (repo: r, gps: g, box: box);
  }

  Future<void> pickCity(WidgetTester tester, String city) async {
    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(city).last);
    await tester.pumpAndSettle();
  }

  for (final city in ['Ahmedabad', 'Vadodara', 'Rajkot']) {
    testWidgets('$city patient sees $city doctors after allowing location', (
      tester,
    ) async {
      final t = await open(tester, gps: _FakeLocator(_FakeLocator.at(city)));
      // Asked in the app first; nothing was requested from the phone yet.
      expect(find.text('Find doctors near you'), findsOneWidget);
      expect(t.gps.asks, isEmpty);
      await tester.tap(find.text('Allow Location'));
      await tester.pumpAndSettle();
      expect(t.gps.asks, [true]);
      expect(t.repo.searches.last.city, city);
      expect(
        t.repo.searches.last.lat,
        isNotNull,
        reason: 'distances inside the own city',
      );
      expect(find.text('$city, Gujarat'), findsOneWidget);
      expect(find.text('Your current location'), findsOneWidget);
      expect(find.text('Find doctors near you'), findsNothing);
      expect(find.text('$city Clinic 1'), findsOneWidget);
      expect(find.text('2.4 km away'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Rajkot patient picks Ahmedabad; the GPS city is kept', (
    tester,
  ) async {
    final t = await open(tester, gps: _FakeLocator(_FakeLocator.at('Rajkot')));
    await tester.tap(find.text('Allow Location'));
    await tester.pumpAndSettle();
    await pickCity(tester, 'Ahmedabad');
    final last = t.repo.searches.last;
    expect(last.city, 'Ahmedabad');
    expect(last.state, 'Gujarat');
    expect(
      last.lat,
      isNull,
      reason: 'Rajkot coordinates must not filter Ahmedabad',
    );
    expect(find.text('Selected city'), findsOneWidget);
    expect(find.text('Ahmedabad Clinic 1'), findsOneWidget);
    final loc = t.box.read(doctorLocationProvider);
    expect(loc.manual?.city, 'Ahmedabad');
    expect(loc.gps?.choice.city, 'Rajkot');
  });

  testWidgets('Ahmedabad patient picks Vadodara, then changes city again', (
    tester,
  ) async {
    final t = await open(
      tester,
      gps: _FakeLocator(_FakeLocator.at('Ahmedabad')),
    );
    await tester.tap(find.text('Allow Location'));
    await tester.pumpAndSettle();
    await pickCity(tester, 'Vadodara');
    expect(find.text('Vadodara Clinic 1'), findsOneWidget);
    await pickCity(tester, 'Pune');
    expect(find.text('Pune, Maharashtra'), findsOneWidget);
    expect(find.text('Pune Clinic 1'), findsOneWidget);
    expect(t.repo.cityLog, ['Ahmedabad', 'Ahmedabad', 'Vadodara', 'Pune']);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'denied location: search still works and the card is not shown again',
    (tester) async {
      final t = await open(tester);
      expect(
        find.text('Ahmedabad Clinic 1'),
        findsOneWidget,
        reason: 'never blocked',
      );
      await tester.tap(find.text('Allow Location'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Location permission was not given'),
        findsOneWidget,
      );
      expect(find.text('Find doctors near you'), findsNothing);
      expect(find.text('Ahmedabad Clinic 1'), findsOneWidget);

      // Next launch: no card, and no system dialog (only a quiet check).
      final again = await open(tester, gps: t.gps);
      expect(find.text('Find doctors near you'), findsNothing);
      expect(again.gps.asks, [true, false]);
      expect(find.text('Ahmedabad Clinic 1'), findsOneWidget);
    },
  );

  testWidgets('"Select City Manually" never asks the phone for location', (
    tester,
  ) async {
    final t = await open(tester);
    await tester.tap(find.text('Select City Manually'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Surat').last);
    await tester.pumpAndSettle();
    expect(t.gps.asks, isEmpty);
    expect(t.repo.searches.last.city, 'Surat');
    expect(find.text('Find doctors near you'), findsNothing);
  });

  testWidgets('specialty search inside a selected city', (tester) async {
    final t = await open(tester);
    await pickCity(tester, 'Surat');
    await tester.ensureVisible(find.text('Dermatology'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dermatology'));
    await tester.pumpAndSettle();
    expect(t.repo.searches.last.city, 'Surat');
    expect(t.repo.searches.last.spec, 'derma');
  });

  testWidgets('"Use my current location" goes back to the GPS city', (
    tester,
  ) async {
    final t = await open(tester, gps: _FakeLocator(_FakeLocator.at('Rajkot')));
    await pickCity(tester, 'Ahmedabad');
    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use my current location'));
    await tester.pumpAndSettle();
    expect(t.repo.searches.last.city, 'Rajkot');
    expect(t.repo.searches.last.lat, isNotNull);
    expect(find.text('Your current location'), findsOneWidget);
    expect(t.box.read(doctorLocationProvider).manual, isNull);
  });

  testWidgets('a failed location keeps the picked city and the list', (
    tester,
  ) async {
    final repo = _FakeDoctors()..locateFails = true;
    final t = await open(
      tester,
      repo: repo,
      gps: _FakeLocator(_FakeLocator.at('Surat')),
    );
    await pickCity(tester, 'Vadodara');
    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use my current location'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not find your location'), findsOneWidget);
    expect(t.repo.searches.last.city, 'Vadodara');
    expect(find.text('Vadodara Clinic 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'far from any listed city: nearest city, and no distance filter',
    (tester) async {
      final t = await open(
        tester,
        gps: _FakeLocator(
          const DeviceFix(LocateOutcome.found, lat: 23.6, lng: 72.4),
        ),
      );
      await tester.tap(find.text('Allow Location'));
      await tester.pumpAndSettle();
      expect(t.repo.searches.last.city, 'Ahmedabad');
      expect(t.repo.searches.last.lat, isNull);
      expect(
        find.textContaining('No doctors are listed in Mehsana yet'),
        findsOneWidget,
      );
    },
  );

  testWidgets('the picked city is remembered after the app restarts', (
    tester,
  ) async {
    await open(tester);
    await pickCity(tester, 'Rajkot');
    final again = await open(tester);
    expect(again.repo.searches.single.city, 'Rajkot');
    expect(find.text('Rajkot, Gujarat'), findsOneWidget);
  });

  testWidgets('no doctors in a city shows an empty state with Change city', (
    tester,
  ) async {
    final repo = _FakeDoctors()..empty.add('Gandhinagar');
    await open(tester, repo: repo);
    await pickCity(tester, 'Gandhinagar');
    expect(find.text('No doctors found in Gandhinagar'), findsOneWidget);
    expect(find.text('Change city'), findsOneWidget);
  });

  testWidgets('filters: open today and rating are sent; nearest needs GPS', (
    tester,
  ) async {
    final t = await open(tester);
    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    expect(find.text('Nearest first'), findsNothing);
    await tester.tap(find.text('4+'));
    await tester.tap(find.text('Open today'));
    await tester.pump();
    await tester.tap(find.text('Show doctors'));
    await tester.pumpAndSettle();
    expect(t.repo.searches.last.open, isTrue);
    expect(t.repo.searches.last.rating, 4.0);
    expect(find.textContaining('2 filters'), findsOneWidget);
    expect(find.textContaining('Today'), findsWidgets);
  });

  testWidgets('a slow answer for the old city cannot replace the new city', (
    tester,
  ) async {
    final repo = _FakeDoctors();
    final slow = repo.held['Surat'] = Completer<void>();
    await open(tester, repo: repo);
    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Surat').last);
    await frames(tester);
    await tester.tap(find.text('Change'));
    await frames(tester);
    await tester.tap(find.text('Mumbai').last);
    await frames(tester);
    slow.complete();
    await tester.pumpAndSettle();
    expect(find.text('Mumbai Clinic 1'), findsOneWidget);
    expect(find.textContaining('Surat Clinic'), findsNothing);
  });

  testWidgets('loading more keeps the real total and never repeats a doctor', (
    tester,
  ) async {
    final repo = _FakeDoctors()
      ..pages = 3
      ..duplicatePages = true;
    await open(tester, repo: repo);
    expect(find.text('3 doctors'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Load more doctors'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Load more doctors'));
    await tester.pumpAndSettle();
    expect(find.text('3 doctors'), findsOneWidget);
    expect(find.text('Ahmedabad Clinic 1'), findsOneWidget);
    expect(find.text('Ahmedabad Clinic 2'), findsNothing);
  });

  testWidgets('the same specialty can be opened from Home again after All', (
    tester,
  ) async {
    final repo = _FakeDoctors();
    final router = GoRouter(
      initialLocation: '/doctors?spec=cardio',
      routes: [
        GoRoute(
          path: '/doctors',
          builder: (_, s) => Scaffold(
            body: DoctorsSearchScreen(
              initialSpec: s.uri.queryParameters['spec'],
            ),
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          doctorsRepositoryProvider.overrideWithValue(repo),
          deviceLocatorProvider.overrideWithValue(_FakeLocator()),
        ],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    router.go('/doctors?spec=cardio');
    await tester.pumpAndSettle();
    expect([for (final s in repo.searches) s.spec], ['cardio', null, 'cardio']);
  });

  group('doctor model', () {
    test('distance and today\'s hours', () {
      final d = Doctor.fromJson({
        'id': 1,
        'name': 'A',
        'distance_km': 0.45,
        'opening_hours': ['Monday: 9:00 AM – 1:00 PM', 'Sunday: Closed'],
      });
      expect(d.distanceLabel, '450 m away');
      expect(
        d.todayHours(DateTime(2026, 12, 21)),
        '9:00 AM – 1:00 PM',
      ); // a Monday
      expect(d.todayHours(DateTime(2026, 12, 20)), 'Closed'); // a Sunday
      expect(d.todayHours(DateTime(2026, 12, 22)), isNull);
      expect(
        Doctor.fromJson({
          'id': 2,
          'name': 'B',
          'distance_km': 12.6,
        }).distanceLabel,
        '13 km away',
      );
    });
  });
}
