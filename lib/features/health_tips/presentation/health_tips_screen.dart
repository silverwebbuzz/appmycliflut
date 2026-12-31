import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_result.dart';
import '../../../core/network/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../core/widgets/app_ui.dart';
import '../data/health_tips_repository.dart';
import '../domain/health_tip.dart';
import 'health_tip_card.dart';

/// Health Tips feed — `health_tips.php?action=list`. Public: no sign-in
/// needed to read.
class HealthTipsScreen extends ConsumerStatefulWidget {
  const HealthTipsScreen({super.key});

  @override
  ConsumerState<HealthTipsScreen> createState() => _HealthTipsScreenState();
}

/// Segment value: null = all types.
typedef _TypeFilter = HealthTipType?;

class _HealthTipsScreenState extends ConsumerState<HealthTipsScreen> {
  final _search = TextEditingController();

  _TypeFilter _type;
  ({String slug, String name, String group})? _tag;
  List<({String slug, String name, String group})> _tags = const [];

  List<HealthTipCard> _items = const [];
  int _page = 1;
  bool _hasMore = false;
  bool _loadingMore = false;
  int _request = 0;
  ApiFailure<Object?>? _failure;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
    _loadTags();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadTags() async {
    final r = await ref
        .read(apiClientProvider)
        .get('/health_tips.php', queryParameters: {'action': 'tags'});
    if (!mounted) return;
    if (r case ApiSuccess(:final value)) {
      final raw = value['tags'];
      if (raw is List) {
        setState(() {
          _tags = raw
              .whereType<Map>()
              .map((e) => (
                    slug: (e['slug'] ?? '').toString(),
                    name: (e['name'] ?? '').toString(),
                    group: (e['group'] ?? '').toString(),
                  ))
              .toList();
        });
      }
    }
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _failure = null;
    });
    final r = await ref.read(healthTipsRepositoryProvider).list(
          type: _type,
          tag: _tag?.slug,
          q: _search.text,
        );
    // Ignore a late answer for a filter that has since been changed.
    if (!mounted || request != _request) return;
    setState(() {
      _loading = false;
      switch (r) {
        case ApiSuccess(:final value):
          _items = value.items;
          _page = value.page;
          _hasMore = value.hasMore;
        case ApiFailure():
          _failure = r;
      }
    });
  }

  Future<void> _loadMore() async {
    if (_loadingMore) return;
    final request = _request;
    setState(() => _loadingMore = true);
    final r = await ref.read(healthTipsRepositoryProvider).list(
          type: _type,
          tag: _tag?.slug,
          q: _search.text,
          page: _page + 1,
        );
    if (!mounted) return;
    if (request != _request) {
      setState(() => _loadingMore = false);
      return;
    }
    setState(() {
      _loadingMore = false;
      if (r case ApiSuccess(:final value)) {
        _items = [..._items, ...value.items];
        _page = value.page;
        _hasMore = value.hasMore;
      } else {
        showAppSnack(context, 'Could not load more. Please try again.');
      }
    });
  }

  /// Tags that suit the chosen type (exercise → focus; recipe → diet/meal/goal).
  List<({String slug, String name, String group})> get _visibleTags {
    final groups = switch (_type) {
      HealthTipType.exercise => const {'focus'},
      HealthTipType.recipe => const {'diet', 'meal', 'goal'},
      _ => const {'diet', 'meal', 'goal', 'focus'},
    };
    return _tags.where((t) => groups.contains(t.group)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;

    return AppSubPage(
      title: 'Wellness Hub',
      subtitle: 'Health tips',
      fallbackRoute: '/home',
      onRefresh: _load,
      actions: [
        AppCircleButton(
          glyph: AppGlyph.bookmark,
          tooltip: 'Saved tips',
          color: t.brand,
          onTap: () => context.push('/health-tips/saved'),
        ),
      ],
      children: [
        Text(
          'Recipes, exercises and everyday habits from contributors we '
          'trust — every post is reviewed by our team.',
          style: text.bodySmall,
        ),
        const SizedBox(height: 14),
        AppSearchBar(
          controller: _search,
          hint: 'Search recipes, exercises, tips',
          onSubmitted: (_) => _load(),
          onChanged: (_) => setState(() {}),
          trailing: _search.text.isEmpty
              ? null
              : IconButton(
                  icon: AppIcon(AppGlyph.close, color: t.sub, size: 16),
                  onPressed: () {
                    _search.clear();
                    _load();
                  },
                ),
        ),
        const SizedBox(height: 12),
        AppSegmented<_TypeFilter>(
          values: const [null, HealthTipType.recipe, HealthTipType.exercise, HealthTipType.tip],
          value: _type,
          labelOf: (v) => v?.plural ?? 'All',
          onChanged: (v) {
            setState(() {
              _type = v;
              // Drop a tag that doesn't belong to the new type.
              if (_tag != null && !_visibleTags.contains(_tag)) _tag = null;
            });
            _load();
          },
        ),
        if (_visibleTags.isNotEmpty) ...[
          const SizedBox(height: 12),
          AppChoiceChips<({String slug, String name, String group})>(
            options: _visibleTags,
            selected: _tag,
            labelOf: (tg) => tg.name,
            scroll: true,
            onSelected: (tg) {
              setState(() => _tag = tg);
              _load();
            },
          ),
        ],
        const SizedBox(height: 16),
        if (_loading)
          const AppLoadingView()
        else if (_failure != null)
          AppFailureView(failure: _failure!, onRetry: _load)
        else if (_items.isEmpty)
          AppPlaceholder(
            icon: AppGlyph.heart,
            title: _search.text.isNotEmpty || _tag != null
                ? 'Nothing matches yet'
                : 'Coming soon',
            message: _search.text.isNotEmpty || _tag != null
                ? 'Try a different search or filter.'
                : 'Our first recipes and tips are being reviewed. Check back soon.',
          )
        else ...[
          for (final tip in _items) HealthTipCardTile(tip: tip),
          if (_hasMore)
            Center(
              child: TextButton(
                onPressed: _loadingMore ? null : _loadMore,
                child: Text(_loadingMore ? 'Loading…' : 'Load more'),
              ),
            ),
        ],
      ],
    );
  }
}
