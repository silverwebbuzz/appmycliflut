// Health Tips: parses the health_tips.php payloads and pumps the feed, post
// and saved screens against a stubbed API (phone width) to catch layout
// overflows. Payload shapes mirror api/mobile/v1/health_tips.php.
import 'package:eclinicpro_patient/core/network/api_client.dart';
import 'package:eclinicpro_patient/core/network/api_result.dart';
import 'package:eclinicpro_patient/core/network/providers.dart';
import 'package:eclinicpro_patient/core/storage/session_storage.dart';
import 'package:eclinicpro_patient/core/theme/app_theme.dart';
import 'package:eclinicpro_patient/features/health_tips/domain/health_tip.dart';
import 'package:eclinicpro_patient/features/health_tips/presentation/health_tip_detail_screen.dart';
import 'package:eclinicpro_patient/features/health_tips/presentation/health_tips_screen.dart';
import 'package:eclinicpro_patient/features/health_tips/presentation/saved_health_tips_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _card(int id, String type, {String? cover}) => {
      'id': id,
      'slug': 'post-$id',
      'type': type,
      'type_label': {'recipe': 'Recipe', 'exercise': 'Exercise', 'tip': 'Quick tip'}[type],
      'title': 'Roasted chana protein chilla with a rather long title that wraps',
      'summary': 'Crispy savoury pancakes made with roasted chana flour, oats and veggies — ready in 20 minutes.',
      'cover_url': cover,
      'author': {'name': 'Pooja Dhodapkar', 'slug': 'pooja'},
      'total_minutes': type == 'recipe' ? 20 : null,
      'protein_g': type == 'recipe' ? 18.0 : null,
      'duration_minutes': type == 'exercise' ? 10 : null,
      'difficulty': type == 'exercise' ? 'easy' : null,
      'save_count': 12,
      'published_at': '2026-10-09T10:00:00+05:30',
    };

final Map<String, dynamic> _detail = {
  'id': 1,
  'slug': 'post-1',
  'type': 'recipe',
  'type_label': 'Recipe',
  'title': 'Roasted chana protein chilla',
  'summary': 'Crispy savoury pancakes — ready in 20 minutes.',
  'body': 'My go-to breakfast on busy mornings.\nSwap the onion for carrot to make it Jain-friendly.',
  'images': <String>[],
  'video': {'kind': 'instagram', 'url': 'https://www.instagram.com/reel/ABC123/'},
  'recipe': {'servings': 2, 'prep_minutes': 10, 'cook_minutes': 0, 'protein_g': 18.5, 'calories_kcal': 240},
  'exercise': null,
  'ingredients': [
    {'quantity': '1 cup', 'item': 'roasted chana, ground'},
    {'quantity': null, 'item': 'salt to taste'},
  ],
  'steps': ['Mix everything.', 'Cook 2–3 minutes per side until golden. Serve hot with mint chutney.'],
  'tags': [
    {'slug': 'vegetarian', 'name': 'Vegetarian'},
    {'slug': 'high-protein', 'name': 'High protein'},
  ],
  'author': {
    'name': 'Pooja Dhodapkar',
    'slug': 'pooja',
    'headline': 'Protein-rich vegetarian recipes',
    'avatar_url': null,
    'instagram': 'paushtikpalette',
  },
  'save_count': 12,
  'saved': false,
  'can_save': true,
  'published_at': '2026-10-09T10:00:00+05:30',
  'web_url': 'https://eclinicpro.com/health-tips/post-1',
  'disclaimer': 'General wellness information — not medical advice.',
};

/// Answers health_tips.php actions from fixtures; never touches the network.
class _FakeApi extends ApiClient {
  _FakeApi({this.signedIn = true}) : super(sessionStorage: SessionStorage());

  final bool signedIn;
  bool saved = false;

