// Makes the Google Play pictures from the app's real screens.
//
//   flutter test tool/store_listing/capture_test.dart
//   swift tool/store_listing/make_video.swift build/store_listing store_listing
//
// The screens are the app's own; the people, clinics and records are made up
// and come from the fake server below, so no real person is ever shown.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:eclinicpro_patient/core/network/api_client.dart';
import 'package:eclinicpro_patient/core/network/providers.dart';
import 'package:eclinicpro_patient/core/router/app_router.dart';
import 'package:eclinicpro_patient/core/storage/session_storage.dart';
import 'package:eclinicpro_patient/core/theme/app_colors.dart';
import 'package:eclinicpro_patient/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _out = 'store_listing'; // finished pictures
const _parts = 'build/store_listing'; // raw screens and video layers

String _date(int days) =>
    DateTime.now().add(Duration(days: days)).toIso8601String().substring(0, 10);
const _wd = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
const _mo = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

Map<String, dynamic> _doctor(int id, String name, String clinic, String spec,
        String label, String area) =>
    {
      'id': id,
      'name': name,
      'doctorName': name,
      'clinicName': clinic,
      'spec': spec,
      'specLabel': label,
      'area': area,
      'city': 'Ahmedabad',
      'state': 'Gujarat',
      'address': '$area, Ahmedabad, Gujarat',
      'is_claimed': true,
      'booking_mode': 'slots',
      'initials': name.replaceFirst('Dr. ', '').split(' ').map((w) => w[0]).join(),
      'opening_hours': [
        for (final d in [
          'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', //
          'Sunday',
        ])
          {'day': d, 'morning': '9:30 AM – 1:00 PM', 'evening': '5:00 – 8:30 PM'},
      ],
    };

final _doctors = [
  _doctor(1, 'Dr. Demo Mehta', 'Sunrise Demo Clinic', 'general',
      'General physician', 'Navrangpura'),
  _doctor(2, 'Dr. Demo Iyer', 'Little Steps Demo Clinic', 'pediatrics',
      'Pediatrician', 'Satellite'),
  _doctor(3, 'Dr. Demo Khan', 'Bright Smile Demo Dental', 'dental', 'Dentist',
      'Bopal'),
  _doctor(4, 'Dr. Demo Rao', 'City Demo Skin Clinic', 'dermatology',
      'Dermatologist', 'Maninagar'),
];

int _ahead = 3;

Map<String, dynamic> _visit() {
  final d = DateTime.now().add(const Duration(days: 1));
  return {
    'id': 11,
    'kind': 'appointment',
    'status': 'scheduled',
    'when_iso': '${_date(1)}T10:30:00+05:30',
    'when_date':
        '${_wd[d.weekday - 1][0]}${_wd[d.weekday - 1].substring(1).toLowerCase()}, ${d.day} ${_mo[d.month - 1]} ${d.year}',
    'when_time': '10:30 AM',
    'doctor_name': 'Dr. Demo Mehta',
    'doctor_spec': 'General physician',
    'clinic_name': 'Sunrise Demo Clinic',
  };
}

