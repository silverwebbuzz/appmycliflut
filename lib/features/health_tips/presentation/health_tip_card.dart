import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_ui.dart';
import '../domain/health_tip.dart';

/// Full-width card for the feed and the saved list.
class HealthTipCardTile extends StatelessWidget {
  const HealthTipCardTile({super.key, required this.tip});

  final HealthTipCard tip;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final meta = [
      'By ${tip.author.name}',
      ...tip.facts,
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => context.push('/health-tips/${tip.slug}'),
          borderRadius: BorderRadius.circular(AppRadii.card),
          child: Ink(
            decoration: t.cardDecoration,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    _Cover(tip: tip, height: 170, topRadius: AppRadii.card),
                    Positioned(left: 10, top: 10, child: _KindPill(label: tip.typeLabel)),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tip.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: kFontHeading,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: t.ink,
                          height: 1.25,
                        ),
                      ),
                      if (tip.summary != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          tip.summary!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: kFontBody,
                            fontSize: 13,
                            color: t.sub,
                            height: 1.4,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              meta.join('  ·  '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: kFontBody,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: t.sub,
                              ),
                            ),
                          ),
                          if (tip.saveCount > 0) ...[
                            AppIcon(AppGlyph.heartFilled, size: 13, color: t.red),
                            const SizedBox(width: 3),
                            Text(
                              '${tip.saveCount}',
                              style: TextStyle(
                                fontFamily: kFontBody,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: t.red,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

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
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => context.push('/health-tips/${tip.slug}'),
          borderRadius: BorderRadius.circular(AppRadii.card),
          child: Ink(
            decoration: t.cardDecoration,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    _Cover(tip: tip, height: 120, topRadius: AppRadii.card),
                    Positioned(left: 8, top: 8, child: _KindPill(label: tip.typeLabel)),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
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
                        style: TextStyle(
                          fontFamily: kFontBody,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: t.sub,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover({required this.tip, required this.height, required this.topRadius});

  final HealthTipCard tip;
  final double height;
  final double topRadius;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final radius = BorderRadius.vertical(top: Radius.circular(topRadius));
    if (tip.coverUrl != null) {
      return ClipRRect(
        borderRadius: radius,
        child: AppNetImage(tip.coverUrl, height: height, width: double.infinity, radius: 0),
      );
    }
    // Quick tips often have no photo: a tinted panel with the type glyph.
    final (bg, fg) = switch (tip.type) {
      HealthTipType.exercise => (t.brandSoft, t.brand),
      HealthTipType.tip => (t.amberSoft, t.amber),
      _ => (t.brandSoft, t.brand),
    };
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(color: bg, borderRadius: radius),
      alignment: Alignment.center,
      child: AppIcon(
        tip.type == HealthTipType.recipe ? AppGlyph.heart : AppGlyph.star,
        size: 32,
        color: fg,
      ),
    );
  }
}

class _KindPill extends StatelessWidget {
  const _KindPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: kFontBody,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Color(0xFF0E0E0F),
        ),
      ),
    );
  }
}