  @override
  Future<ApiResult<Map<String, dynamic>>> get(String path, {Map<String, dynamic>? queryParameters}) async {
    final action = queryParameters?['action'];
    return switch (action) {
      'list' => ApiSuccess({
          'ok': true,
          'items': [_card(1, 'recipe'), _card(2, 'exercise'), _card(3, 'tip')],
          'total': 30,
          'page': 1,
          'per_page': 24,
          'has_more': true,
        }),
      'saved' when !signedIn => const ApiFailure(error: 'login_required', statusCode: 401),
      'saved' => ApiSuccess({'ok': true, 'items': [_card(1, 'recipe')], 'total': 1, 'page': 1, 'per_page': 24, 'has_more': false}),
      'detail' => ApiSuccess({'ok': true, 'tip': _detail}),
      'tags' => const ApiSuccess({
          'ok': true,
          'tags': [
            {'slug': 'vegetarian', 'name': 'Vegetarian', 'group': 'diet'},
            {'slug': 'breakfast', 'name': 'Breakfast', 'group': 'meal'},
            {'slug': 'strength', 'name': 'Strength', 'group': 'focus'},
          ],
        }),
      _ => const ApiFailure(error: 'unknown_action'),
    };
  }

  @override
  Future<ApiResult<Map<String, dynamic>>> post(String path,
      {Map<String, dynamic>? data, Map<String, dynamic>? queryParameters}) async {
    if (!signedIn) return const ApiFailure(error: 'login_required', statusCode: 401);
    saved = !saved;
    return ApiSuccess({'ok': true, 'saved': saved, 'count': saved ? 13 : 12});
  }
}

Future<void> _pump(WidgetTester tester, Widget screen, _FakeApi api) async {
  tester.view.physicalSize = const Size(360 * 3, 780 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [apiClientProvider.overrideWithValue(api)],
      child: MaterialApp(theme: AppTheme.light, home: screen),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('parsing', () {
    test('card facts', () {
      final r = HealthTipCard.fromJson(_card(1, 'recipe'));
      expect(r.type, HealthTipType.recipe);
      expect(r.facts, ['20 min', '~18 g protein']);
      final e = HealthTipCard.fromJson(_card(2, 'exercise'));
      expect(e.facts, ['10 min', 'Easy']);
    });

    test('detail', () {
      final d = HealthTip.fromJson(_detail);
      expect(d.ingredients.length, 2);
      expect(d.ingredients[1].quantity, isNull);
      expect(d.steps.length, 2);
      expect(d.tags, ['Vegetarian', 'High protein']);
      expect(d.videoKind, 'instagram');
      expect(d.facts.map((f) => f.label), ['Prep', 'Cook', 'Serves', 'Protein', 'Energy']);
      expect(d.facts[1].value, 'No cooking');
      expect(d.facts[3].value, '~18.5 g / serving');
    });

    test('minutes', () {
      expect(formatMinutes(25), '25 min');
      expect(formatMinutes(60), '1 hr');
      expect(formatMinutes(70), '1 hr 10 min');
    });
  });

  group('screens (360px wide)', () {
    testWidgets('feed renders cards, filters and load more', (tester) async {
      await _pump(tester, const HealthTipsScreen(), _FakeApi());
      expect(find.text('Health tips'), findsOneWidget);
      expect(find.text('Recipes'), findsOneWidget);
      expect(find.text('Vegetarian'), findsOneWidget);
      expect(find.textContaining('Roasted chana'), findsWidgets);
      await tester.scrollUntilVisible(find.text('Load more'), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text('Load more'), findsOneWidget);
    });

    testWidgets('post renders and save toggles', (tester) async {
      final api = _FakeApi();
      await _pump(tester, const HealthTipDetailScreen(slug: 'post-1'), api);
      expect(find.text('Roasted chana protein chilla'), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Saved'), findsOneWidget);
      expect(find.text('13 people saved this'), findsOneWidget);
      await tester.dragUntilVisible(find.text('METHOD'), find.byType(ListView).first, const Offset(0, -300));
      await tester.dragUntilVisible(find.textContaining('@paushtikpalette'), find.byType(ListView).first, const Offset(0, -300));
      expect(find.textContaining('@paushtikpalette'), findsOneWidget);
    });

    testWidgets('signed-out save asks to sign in', (tester) async {
      await _pump(tester, const HealthTipDetailScreen(slug: 'post-1'), _FakeApi(signedIn: false));
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Sign in to continue'), findsOneWidget);
    });

    testWidgets('saved list signed in', (tester) async {
      await _pump(tester, const SavedHealthTipsScreen(), _FakeApi());
      expect(find.textContaining('Roasted chana'), findsOneWidget);
    });

    testWidgets('saved list signed out', (tester) async {
      await _pump(tester, const SavedHealthTipsScreen(), _FakeApi(signedIn: false));
      expect(find.text('Sign in required'), findsOneWidget);
    });
  });
}
