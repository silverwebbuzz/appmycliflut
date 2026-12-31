import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/api_result.dart';
import 'doctors_providers.dart';

/// A city to search doctors in.
class CityChoice {
  const CityChoice({required this.city, this.state = ''});

  final String city;
  final String state;

  /// "Ahmedabad, Gujarat".
  String get label => state.isEmpty ? city : '$city, $state';

  Map<String, dynamic> toJson() => {'city': city, 'state': state};

  static CityChoice? fromJson(Object? json) {
    if (json is! Map) return null;
    final city = json['city']?.toString().trim() ?? '';
    if (city.isEmpty) return null;
    return CityChoice(city: city, state: json['state']?.toString() ?? '');
  }

  @override
  bool operator ==(Object other) =>
      other is CityChoice &&
      other.city.toLowerCase() == city.toLowerCase() &&
      other.state.toLowerCase() == state.toLowerCase();

  @override
  int get hashCode => Object.hash(city.toLowerCase(), state.toLowerCase());
}

/// The city found from the device's location (`doctors.php?action=locate`).
/// Kept apart from the city the patient picks by hand.
class GpsCity {
  const GpsCity({
    required this.choice,
    required this.lat,
    required this.lng,
    this.distanceKm,
    this.nearCity,
    this.nearKm,
    this.same = true,
  });

  /// The city searched: the nearest one with listed doctors.
  final CityChoice choice;
  final double lat;
  final double lng;

  /// From the device to [choice].
  final double? distanceKm;

  /// The nearest place of all, which may have no doctors listed yet.
  final String? nearCity;
  final double? nearKm;

  /// [nearCity] is [choice] itself.
  final bool same;

  /// Within the city, so "nearest first" and distances make sense. The
  /// server keeps only doctors within 50 km of the point sent, so a point far
  /// outside the city must not be sent with its search.
  bool get insideCity => (distanceKm ?? 0) <= 25;

  static GpsCity? fromApi(Map<String, dynamic> j, double lat, double lng) {
    final choice = CityChoice.fromJson(j);
    if (choice == null) return null;
    return GpsCity(
      choice: choice,
      lat: lat,
      lng: lng,
      distanceKm: (j['distance_km'] as num?)?.toDouble(),
      nearCity: j['near_city']?.toString(),
      nearKm: (j['near_km'] as num?)?.toDouble(),
      same: j['same'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
    ...choice.toJson(),
    'lat': lat,
    'lng': lng,
    'distance_km': distanceKm,
    'near_city': nearCity,
    'near_km': nearKm,
    'same': same,
  };

  static GpsCity? fromStored(Object? json) {
    if (json is! Map) return null;
    final lat = (json['lat'] as num?)?.toDouble();
    final lng = (json['lng'] as num?)?.toDouble();
    if (lat == null || lng == null) return null;
    return GpsCity.fromApi(Map<String, dynamic>.from(json), lat, lng);
  }
}

/// Where Find Doctors searches. Priority: a city picked by hand, then the
/// device's city, then [kDefaultCity] (search never waits for a location).
class DoctorLocation {
  const DoctorLocation({
    this.restored = false,
    this.manual,
    this.gps,
    this.promptDone = false,
    this.locating = false,
  });

  /// Saved choices have been read back from the device.
  final bool restored;

  /// Picked by hand; stays until changed or "Use my current location".
  final CityChoice? manual;

  /// Last city found from the device's location.
  final GpsCity? gps;

  /// The patient answered the "Find doctors near you" card once: it is not
  /// shown again (a location prompt is then only shown on their tap).
  final bool promptDone;

  /// Finding the device's location right now.
  final bool locating;

  CityChoice? get searchCity => manual ?? gps?.choice;

  /// Searching the device's own city (not a city picked by hand).
  bool get usingGps => manual == null && gps != null;

  /// Show the "Find doctors near you" card.
  bool get showPrompt => restored && !promptDone && searchCity == null;

  DoctorLocation copyWith({
    bool? restored,
    CityChoice? manual,
    bool clearManual = false,
    GpsCity? gps,
    bool? promptDone,
    bool? locating,
  }) => DoctorLocation(
    restored: restored ?? this.restored,
    manual: clearManual ? null : (manual ?? this.manual),
    gps: gps ?? this.gps,
    promptDone: promptDone ?? this.promptDone,
    locating: locating ?? this.locating,
  );
}

/// What happened when asking for the device's location.
enum LocateOutcome {
  found,
  serviceOff,
  denied,
  deniedForever,
  timeout,
  failed,
  noCity,
}

/// A device position, or why there is none.
class DeviceFix {
  const DeviceFix(this.outcome, {this.lat, this.lng});

  final LocateOutcome outcome;
  final double? lat;
  final double? lng;
}

/// Reads the device's position. Swapped for a fake in tests.
abstract class DeviceLocator {
  /// [ask]: show the system permission dialog when not yet granted.
  Future<DeviceFix> locate({required bool ask});

  Future<bool> openAppSettings();

  Future<bool> openLocationSettings();
}

class GeolocatorLocator implements DeviceLocator {
  const GeolocatorLocator();

  @override
  Future<DeviceFix> locate({required bool ask}) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const DeviceFix(LocateOutcome.serviceOff);
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && ask) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        return const DeviceFix(LocateOutcome.deniedForever);
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.unableToDetermine) {
        return const DeviceFix(LocateOutcome.denied);
      }
      // City level is enough: low accuracy is faster and needs only the
      // approximate-location permission.
      var timedOut = false;
      Future<Position?> attempt(LocationSettings settings) async {
        try {
          return await Geolocator.getCurrentPosition(
            locationSettings: settings,
          );
        } on TimeoutException {
          timedOut = true;
          return null;
        } catch (_) {
          return null;
        }
      }