Map<String, dynamic> _reply(String path, Map<String, dynamic> q) {
  final file = path.split('/').last;
  final action = q['action']?.toString() ?? '';
  final profile = {
    'name': 'Asha Demo',
    'initials': 'AD',
    'phone': '+91 00000 00000',
    'email': 'asha@example.com',
    'dob': '1990-04-12',
    'age': 36,
    'gender': 'F',
    'blood_group': 'B+',
    'address_city': 'Ahmedabad',
    'phone_verified': true,
  };
  switch (file) {
    case 'home.php':
      return {
        'patient': {'first_name': 'Asha', 'name': 'Asha Demo'},
        'next_appointment': _visit(),
        'counts': {'upcoming': 1, 'pending_requests': 0, 'saved_doctors': 2},
      };
    case 'profile.php':
      return {'profile': profile, 'options': <String, dynamic>{}};
    case 'doctors.php':
      return switch (action) {
        'detail' => {'doctor': _doctors.first},
        'cities' => {
            'items': [
              {'city': 'Ahmedabad', 'state': 'Gujarat', 'count': 4},
            ],
          },
        _ => {
            'items': _doctors,
            'page': 1,
            'per_page': 20,
            'has_more': false,
            'total': _doctors.length,
          },
      };
    case 'appointments.php':
      return switch (action) {
        'booking_options' => {
            'mode': 'slots',
            'clinic': {
              'name': 'Sunrise Demo Clinic',
              'address': 'Navrangpura, Ahmedabad, Gujarat',
            },
            'doctors': [
              {
                'id': 41,
                'name': 'Dr. Demo Mehta',
                'specialization': 'General physician',
              },
            ],
            'window_days': 30,
            'days': [
              for (var i = 1; i < 9; i++)
                {
                  'date': _date(i),
                  'weekday':
                      _wd[DateTime.now().add(Duration(days: i)).weekday - 1],
                  'day': DateTime.now().add(Duration(days: i)).day,
                  'month':
                      _mo[DateTime.now().add(Duration(days: i)).month - 1],
                  'is_today': false,
                },
            ],
            'family_booking': true,
          },
        'slots' => {
            'date': q['date'],
            'in_window': true,
            'slots': [
              for (final t in [
                '10:00 AM', '10:15 AM', '10:30 AM', '10:45 AM', '11:00 AM', //
                '11:15 AM', '11:30 AM', '5:00 PM', '5:15 PM', '5:30 PM',
              ])
                {
                  'datetime': '${q['date']} $t',
                  'label': t,
                  'available': true,
                },
            ],
          },
        'book_slot' => {
            'appointment': {
              'id': 11,
              'status': 'scheduled',
              'when_label':
                  '${_visit()['when_date']} · ${_visit()['when_time']}',
              'patient_name': 'Asha Demo',
              'doctor_name': 'Dr. Demo Mehta',
              'clinic_name': 'Sunrise Demo Clinic',
            },
            'message': 'Your appointment is booked.',
          },
        _ => {
            'upcoming': [_visit()],
            'past': <dynamic>[],
            'requests': <dynamic>[],
          },
      };
    case 'queue.php':
      return {
        'in_queue': true,
        'appointment': {
          'appointment_id': 11,
          'when_iso': '${_date(0)}T10:30:00+05:30',
          'status': 'confirmed',
          'doctor_name': 'Dr. Demo Mehta',
          'clinic_name': 'Sunrise Demo Clinic',
        },
        'queue': {
          'has_token': true,
          'my_token': 12,
          'now_serving': 12 - _ahead,
          'ahead': _ahead,
          'waiting': 6,
          'token_scope': 'clinic_day',
          'poll_seconds': 30,
        },
      };
    case 'prescriptions.php':
      return {
        'items': [
          for (final (i, r) in [
            ('Seasonal check-up', 'Dr. Demo Mehta', 'Sunrise Demo Clinic', true),
            ('Dental follow-up', 'Dr. Demo Khan', 'Bright Smile Demo Dental',
                false),
            ('Skin care', 'Dr. Demo Rao', 'City Demo Skin Clinic', false),
          ].indexed)
            {
              'id': i + 1,
              'label': r.$1,
              'doctor_name': r.$2,
              'clinic_name': r.$3,
              'issued_on': _date(-9 * (i + 1)),
              'is_clinic': r.$4,
              'source': r.$4 ? 'clinic' : 'self',
              'has_file': true,
              'file_mime': 'application/pdf',
              'is_pdf': true,
            },
        ],
      };
    case 'lab_reports.php':
      return {
        'items': [
          {
            'id': 1,
            'label': 'Complete blood count',
            'lab_name': 'Demo Diagnostics',
            'reported_on': _date(-14),
            'has_file': true,
            'file_mime': 'application/pdf',
            'is_pdf': true,
          },
        ],
      };
    case 'family.php':
      return {
        'items': _family,
        'members': _family,
        'options': <String, dynamic>{},
      };
    case 'health_tips.php':
      return {
        'items': [
          for (final (i, r) in [
            ('Fill half your plate with vegetables',
                'A simple way to plan any meal.'),
            ('Go to bed at the same time every night',
                'One of the simplest sleep habits to build.'),
            ('Keep a water bottle within reach',
                'People drink more water when it is right in front of them.'),
            ('Take a 3-minute movement break every hour',
                'A short break every hour keeps you moving through the day.'),
          ].indexed)
            {
              'id': i + 1,
              'slug': 'tip-$i',
              'type': 'tip',
              'type_label': 'Quick tip',
              'title': r.$1,
              'summary': r.$2,
              'author': {'name': 'eClinicPro', 'slug': 'eclinicpro-team'},
            },
        ],
        'total': 4,
        'page': 1,
        'has_more': false,
      };
    case 'store.php':
      return {
        'banners': <dynamic>[],
        'needs': <dynamic>[],
        'featured': <dynamic>[],
        'new_arrivals': <dynamic>[],
      };
    case 'config.php':
      return {
        'features': {'push': false},
      };
  }
  return {'items': <dynamic>[]};
}

