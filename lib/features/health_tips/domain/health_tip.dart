/// Health Tips — recipes, exercises and quick tips from invited contributors,
/// reviewed by eClinicPro before publishing. Shapes match
/// `api/mobile/v1/health_tips.php`.
library;

enum HealthTipType {
  recipe('recipe', 'Recipes'),
  exercise('exercise', 'Exercises'),
  tip('tip', 'Quick tips');

  const HealthTipType(this.slug, this.plural);

  final String slug;
  final String plural;

  static HealthTipType? fromSlug(String? s) {
    for (final t in values) {
      if (t.slug == s) return t;
    }
    return null;
  }
}

int? _int(Object? v) => v is int ? v : (v is num ? v.toInt() : null);
double? _double(Object? v) => v is num ? v.toDouble() : null;
String? _str(Object? v) => v?.toString();

/// "25 min", "1 hr 10 min".
String formatMinutes(int minutes) {
  if (minutes < 60) return '$minutes min';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return m == 0 ? '$h hr' : '$h hr $m min';
}

/// "18 g" / "4.5 g" — no trailing ".0".
String formatGrams(double g) =>
    '${g == g.roundToDouble() ? g.toInt() : g.toStringAsFixed(1)} g';

class HealthTipAuthor {
  const HealthTipAuthor({
    required this.name,
    required this.slug,
    this.headline,
    this.avatarUrl,
    this.instagram,
  });

  final String name;
  final String slug;
  final String? headline;
  final String? avatarUrl;
  final String? instagram;

  factory HealthTipAuthor.fromJson(Map<String, dynamic> j) => HealthTipAuthor(
        name: (j['name'] ?? '').toString(),
        slug: (j['slug'] ?? '').toString(),
        headline: _str(j['headline']),
        avatarUrl: _str(j['avatar_url']),
        instagram: _str(j['instagram']),
      );
}

/// List tile.
class HealthTipCard {
  const HealthTipCard({
    required this.id,
    required this.slug,
    required this.type,
    required this.typeLabel,
    required this.title,
    required this.author,
    this.summary,
    this.coverUrl,
    this.totalMinutes,
    this.proteinG,
    this.durationMinutes,
    this.difficulty,
    this.saveCount = 0,
  });

  final int id;
  final String slug;
  final HealthTipType? type;
  final String typeLabel;
  final String title;
  final String? summary;
  final String? coverUrl;
  final HealthTipAuthor author;
  final int? totalMinutes;
  final double? proteinG;
  final int? durationMinutes;
  final String? difficulty;
  final int saveCount;

  /// Short facts for the tile: "20 min · ~18 g protein" / "10 min · Easy".
  List<String> get facts => [
        if (type == HealthTipType.recipe && (totalMinutes ?? 0) > 0)
          formatMinutes(totalMinutes!),
        if (type == HealthTipType.recipe && proteinG != null)
          '~${formatGrams(proteinG!)} protein',
        if (type == HealthTipType.exercise && (durationMinutes ?? 0) > 0)
          formatMinutes(durationMinutes!),
        if (type == HealthTipType.exercise && difficulty != null)
          _capitalise(difficulty!),
      ];

  factory HealthTipCard.fromJson(Map<String, dynamic> j) => HealthTipCard(
        id: _int(j['id']) ?? 0,
        slug: (j['slug'] ?? '').toString(),
        type: HealthTipType.fromSlug(_str(j['type'])),
        typeLabel: (j['type_label'] ?? '').toString(),
        title: (j['title'] ?? '').toString(),
        summary: _str(j['summary']),
        coverUrl: _str(j['cover_url']),
        author: HealthTipAuthor.fromJson(
          j['author'] is Map ? Map<String, dynamic>.from(j['author'] as Map) : const {},
        ),
        totalMinutes: _int(j['total_minutes']),
        proteinG: _double(j['protein_g']),
        durationMinutes: _int(j['duration_minutes']),
        difficulty: _str(j['difficulty']),
        saveCount: _int(j['save_count']) ?? 0,
      );
}

class HealthTipPage {
  const HealthTipPage({
    required this.items,
    required this.total,
    required this.page,
    required this.hasMore,
  });

  final List<HealthTipCard> items;
  final int total;
  final int page;
  final bool hasMore;

  factory HealthTipPage.fromJson(Map<String, dynamic> j) {
    final raw = j['items'];
    return HealthTipPage(
      items: raw is List
          ? raw
              .whereType<Map>()
              .map((e) => HealthTipCard.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
      total: _int(j['total']) ?? 0,
      page: _int(j['page']) ?? 1,
      hasMore: j['has_more'] == true,
    );
  }
}

class HealthTipIngredient {
  const HealthTipIngredient({required this.item, this.quantity});

  final String? quantity;
  final String item;
}

/// One fact row in the detail screen ("Prep" → "10 min").
typedef HealthTipFact = ({String label, String value});

/// Full post.
class HealthTip {
  const HealthTip({
    required this.id,
    required this.slug,
    required this.type,
    required this.typeLabel,
    required this.title,
    required this.author,
    required this.images,
    required this.ingredients,
    required this.steps,
    required this.tags,
    required this.facts,
    required this.saveCount,
    required this.saved,
    required this.canSave,
    required this.webUrl,
    required this.disclaimer,
    this.summary,
    this.body,
    this.videoUrl,
    this.videoKind,
    this.precautions,
    this.publishedAt,
  });