      const timeLimit = Duration(seconds: 15);
      final android = defaultTargetPlatform == TargetPlatform.android;
      // Android: Google's location service first. It may ask to turn on
      // "Location Accuracy"; if the patient says no, Android's own location
      // service still answers, then the last known position.
      final p =
          await attempt(
            const LocationSettings(
              accuracy: LocationAccuracy.low,
              timeLimit: timeLimit,
            ),
          ) ??
          (android
              ? await attempt(
                  AndroidSettings(
                    accuracy: LocationAccuracy.low,
                    timeLimit: timeLimit,
                    forceLocationManager: true,
                  ),
                )
              : null) ??
          await _lastKnown(android);
      if (p != null) {
        return DeviceFix(
          LocateOutcome.found,
          lat: p.latitude,
          lng: p.longitude,
        );
      }
      return DeviceFix(timedOut ? LocateOutcome.timeout : LocateOutcome.failed);
    } catch (_) {
      return const DeviceFix(LocateOutcome.failed);
    }
  }

  static Future<Position?> _lastKnown(bool android) async {
    try {
      return await Geolocator.getLastKnownPosition() ??
          (android
              ? await Geolocator.getLastKnownPosition(
                  forceAndroidLocationManager: true,
                )
              : null);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> openAppSettings() => Geolocator.openAppSettings();

  @override
  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();
}

final deviceLocatorProvider = Provider<DeviceLocator>(
  (ref) => const GeolocatorLocator(),
);

/// Plain words for a [LocateOutcome] that is not [LocateOutcome.found].
String locateProblemMessage(LocateOutcome o) => switch (o) {
  LocateOutcome.serviceOff =>
    'Location is turned off on this phone. Turn it on, or choose a city.',
  LocateOutcome.denied =>
    'Location permission was not given. You can choose a city instead.',
  LocateOutcome.deniedForever =>
    'Location is blocked for eClinicPro. Allow it in Settings, or choose a city.',
  LocateOutcome.timeout =>
    'Could not find your location in time. Please try again or choose a city.',
  LocateOutcome.noCity =>
    'Could not find a city near you. Please choose a city.',
  LocateOutcome.failed ||
  LocateOutcome.found => 'Could not find your location. Please choose a city.',
};

const _kManualKey = 'ecp_doctors_city_manual';
const _kGpsKey = 'ecp_doctors_city_gps';
const _kPromptKey = 'ecp_doctors_location_prompt_done';

/// Forgets the saved cities (account deletion). Never throws.
Future<void> clearSavedDoctorLocation() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    for (final key in const [_kManualKey, _kGpsKey, _kPromptKey]) {
      await prefs.remove(key);
    }
  } catch (_) {}
}

