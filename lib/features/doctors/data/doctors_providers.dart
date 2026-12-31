import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/providers.dart';
import 'doctor_location.dart';
import 'doctors_repository.dart';

final doctorsRepositoryProvider = Provider<DoctorsRepository>((ref) {
  return DoctorsRepository(ref.watch(apiClientProvider));
});

/// City used until a city is picked or found from the device's location.
const kDefaultCity = 'Ahmedabad';

/// The city Find Doctors searches (see [DoctorLocation.searchCity]). Home's
/// "Featured doctors near you" follows it.
final selectedCityProvider = Provider<String>((ref) {
  return ref.watch(doctorLocationProvider).searchCity?.city ?? kDefaultCity;
});
