import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_result.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../core/widgets/app_ui.dart';
import '../data/points_providers.dart';
import '../data/store_repository.dart';
import '../domain/store_models.dart';
import 'shop_widgets.dart';

/// Shop tab — `store.php?action=home`.
///
/// Every home section can come back empty; empty ones are hidden. Tiles
/// open listings by scope (need, goal, brand, seller) exactly as the
/// website's store does.
class ShopScreen extends ConsumerStatefulWidget {
  const ShopScreen({super.key});

  @override
  ConsumerState<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends ConsumerState<ShopScreen> {
  ApiResult<StoreHome>? _result;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final r = await ref.read(storeRepositoryProvider).home();
    if (mounted) setState(() => _result = r);
  }

  void _runSearch(String q) {
    final text = q.trim();
    if (text.isEmpty) return;
    context.push(ListingQuery(scope: 'search', q: text).location);
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: _load,
          child: AppTabPage(
            title: 'Health Store',
            subtitle: 'Vitamins, devices & everyday care',
            actions: const [CartButton()],
            header: AppSearchBar(
              controller: _search,
              hint: 'Search medicines, vitamins, devices',
              onSubmitted: _runSearch,
            ),
            children: [
              ...switch (r) {
                null => const [AppLoadingView()],
                ApiFailure(:final error) when error == 'store_unavailable' => [
                    const AppPlaceholder(
                      icon: AppGlyph.cart,
                      title: 'The shop is closed for now',
                      message: 'Please check back soon.',
                    ),
                  ],
                ApiFailure() => [AppFailureView(failure: r, onRetry: _load)],
                ApiSuccess(:final value) => _sections(context, value),
              },
              // Clearance for the floating cart bar.
              const SizedBox(height: 70),
            ],
          ),
        ),
        const Positioned(
          left: 16,
          right: 16,
          bottom: 16,
          child: FloatingCartBar(),
        ),
      ],
    );
  }

  List<Widget> _sections(BuildContext context, StoreHome h) {
    return [
      const _RxCard(),
      const SizedBox(height: 16),
      _CategoryChips(goals: h.goals),
      const SizedBox(height: 6),
      if (h.banners.isNotEmpty) ...[
        const SizedBox(height: 10),
        PromoBannerCarousel(banners: h.banners),
        const SizedBox(height: 4),
      ],
      if (h.needs.isNotEmpty) ...[
        AppSectionLabel(
          'Shop by need',
          trailing: _LinkText(
            'All categories',
            onTap: () => context.push('/shop/categories'),
          ),
        ),
        SizedBox(
          height: 118,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: h.needs.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) => _NeedTile(tile: h.needs[i]),
          ),
        ),
      ] else
        Align(
          alignment: Alignment.centerLeft,
          child: _LinkText(
            'Browse all categories →',
            onTap: () => context.push('/shop/categories'),
          ),
        ),
      if (h.featured.isNotEmpty) ...[
        const AppSectionLabel('Featured'),
        ProductGrid(products: h.featured),
      ],
      if (h.newArrivals.isNotEmpty) ...[
        const AppSectionLabel('New arrivals'),
        ProductStrip(products: h.newArrivals),
      ],
      if (h.brands.isNotEmpty) ...[
        const AppSectionLabel('Brands'),
        _TileChips(tiles: h.brands),
      ],
      if (h.sellers.isNotEmpty) ...[
        const AppSectionLabel('Sellers'),
        AppGroup(
          children: [
            for (final (i, s) in h.sellers.indexed)
              AppGroupRow(
                label: s.label,
                sub: s.count == null ? null : '${s.count} ${s.count == 1 ? 'product' : 'products'}',
                leading: AppNetImage(s.image, width: 34, height: 34),
                last: i == h.sellers.length - 1,
                onTap: () => context.push(
                  ListingQuery(scope: 'seller', slug: s.slug).location,
                ),
              ),
          ],
        ),
      ],
      const AppSectionLabel('Your shopping'),
      AppGroup(
        children: [
          AppGroupRow(
            label: 'My orders',
            onTap: () => context.push('/shop/orders'),
          ),
          if (ref.watch(pointsEntryVisibleProvider))
            AppGroupRow(
              label: 'Points & Refer',
              onTap: () => context.push('/shop/points'),
            ),
          AppGroupRow(
            label: 'Wishlist',
            last: true,
            onTap: () => context.push('/shop/wishlist'),
          ),
        ],
      ),
    ];
  }
}

/// The design's "Have a prescription?" banner. The store has no Rx-upload
/// order flow, so it files the prescription in the patient's records,
/// which is what the app can really do.
class _RxCard extends StatelessWidget {
  const _RxCard();

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Container(
      decoration: t.heroDecoration(radius: AppRadii.card),
      padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Have a prescription?',
                  style: TextStyle(
                    fontFamily: kFontBody,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColorsLight.onBrand,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Save it to My Health so it is handy while you shop.',
                  style: TextStyle(
                    fontFamily: kFontBody,
                    fontSize: 12.5,
                    height: 1.35,
                    fontWeight: FontWeight.w500,
                    color: AppColorsLight.onBrand.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Material(
            color: AppColorsLight.accent,
            borderRadius: BorderRadius.circular(AppRadii.md),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadii.md),
              onTap: () => context.push('/records/rx/new'),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Text(
                  'Upload Rx',
                  style: TextStyle(
                    fontFamily: kFontBody,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: t.isDark ? t.onAccent : AppColorsLight.onMint,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "All Products · Vitamins · Devices…" chips: the first opens the full
/// category list, the rest are the store's health goals.
class _CategoryChips extends StatelessWidget {
  const _CategoryChips({required this.goals});

  final List<StoreTile> goals;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    Widget chip(String label, bool filled, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Material(
            color: filled ? t.brand : t.card,
            shape: StadiumBorder(
              side: BorderSide(color: filled ? t.brand : t.fieldLine),
            ),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: onTap,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Text(
                  label,
                  style: TextStyle(
                    fontFamily: kFontBody,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: filled ? t.onBrand : t.ink,
                  ),
                ),
              ),
            ),
          ),
        );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          chip('All Products', true, () => context.push('/shop/categories')),
          for (final g in goals)
            chip(
              g.label,
              false,
              () => context.push(
                ListingQuery(scope: g.scope, slug: g.slug).location,
              ),
            ),
        ],
      ),
    );
  }
}

class _LinkText extends StatelessWidget {
  const _LinkText(this.text, {required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Text(
        text,
        style: TextStyle(
          fontFamily: kFontBody,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppTokens.of(context).brand,
        ),
      ),
    );
  }
}

class _NeedTile extends StatelessWidget {
  const _NeedTile({required this.tile});

  final StoreTile tile;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return GestureDetector(
      onTap: () => context.push(
        ListingQuery(scope: tile.scope, slug: tile.slug).location,
      ),
      child: Container(
        width: 100,
        decoration: t.cardDecoration,
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            AppNetImage(tile.image, height: 58, width: double.infinity),
            const SizedBox(height: 8),
            Text(
              tile.label,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: kFontBody,
                fontSize: 11,
                height: 1.25,
                fontWeight: FontWeight.w700,
                color: t.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TileChips extends StatelessWidget {
  const _TileChips({required this.tiles});

  final List<StoreTile> tiles;

  @override
  Widget build(BuildContext context) {
    return AppChoiceChips<StoreTile>(
      options: tiles,
      selected: null,
      scroll: true,
      labelOf: (s) => s.label,
      onSelected: (s) {
        if (s != null) {
          context.push(ListingQuery(scope: s.scope, slug: s.slug).location);
        }
      },
    );
  }
}
