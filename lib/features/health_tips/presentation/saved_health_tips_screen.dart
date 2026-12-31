import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_result.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../core/widgets/app_ui.dart';
import '../data/health_tips_repository.dart';
import '../domain/health_tip.dart';
import 'health_tip_card.dart';

/// Saved health tips — `health_tips.php?action=saved`. Needs sign-in.
class SavedHealthTipsScreen extends ConsumerStatefulWidget {
  const SavedHealthTipsScreen({super.key});

  @override
  ConsumerState<SavedHealthTipsScreen> createState() => _SavedHealthTipsScreenState();
}

class _SavedHealthTipsScreenState extends ConsumerState<SavedHealthTipsScreen> {
  ApiResult<HealthTipPage>? _result;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await ref.read(healthTipsRepositoryProvider).saved();
    if (mounted) setState(() => _result = r);
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    return AppSubPage(
      title: 'Saved Tips',
      fallbackRoute: '/more',
      onRefresh: _load,
      children: switch (r) {
        null => const [AppLoadingView()],
        ApiFailure() => [
            AppFailureView(
              failure: r,
              onRetry: _load,
              signInMessage: 'Sign in to see the health tips you saved.',
            ),
          ],
        ApiSuccess(:final value) when value.items.isEmpty => [
            AppPlaceholder(
              icon: AppGlyph.heart,
              title: 'Nothing saved yet',
              message: 'Tap Save on any recipe, exercise or tip to keep it here.',
              action: FilledButton(
                onPressed: () => context.push('/health-tips'),
                child: const Text('Browse health tips'),
              ),
            ),
          ],
        ApiSuccess(:final value) => [
            for (final tip in value.items)
              HealthTipCardTile(tip: tip, onReturned: _load),
          ],
      },
    );
  }
}