  final int id;
  final String slug;
  final HealthTipType? type;
  final String typeLabel;
  final String title;
  final String? summary;
  final String? body;
  final List<String> images;
  final String? videoUrl;

  /// `instagram` | `youtube`.
  final String? videoKind;
  final List<HealthTipIngredient> ingredients;
  final List<String> steps;
  final List<String> tags;
  final List<HealthTipFact> facts;
  final String? precautions;
  final HealthTipAuthor author;
  final int saveCount;
  final bool saved;
  final bool canSave;
  final String webUrl;
  final String disclaimer;
  final DateTime? publishedAt;

  factory HealthTip.fromJson(Map<String, dynamic> j) {
    Map<String, dynamic>? map(Object? v) =>
        v is Map ? Map<String, dynamic>.from(v) : null;

    final recipe = map(j['recipe']);
    final exercise = map(j['exercise']);
    final video = map(j['video']);

    final facts = <HealthTipFact>[];
    if (recipe != null) {
      final prep = _int(recipe['prep_minutes']);
      final cook = _int(recipe['cook_minutes']);
      final serves = _int(recipe['servings']);
      final protein = _double(recipe['protein_g']);
      final kcal = _int(recipe['calories_kcal']);
      if (prep != null) facts.add((label: 'Prep', value: prep == 0 ? '—' : formatMinutes(prep)));
      if (cook != null) facts.add((label: 'Cook', value: cook == 0 ? 'No cooking' : formatMinutes(cook)));
      if (serves != null) facts.add((label: 'Serves', value: '$serves'));
      if (protein != null) facts.add((label: 'Protein', value: '~${formatGrams(protein)} / serving'));
      if (kcal != null) facts.add((label: 'Energy', value: '~$kcal kcal / serving'));
    }
    if (exercise != null) {
      final mins = _int(exercise['duration_minutes']);
      final level = _str(exercise['difficulty']);
      if (mins != null) facts.add((label: 'Duration', value: formatMinutes(mins)));
      if (level != null) facts.add((label: 'Level', value: _capitalise(level)));
      for (final (key, label) in [
        ('reps_sets', 'Reps / sets'),
        ('equipment', 'Equipment'),
        ('body_area', 'Body area'),
      ]) {
        final v = _str(exercise[key]);
        if (v != null && v.isNotEmpty) facts.add((label: label, value: v));
      }
    }

    final rawIngredients = j['ingredients'];
    final rawSteps = j['steps'];
    final rawImages = j['images'];
    final rawTags = j['tags'];

    return HealthTip(
      id: _int(j['id']) ?? 0,
      slug: (j['slug'] ?? '').toString(),
      type: HealthTipType.fromSlug(_str(j['type'])),
      typeLabel: (j['type_label'] ?? '').toString(),
      title: (j['title'] ?? '').toString(),
      summary: _str(j['summary']),
      body: _str(j['body']),
      images: rawImages is List ? rawImages.map((e) => e.toString()).toList() : const [],
      videoUrl: _str(video?['url']),
      videoKind: _str(video?['kind']),
      ingredients: rawIngredients is List
          ? rawIngredients.whereType<Map>().map((e) {
              final m = Map<String, dynamic>.from(e);
              return HealthTipIngredient(
                quantity: _str(m['quantity']),
                item: (m['item'] ?? '').toString(),
              );
            }).toList()
          : const [],
      steps: rawSteps is List ? rawSteps.map((e) => e.toString()).toList() : const [],
      tags: rawTags is List
          ? rawTags.whereType<Map>().map((e) => (e['name'] ?? '').toString()).toList()
          : const [],
      facts: facts,
      precautions: _str(exercise?['precautions']),
      author: HealthTipAuthor.fromJson(map(j['author']) ?? const {}),
      saveCount: _int(j['save_count']) ?? 0,
      saved: j['saved'] == true,
      canSave: j['can_save'] == true,
      webUrl: (j['web_url'] ?? '').toString(),
      disclaimer: (j['disclaimer'] ?? '').toString(),
      publishedAt: DateTime.tryParse((j['published_at'] ?? '').toString()),
    );
  }

  HealthTip copyWith({bool? saved, int? saveCount}) => HealthTip(
        id: id,
        slug: slug,
        type: type,
        typeLabel: typeLabel,
        title: title,
        summary: summary,
        body: body,
        images: images,
        videoUrl: videoUrl,
        videoKind: videoKind,
        ingredients: ingredients,
        steps: steps,
        tags: tags,
        facts: facts,
        precautions: precautions,
        author: author,
        saveCount: saveCount ?? this.saveCount,
        saved: saved ?? this.saved,
        canSave: canSave,
        webUrl: webUrl,
        disclaimer: disclaimer,
        publishedAt: publishedAt,
      );
}

String _capitalise(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
