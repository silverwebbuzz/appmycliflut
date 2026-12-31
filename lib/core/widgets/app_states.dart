import 'package:flutter/material.dart';

import 'app_icon.dart';
import 'app_scaffold.dart';
import 'app_ui.dart';

/// Centred empty state, in the Stitch "System States" style.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    super.key,
    required this.title,
    this.subtitle,
    this.glyph = AppGlyph.calendar,
    this.actionLabel,
    this.onAction,
    this.tone = AppTone.brand,
  });

  final String title;
  final String? subtitle;
  final AppGlyph glyph;
  final String? actionLabel;
  final VoidCallback? onAction;
  final AppTone tone;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: AppPlaceholder(
          icon: glyph,
          tone: tone,
          title: title,
          message: subtitle ?? '',
          action: actionLabel != null && onAction != null
              ? AppPrimaryButton(label: actionLabel!, onPressed: onAction)
              : null,
        ),
      ),
    );
  }
}

class AppErrorState extends StatelessWidget {
  const AppErrorState({
    super.key,
    required this.message,
    this.onRetry,
  });

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      title: 'Something went wrong',
      subtitle: message,
      glyph: AppGlyph.error,
      tone: AppTone.err,
      actionLabel: onRetry == null ? null : 'Retry',
      onAction: onRetry,
    );
  }
}