const _family = [
  {
    'id': 1, 'name': 'Asha Demo', 'initials': 'AD', 'relation': 'self', //
    'is_self': true, 'age': 36, 'gender': 'F', 'blood_group': 'B+',
  },
  {
    'id': 2, 'name': 'Rohan Demo', 'initials': 'RD', 'relation': 'child', //
    'age': 8, 'gender': 'M', 'blood_group': 'O+',
  },
  {
    'id': 3, 'name': 'Meena Demo', 'initials': 'MD', 'relation': 'parent', //
    'age': 64, 'gender': 'F', 'blood_group': 'B+',
  },
];

class _FakeServer implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? body,
      Future<void>? cancel) async {
    final json = {'ok': true, ..._reply(o.path, o.queryParameters)};
    return ResponseBody.fromString(jsonEncode(json), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }
}

Future<void> _loadFonts() async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final f in manifest) {
    final loader = FontLoader(f['family'] as String);
    for (final a in f['fonts'] as List) {
      loader.addFont(rootBundle.load(a['asset'] as String));
    }
    await loader.load();
  }
  // Fonts the phone itself supplies; without them these letters are boxes.
  for (final (family, path) in [
    ('serif', '/System/Library/Fonts/Supplemental/Georgia Bold.ttf'),
  ]) {
    final file = File(path);
    if (!file.existsSync()) continue;
    final bytes = file.readAsBytesSync();
    await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes))))
        .load();
  }
}

Future<void> _settle(WidgetTester tester, [int rounds = 8]) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(milliseconds: 150));
  }
}

final _boundary = GlobalKey();
Rect? _hide;

