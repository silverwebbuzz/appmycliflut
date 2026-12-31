class Doctor {
  const Doctor({
    required this.id,
    required this.name,
    this.doctorName,
    this.clinicName,
    this.specLabel,
    this.spec,
    this.rating,
    this.reviews,
    this.area,
    this.city,
    this.state,
    this.fee,
    this.currency,
    this.phone,
    this.gmapsUrl,
    this.address,
    this.photoUrl,
    this.verified = false,
    this.isClaimed = false,
    this.canRequestAppointment = true,
    this.bookingMode = 'request',
    this.initials,
    this.nextLabel,
    this.openingHours = const [],
    this.distanceKm,
  });

  final int id;
  final String name;
  final String? doctorName;
  final String? clinicName;
  final String? specLabel;
  final String? spec;
  final double? rating;
  final int? reviews;
  final String? area;
  final String? city;
  final String? state;
  final num? fee;
  final String? currency;
  final String? phone;
  final String? gmapsUrl;
  final String? address;
  final String? photoUrl;
  final bool verified;
  final bool isClaimed;
  final bool canRequestAppointment;

  /// `"slots"` (a joined clinic: pick a free time slot) or `"request"`
  /// (send a preferred day and time). See appointments.php booking_options.
  final String bookingMode;

  bool get usesSlots => bookingMode == 'slots';

  /// The listing's own Google Maps link, else a Maps search for the clinic
  /// name and address (many listings have an address but no map pin).
  String? get directionsUrl {
    final own = gmapsUrl?.trim();
    if (own != null && own.isNotEmpty) return own;
    final where = [clinicName, address ?? locationLine]
        .where((e) => e != null && e.trim().isNotEmpty)
        .join(', ');
    if ((address ?? '').trim().isEmpty && locationLine.isEmpty) return null;
    return Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': where,
    }).toString();
  }
  final String? initials;
  final String? nextLabel;
  final List<String> openingHours;

  /// From the patient, when their location was sent with the search.
  final double? distanceKm;

  /// "2.4 km away" / "850 m away", or null.
  String? get distanceLabel {
    final km = distanceKm;
    if (km == null) return null;
    if (km < 1) return '${(km * 1000).round().clamp(50, 999)} m away';
    return '${km < 10 ? km.toStringAsFixed(1) : km.round()} km away';
  }

  static const _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  /// Today's listed hours ("8:00 AM – 6:00 PM", "Closed", "Open 24 hours"),
  /// or null when the clinic has not published them.
  String? todayHours([DateTime? now]) {
    final day = _weekdays[(now ?? DateTime.now()).weekday - 1];
    for (final line in openingHours) {
      if (line.startsWith('$day: ')) {
        final h = line.substring(day.length + 2).trim();
        return h.isEmpty ? null : h;
      }
    }
    return null;
  }

  String get displayName =>
      (doctorName != null && doctorName!.trim().isNotEmpty)
      ? doctorName!
      : name;

  String get locationLine {
    final parts = [area, city].where((e) => e != null && e.trim().isNotEmpty);
    return parts.join(', ');
  }

  String get feeLabel {
    if (fee == null || fee == 0) return 'Fee on request';
    return '${currency ?? '₹'}${fee!.toStringAsFixed(0)}';
  }

  factory Doctor.fromJson(Map<String, dynamic> json) {
    final hours = json['opening_hours'];
    return Doctor(
      id: (json['id'] as num).toInt(),
      name: (json['name'] ?? '').toString(),
      doctorName: json['doctorName']?.toString(),
      clinicName:
          json['clinicName']?.toString() ?? json['hospital']?.toString(),
      specLabel: json['specLabel']?.toString(),
      spec: json['spec']?.toString(),
      rating: json['rating'] == null
          ? null
          : (json['rating'] as num).toDouble(),
      reviews: json['reviews'] == null
          ? null
          : (json['reviews'] as num).toInt(),
      area: json['area']?.toString(),
      city: json['city']?.toString(),
      state: json['state']?.toString(),
      fee: json['fee'] as num?,
      currency: json['currency']?.toString(),
      phone: json['phone']?.toString(),
      gmapsUrl: json['gmaps_url']?.toString(),
      address: json['address']?.toString(),
      photoUrl: json['photo_url']?.toString(),
      verified: json['verified'] == true,
      isClaimed: json['is_claimed'] == true,
      canRequestAppointment: json['can_request_appointment'] != false,
      bookingMode: json['booking_mode']?.toString() == 'slots'
          ? 'slots'
          : 'request',
      initials:
          json['initials']?.toString() ??
          '${json['firstInitial'] ?? ''}${json['lastInitial'] ?? ''}',
      nextLabel: (json['next'] is Map)
          ? (json['next']['label']?.toString())
          : null,
      openingHours: _parseOpeningHours(hours),
      distanceKm: (json['distance_km'] as num?)?.toDouble(),
    );
  }

  /// `opening_hours` is `[{day, morning, evening}]` (doc 15 §5), where `-`
  /// means "not published". Older payloads sent plain strings; keep those.
  /// Days with no times are dropped, so an all-`-` week hides the section
  /// instead of listing seven empty days.
  static List<String> _parseOpeningHours(Object? hours) {
    if (hours is! List) return const [];
    String? clean(Object? v) {
      final s = v?.toString().trim() ?? '';
      return (s.isEmpty || s == '-') ? null : s;
    }

    final lines = <String>[];
    var anyOpen = false;
    for (final e in hours) {
      if (e is Map) {
        final day = clean(e['day']);
        // toSet(): "Closed"/"Closed" or a single all-day range shows once.
        final times = [
          clean(e['morning']),
          clean(e['evening']),
        ].whereType<String>().toSet().toList();
        if (day != null && times.isNotEmpty) {
          lines.add('$day: ${times.join(' · ')}');
          if (times.any((t) => t.toLowerCase() != 'closed')) anyOpen = true;
        }
      } else {
        final line = clean(e);
        if (line != null) {
          lines.add(line);
          if (!line.toLowerCase().endsWith('closed')) anyOpen = true;
        }
      }
    }
    // Only "Sunday: Closed" with every other day unknown would read as
    // "open the rest of the week" — show nothing rather than mislead.
    return anyOpen ? lines : const [];
  }
}

class DoctorSearchResult {
  const DoctorSearchResult({
    required this.items,
    required this.page,
    required this.perPage,
    required this.hasMore,
    required this.total,
  });

  final List<Doctor> items;
  final int page;
  final int perPage;
  final bool hasMore;
  final int total;

  factory DoctorSearchResult.fromJson(Map<String, dynamic> json) {
    final raw = json['items'];
    final items = raw is List
        ? raw
              .whereType<Map>()
              .map((e) => Doctor.fromJson(Map<String, dynamic>.from(e)))
              .toList()
        : <Doctor>[];
    return DoctorSearchResult(
      items: items,
      page: (json['page'] as num?)?.toInt() ?? 1,
      perPage: (json['per_page'] as num?)?.toInt() ?? 20,
      hasMore: json['has_more'] == true,
      total: (json['total'] as num?)?.toInt() ?? items.length,
    );
  }
}
