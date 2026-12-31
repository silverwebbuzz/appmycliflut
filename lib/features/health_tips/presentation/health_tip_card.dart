import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_ui.dart';
import '../domain/health_tip.dart';

/// Feed and saved-list card, after the Stitch "Wellness Hub" article card:
/// inset cover, a soft type pill with the first fact in mono, title and
/// summary. Quick tips without a photo render as a compact row instead
/// (the design's "Quick health tips" list).
class HealthTipCardTile extends StatelessWidget {
  const HealthTipCardTile({super.key, required this.tip, this.onReturned});

  final HealthTipCard tip;

  /// Called after the detail page closes (the saved list reloads, since
  /// the tip may have been unsaved there).
  final VoidCallback? onReturned;

  Future<void> _open(BuildContext context) async {
    await context.push('/health-tips/${tip.slug}');
    onReturned?.call();
  }

  @override
  Widget build(BuildContext context) {
    if (tip.coverUrl == null) return _QuickTipRow(tip: tip, onTap: () => _open(context));

    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final fact = tip.facts.isNotEmpty ? tip.facts.first : null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        onTap: () => _open(context),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Cover(tip: tip, height: 170),
            const SizedBox(height: 12),
            Row(
              children: [
                _KindPill(label: tip.typeLabel),
                const Spacer(),
                if (fact != null)
                  Flexible(
                    child: Text(
                      fact,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.mono(size: 12.5, color: t.sub),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              tip.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: text.titleLarge?.copyWith(height: 1.25),
            ),
            const SizedBox(height: 6),
            Text(
              [
                'By ${tip.author.name}',
                if (tip.summary != null) tip.summary!,
              ].join(' • '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: text.bodyMedium?.copyWith(color: t.sub, height: 1.4),
            ),
            if (tip.saveCount > 0) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  AppIcon(AppGlyph.heartFilled, size: 14, color: t.red),
                  const SizedBox(width: 4),
                  Text(
                    '${tip.saveCount} saved',
                    style: TextStyle(
                      fontFamily: kFontBody,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: t.red,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _QuickTipRow extends StatelessWidget {
  const _QuickTipRow({required this.tip, required this.onTap});

  final HealthTipCard tip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final (glyph, tone) = _look(tip.type);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppIconTile(glyph, tone: tone, size: 44),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tip.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tip.summary ??
                        [
                          'By ${tip.author.name}',
                          ...tip.facts,
                        ].join(' • '),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(height: 1.4),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

(AppGlyph, AppTone) _look(HealthTipType? type) => switch (type) {
      HealthTipType.exercise => (AppGlyph.walk, AppTone.ok),
      HealthTipType.tip => (AppGlyph.water, AppTone.info),
      _ => (AppGlyph.spa, AppTone.brand),
    };

/// Compact tile for the Home strip (fixed width, horizontal list).
class HealthTipMiniTile extends StatelessWidget {
  const HealthTipMiniTile({super.key, required this.tip, this.width = 200});

  final HealthTipCard tip;
  final double width;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return SizedBox(
      width: width,
      child: AppCard(
        onTap: () => context.push('/health-tips/${tip.slug}'),
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Cover(tip: tip, height: 104),
            const SizedBox(height: 10),
            _KindPill(label: tip.typeLabel),
            const SizedBox(height: 6),
            Text(
              tip.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: kFontBody,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: t.ink,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              tip.facts.isNotEmpty ? tip.facts.first : 'By ${tip.author.name}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              // Mono is for figures ("5 min read"); the author is a name.
              style: tip.facts.isNotEmpty
                  ? AppText.mono(size: 11.5, color: t.sub)
                  : TextStyle(
                      fontFamily: kFontBody,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: t.sub,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover({required this.tip, required this.height});

  final HealthTipCard tip;
  final double height;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final radius = BorderRadius.circular(AppRadii.md);
    if (tip.coverUrl != null) {
      return ClipRRect(
        borderRadius: radius,
        child: AppNetImage(tip.coverUrl, height: height, width: double.infinity, radius: 0),
      );
    }
    // Quick tips often have no photo: a tinted panel with the type glyph.
    final (glyph, tone) = _look(tip.type);
    final (bg, fg) = toneColors(t, tone);
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(color: bg, borderRadius: radius),
      alignment: Alignment.center,
      child: AppIcon(glyph, size: 32, color: fg),
    );
  }
}

class _KindPill extends StatelessWidget {
  const _KindPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: t.brandSoft,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: kFontBody,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: t.isDark ? t.brand : t.brandDeep,
        ),
      ),
    );
  }
}
