import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/api_result.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_ui.dart';
import '../data/health_tips_repository.dart';
import '../domain/health_tip.dart';

/// One Health Tips post — `health_tips.php?action=detail&slug=`.
class HealthTipDetailScreen extends ConsumerStatefulWidget {
  const HealthTipDetailScreen({super.key, required this.slug});

  final String slug;

  @override
  ConsumerState<HealthTipDetailScreen> createState() => _HealthTipDetailScreenState();
}

class _HealthTipDetailScreenState extends ConsumerState<HealthTipDetailScreen> {
  ApiResult<HealthTip>? _result;
  bool _saving = false;
  int _imageIndex = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await ref.read(healthTipsRepositoryProvider).detail(widget.slug);
    if (mounted) setState(() => _result = r);
  }

  Future<void> _toggleSave(HealthTip tip) async {
    setState(() => _saving = true);
    final r = await ref.read(healthTipsRepositoryProvider).toggleSave(tip.id);
    if (!mounted) return;
    setState(() => _saving = false);
    switch (r) {
      case ApiSuccess(:final value):
        setState(() => _result = ApiSuccess(tip.copyWith(saved: value.saved, saveCount: value.count)));
        showAppSnack(context, value.saved ? 'Saved to your health tips' : 'Removed from saved');
      case ApiFailure(:final isLoginRequired):
        if (isLoginRequired) {
          promptSignIn(context, reason: 'Sign in to save health tips.');
        } else {
          showAppSnack(context, friendlyMessage(r));
        }
    }
  }

  Future<void> _open(String url) async {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    final tip = r is ApiSuccess<HealthTip> ? r.value : null;
    final t = AppTokens.of(context);

    return AppSubPage(
      title: tip?.typeLabel ?? 'Health tip',
      fallbackRoute: '/health-tips',
      onRefresh: _load,
      actions: [
        if (tip != null)
          IconButton(
            tooltip: 'Share',
            icon: Icon(Icons.ios_share_rounded, color: t.ink, size: 20),
            onPressed: () => SharePlus.instance.share(
              ShareParams(text: '${tip.title}\n${tip.webUrl}'),
            ),
          ),
      ],
      children: switch (r) {
        null => const [AppLoadingView()],
        ApiFailure() => [AppFailureView(failure: r, onRetry: _load)],
        ApiSuccess(:final value) => _content(context, value),
      },
    );
  }

  List<Widget> _content(BuildContext context, HealthTip tip) {
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final body = TextStyle(fontFamily: kFontBody, fontSize: 15, color: t.ink, height: 1.6);

    return [
      // Photos (swipe) — first is the cover.
      if (tip.images.isNotEmpty) ...[
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          child: AspectRatio(
            aspectRatio: 4 / 3,
            child: Stack(
              children: [
                PageView.builder(
                  itemCount: tip.images.length,
                  onPageChanged: (i) => setState(() => _imageIndex = i),
                  itemBuilder: (_, i) => AppNetImage(tip.images[i], radius: 0),
                ),
                if (tip.images.length > 1)
                  Positioned(
                    bottom: 10,
                    left: 0,
                    right: 0,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < tip.images.length; i++)
                          Container(
                            width: i == _imageIndex ? 16 : 6,
                            height: 6,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: i == _imageIndex ? 1 : 0.6),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],

      Text(tip.title, style: text.headlineMedium),
      if (tip.summary != null) ...[
        const SizedBox(height: 6),
        Text(tip.summary!, style: TextStyle(fontFamily: kFontBody, fontSize: 14.5, color: t.sub, height: 1.5)),
      ],
      const SizedBox(height: 12),

      // Byline + save.
      Row(
        children: [
          _Avatar(author: tip.author, size: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'By ${tip.author.name}',
                  style: TextStyle(fontFamily: kFontBody, fontSize: 13.5, fontWeight: FontWeight.w700, color: t.ink),
                ),
                Row(
                  children: [
                    AppIcon(AppGlyph.check, size: 12, color: t.brand),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        'Reviewed by eClinicPro',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontFamily: kFontBody, fontSize: 11.5, fontWeight: FontWeight.w600, color: t.brand),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (tip.canSave) _SaveButton(tip: tip, busy: _saving, onTap: () => _toggleSave(tip)),
        ],
      ),
      if (tip.saveCount > 0) ...[
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            tip.saveCount == 1 ? '1 person saved this' : '${tip.saveCount} people saved this',
            style: TextStyle(fontFamily: kFontBody, fontSize: 11.5, color: t.sub),
          ),
        ),
      ],

      if (tip.videoUrl != null) ...[
        const SizedBox(height: 14),
        AppSoftButton(
          label: tip.videoKind == 'youtube' ? 'Watch on YouTube' : 'Watch the reel on Instagram',
          onTap: () => _open(tip.videoUrl!),
        ),
      ],

      if (tip.facts.isNotEmpty) ...[
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: t.cardDecoration,
          child: Column(
            children: [
              for (final f in tip.facts) AppKeyValue(f.label, f.value),
            ],
          ),
        ),
      ],

      if (tip.precautions != null && tip.precautions!.isNotEmpty) ...[
        const SizedBox(height: 14),
        AppNote('Take care: ${tip.precautions!}'),
      ],

      if (tip.body != null && tip.body!.isNotEmpty) ...[
        const SizedBox(height: 16),
        Text(tip.body!, style: body),
      ],

      if (tip.ingredients.isNotEmpty) ...[
        const AppSectionLabel('Ingredients'),
        AppGroup(
          children: [
            for (var i = 0; i < tip.ingredients.length; i++)
              AppGroupRow(
                label: tip.ingredients[i].item,
                trailing: tip.ingredients[i].quantity == null
                    ? null
                    : Text(
                        tip.ingredients[i].quantity!,
                        style: TextStyle(fontFamily: kFontBody, fontSize: 13, fontWeight: FontWeight.w700, color: t.sub),
                      ),
                last: i == tip.ingredients.length - 1,
              ),
          ],
        ),
      ],

      if (tip.steps.isNotEmpty) ...[
        AppSectionLabel(tip.type == HealthTipType.recipe ? 'Method' : 'How to do it'),
        for (var i = 0; i < tip.steps.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: t.brand, shape: BoxShape.circle),
                  child: Text(
                    '${i + 1}',
                    style: TextStyle(fontFamily: kFontBody, fontSize: 12.5, fontWeight: FontWeight.w800, color: t.onBrand),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(tip.steps[i], style: body)),
              ],
            ),
          ),
      ],

      if (tip.tags.isNotEmpty) ...[
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final tag in tip.tags)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: t.chip,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
                child: Text(tag, style: TextStyle(fontFamily: kFontBody, fontSize: 12, fontWeight: FontWeight.w600, color: t.ink)),
              ),
          ],
        ),
      ],

      const SizedBox(height: 18),
      AppNote(tip.disclaimer, tone: AppTone.muted),

      // Author card.
      const SizedBox(height: 18),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: t.cardDecoration,
        child: Row(
          children: [
            _Avatar(author: tip.author, size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Shared by', style: text.bodySmall),
                  Text(
                    tip.author.name,
                    style: TextStyle(fontFamily: kFontHeading, fontSize: 16, fontWeight: FontWeight.w600, color: t.ink),
                  ),
                  if (tip.author.headline != null)
                    Text(tip.author.headline!, style: text.bodySmall),
                  if (tip.author.instagram != null)
                    GestureDetector(
                      onTap: () => _open('https://www.instagram.com/${tip.author.instagram}/'),
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '@${tip.author.instagram} on Instagram',
                          style: TextStyle(fontFamily: kFontBody, fontSize: 12.5, fontWeight: FontWeight.w700, color: t.brand),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Center(
        child: TextButton(
          onPressed: () => context.push('/health-tips'),
          child: const Text('More health tips'),
        ),
      ),
    ];
  }
}

class _SaveButton extends StatelessWidget {
  const _SaveButton({required this.tip, required this.busy, required this.onTap});

  final HealthTip tip;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final saved = tip.saved;
    return GestureDetector(
      onTap: busy ? null : onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: saved ? t.redSoft : t.card,
          borderRadius: BorderRadius.circular(AppRadii.pill),
          border: Border.all(color: saved ? t.redSoft : t.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(saved ? AppGlyph.heartFilled : AppGlyph.heart, size: 16, color: saved ? t.red : t.ink),
            const SizedBox(width: 6),
            Text(
              saved ? 'Saved' : 'Save',
              style: TextStyle(
                fontFamily: kFontBody,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: saved ? t.red : t.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.author, required this.size});

  final HealthTipAuthor author;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (author.avatarUrl != null) {
      return ClipOval(
        child: AppNetImage(author.avatarUrl, width: size, height: size, radius: 0),
      );
    }
    return AppInitialsTile(
      text: author.name.isEmpty ? '?' : author.name.substring(0, 1).toUpperCase(),
      size: size,
      tone: AppTone.brand,
    );
  }
}