Future<void> _save(WidgetTester tester, String path, double ratio) async {
  await tester.runAsync(() async {
    final b =
        _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    var image = await b.toImage(pixelRatio: ratio);
    if (_hide case final r?) {
      // Stretch the clean strip just right of the wave over it.
      final from = Rect.fromLTWH(r.right + 2, r.top, 1, r.height);
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec)..drawImage(image, Offset.zero, Paint());
      Rect px(Rect a) => Rect.fromLTRB(
          a.left * ratio, a.top * ratio, a.right * ratio, a.bottom * ratio);
      canvas.drawImageRect(image, px(from), px(r), Paint());
      image = await rec.endRecording().toImage(image.width, image.height);
    }
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File(path)
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFonts();
  });

  testWidgets('screens', (tester) async {
    debugDisableShadows = false;
    const ratio = 2.75;
    tester.view
      ..physicalSize = const Size(1080, 2280)
      ..devicePixelRatio = ratio
      ..padding = const FakeViewPadding(top: 30 * ratio);
    addTearDown(tester.view.reset);
    FlutterSecureStorage.setMockInitialValues({'ecp_session_token': 'demo'});
    SharedPreferences.setMockInitialValues({
      'ecp_onboarding_done': true,
      'ecp_doctors_city_manual':
          jsonEncode({'city': 'Ahmedabad', 'state': 'Gujarat'}),
    });

    final storage = SessionStorage();
    final dio = Dio(BaseOptions(baseUrl: 'https://demo.invalid'))
      ..httpClientAdapter = _FakeServer();
    final router = createAppRouter();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        apiClientProvider
            .overrideWithValue(ApiClient(sessionStorage: storage, dio: dio)),
      ],
      child: RepaintBoundary(
        key: _boundary,
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          routerConfig: router,
        ),
      ),
    ));

    Future<void> shot(String name, [String? route, Object? extra]) async {
      if (route != null) router.go(route, extra: extra);
      await _settle(tester);
      await _save(tester, '$_parts/screen_$name.png', ratio);
    }

    router.go('/home');
    await _settle(tester);
    // The test renderer has no emoji font and would draw the wave as a box.
    final wave = find.text(' 👋');
    if (wave.evaluate().isNotEmpty) _hide = tester.getRect(wave);
    // Past the partner-brand slide, to the app's own.
    await tester.pump(const Duration(seconds: 6));
    await tester.pump();
    await shot('home');
    _hide = null;
    await shot('doctors', '/doctors');
    await shot('doctor', '/doctors/1');
    await shot('book', '/book/1');
    final slot = find.text('10:30 AM');
    if (slot.evaluate().isNotEmpty) {
      await tester.ensureVisible(slot.first);
      await tester.tap(slot.first);
      await shot('book_slot');
      await tester.tap(find.textContaining('Confirm Booking').last);
      await shot('booked');
    }
    await shot('visits', '/appointments');
    for (final n in [3, 2, 1]) {
      _ahead = n;
      await shot('queue$n', '/home');
      await shot('queue$n', '/queue');
    }
    await shot('records', '/records');
    await shot('more', '/more');
    await shot('tips', '/health-tips');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 40));
    debugDisableShadows = true;
  });

  // ------------------------------------------------------------ artwork
  if (Directory(_parts).existsSync()) _artwork();
}