class DoctorLocationNotifier extends Notifier<DoctorLocation> {
  @override
  DoctorLocation build() {
    _restore();
    return const DoctorLocation();
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      Object? read(String key) {
        final raw = prefs.getString(key);
        if (raw == null) return null;
        try {
          return jsonDecode(raw);
        } catch (_) {
          return null;
        }
      }

      state = state.copyWith(
        restored: true,
        manual: CityChoice.fromJson(read(_kManualKey)),
        gps: GpsCity.fromStored(read(_kGpsKey)),
        promptDone: prefs.getBool(_kPromptKey) ?? false,
      );
    } catch (_) {
      state = state.copyWith(restored: true);
    }
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final m = state.manual;
      final g = state.gps;
      if (m == null) {
        await prefs.remove(_kManualKey);
      } else {
        await prefs.setString(_kManualKey, jsonEncode(m.toJson()));
      }
      if (g != null) await prefs.setString(_kGpsKey, jsonEncode(g.toJson()));
      await prefs.setBool(_kPromptKey, state.promptDone);
    } catch (_) {
      // Not saved: the choice still applies until the app closes.
    }
  }

  /// Search [c] from now on. The device's own city is kept, untouched.
  Future<void> chooseCity(CityChoice c) async {
    state = state.copyWith(manual: c, promptDone: true);
    await _save();
  }

  /// "Select City Manually" / closing the card: never shown again.
  Future<void> dismissPrompt() async {
    if (state.promptDone) return;
    state = state.copyWith(promptDone: true);
    await _save();
  }

  /// Finds the device's city. With [ask] the system dialog may be shown
  /// (only after the patient tapped a button); without it, only when
  /// permission was already given. On success the hand-picked city is
  /// cleared ("Use my current location"); on failure nothing changes.
  Future<LocateOutcome> useCurrentLocation({bool ask = true}) async {
    if (state.locating) return LocateOutcome.failed;
    state = state.copyWith(locating: true, promptDone: ask ? true : null);
    try {
      final fix = await ref.read(deviceLocatorProvider).locate(ask: ask);
      if (fix.outcome != LocateOutcome.found) return fix.outcome;
      final r = await ref
          .read(doctorsRepositoryProvider)
          .locate(lat: fix.lat!, lng: fix.lng!);
      final gps = switch (r) {
        ApiSuccess(:final value) => GpsCity.fromApi(value, fix.lat!, fix.lng!),
        ApiFailure() => null,
      };
      if (gps == null) {
        return switch (r) {
          ApiFailure(error: 'no_city') => LocateOutcome.noCity,
          _ => LocateOutcome.failed,
        };
      }
      state = state.copyWith(gps: gps, clearManual: ask);
      return LocateOutcome.found;
    } finally {
      state = state.copyWith(locating: false);
      await _save();
    }
  }
}

final doctorLocationProvider =
    NotifierProvider<DoctorLocationNotifier, DoctorLocation>(
      DoctorLocationNotifier.new,
    );

/// Cities with listed doctors (`doctors.php?action=cities`), for the picker.
/// Loaded once per app run; a failure is not kept, so reopening retries.
/// Automatic retry is off: while Riverpod retries, the state stays loading,
/// so the picker would spin forever instead of showing its "Try again" note.
final doctorCitiesProvider = FutureProvider<List<CityCount>>(
  (ref) async {
    final r = await ref.read(doctorsRepositoryProvider).cities();
    return switch (r) {
      ApiSuccess(:final value) => value,
      ApiFailure(:final message, :final error) => throw Exception(
        message ?? error,
      ),
    };
  },
  retry: (_, _) => null,
);

/// A city in the picker, with how many doctors are listed there.
class CityCount {
  const CityCount({required this.choice, required this.count});

  final CityChoice choice;
  final int count;

  static List<CityCount> listFrom(Object? raw) => raw is List
      ? [
          for (final e in raw.whereType<Map>())
            if (CityChoice.fromJson(e) case final c?)
              CityCount(choice: c, count: (e['count'] as num?)?.toInt() ?? 0),
        ]
      : const [];
}