void _artwork() {
  testWidgets('artwork', (tester) async {
    debugDisableShadows = false;
    addTearDown(tester.view.reset);

    Future<void> draw(String path, Size size, Widget child) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(key: _boundary, child: child),
      ));
      await tester.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await tester.pump();
      await _save(tester, path, 1);
    }

    const shots = [
      ('1_home', 'home', 'Your clinic,\nin your pocket'),
      ('2_find_doctors', 'doctors', 'Find doctors\nin your city'),
      ('3_book', 'book_slot', 'Pick a time\nand book'),
      ('4_live_queue', 'queue3', 'See your token\nmove live'),
      ('5_records', 'records', 'Prescriptions and\nreports together'),
      ('6_family', 'more', 'One account\nfor your family'),
      ('7_health_tips', 'tips', 'Simple tips for\neveryday health'),
    ];
    for (final (file, screen, words) in shots) {
      await draw(
        '$_out/phone_screenshots/$file.png',
        const Size(1080, 1920),
        _Backdrop(
          child: Stack(children: [
            Positioned(
              top: 104,
              left: 40,
              right: 40,
              child: _Words(words, 82, align: TextAlign.center),
            ),
            Positioned(
              top: 390,
              left: 130,
              child: _Phone(screen: screen, width: 820),
            ),
          ]),
        ),
      );
    }

    await draw(
      '$_out/feature_graphic_1024x500.png',
      const Size(1024, 500),
      _Backdrop(
        child: Stack(children: [
          Positioned(
              left: 48,
              top: 92,
              child: Image.asset('assets/images/brand/logo_on_dark.png',
                  width: 430)),
          const Positioned(
            left: 76,
            top: 262,
            width: 480,
            child: _Words('Book doctors.\nTrack your turn live.', 36),
          ),
          const Positioned(
              left: 600, top: 60, child: _Phone(screen: 'home', width: 236)),
          const Positioned(
              left: 768, top: 120, child: _Phone(screen: 'queue3', width: 236)),
        ]),
      ),
    );

    // Square and full-bleed: Google Play rounds the corners itself.
    await draw(
      '$_out/app_icon_512.png',
      const Size(512, 512),
      ColoredBox(
        color: Colors.white,
        child: Stack(children: [
          // The same art, larger, fills the corners behind the rounded tile.
          for (final (scale, round) in [(1.3, 0.0), (1.06, 118.0)]) ...[
            if (round > 0)
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 100,
                child: ColoredBox(color: Color(0xFF12805B)),
              ),
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(round),
                child: Transform.scale(
                  scale: scale,
                  child: Image.asset('assets/images/brand/app_icon_1024.png'),
                ),
              ),
            ),
          ],
        ]),
      ),
    );

    // Video layers, 1920x1080. make_video.swift moves and fades them.
    const hd = Size(1920, 1080);
    await draw('$_parts/v_bg.png', hd, const _Backdrop(child: SizedBox()));
    await draw(
      '$_parts/v_logo.png',
      hd,
      Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Image.asset('assets/images/brand/logo_on_dark.png', width: 900),
          const _Words('Your clinic, in your pocket', 54),
        ]),
      ),
    );
    await draw(
      '$_parts/v_end.png',
      hd,
      Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Image.asset('assets/images/brand/logo_on_dark.png', width: 900),
          const _Words('eclinicpro.com', 54),
          const SizedBox(height: 60),
          const _Words(
              'Demo names and records shown. Not a medical device.', 28,
              soft: true),
        ]),
      ),
    );
    const scenes = [
      ('find', 'Find a doctor', 'Search by name, specialty or clinic.'),
      ('book', 'Book a visit', 'Pick a day and a free time.'),
      ('queue', 'Know your turn', 'Watch your token move, live.'),
      ('records', 'Keep your records', 'Prescriptions and lab reports in one place.'),
      ('family', 'Care for family', 'Add your children and parents.'),
    ];
    for (final (name, title, line) in scenes) {
      await draw(
        '$_parts/v_words_$name.png',
        hd,
        Stack(children: [
          Positioned(
            left: 140,
            top: 380,
            width: 940,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Words(title, 96),
                const SizedBox(height: 28),
                _Words(line, 44, soft: true),
              ],
            ),
          ),
        ]),
      );
    }
    for (final s in [
      'doctors', 'doctor', 'book', 'book_slot', 'booked', 'queue3', 'queue2', //
      'queue1', 'records', 'more',
    ]) {
      await draw(
        '$_parts/v_phone_$s.png',
        hd,
        Stack(children: [
          Positioned(
              left: 1130, top: 70, child: _Phone(screen: s, width: 620)),
        ]),
      );
    }
    debugDisableShadows = true;
  });
}

class _Backdrop extends StatelessWidget {
  const _Backdrop({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: AppTokens.light.heroGradient,
          ),
        ),
        child: child,
      );
}

class _Words extends StatelessWidget {
  const _Words(this.text, this.size,
      {this.align = TextAlign.left, this.soft = false});
  final String text;
  final double size;
  final TextAlign align;
  final bool soft;

  @override
  Widget build(BuildContext context) => Text(
        text,
        textAlign: align,
        style: TextStyle(
          fontFamily: soft ? 'Manrope' : 'Sora',
          fontWeight: soft ? FontWeight.w500 : FontWeight.w700,
          fontSize: size,
          height: 1.2,
          color: Colors.white.withValues(alpha: soft ? 0.86 : 1),
        ),
      );
}

/// A plain phone body around one of the captured screens.
class _Phone extends StatelessWidget {
  const _Phone({required this.screen, required this.width});
  final String screen;
  final double width;

  @override
  Widget build(BuildContext context) {
    final edge = width * 0.025;
    return Container(
      width: width,
      padding: EdgeInsets.all(edge),
      decoration: BoxDecoration(
        color: const Color(0xFF101413),
        borderRadius: BorderRadius.circular(width * 0.11),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: width * 0.08,
            offset: Offset(0, width * 0.03),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(width * 0.088),
        child: AspectRatio(
          aspectRatio: 1080 / 2280,
          child: Image.memory(
            File('$_parts/screen_$screen.png').readAsBytesSync(),
            fit: BoxFit.cover,
            filterQuality: FilterQuality.high,
          ),
        ),
      ),
    );
  }
}
