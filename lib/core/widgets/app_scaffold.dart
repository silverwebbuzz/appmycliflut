import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'app_icon.dart';
import 'app_ui.dart';

/// Standard layout for a tab root, as in the Stitch tab screens ("Find
/// Doctors", "Health Store", "My Health"): a white header holding the large
/// title, an optional subtitle and actions, plus an optional [header] slot
/// for a search bar or filter chips; then the scrolling page below a
/// hairline.
class AppTabPage extends StatelessWidget {
  const AppTabPage({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.actions,
    this.leading,
    this.header,
    this.controller,
    this.padding,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;

  /// Optional trailing controls rendered on the title row.
  final List<Widget>? actions;

  /// Optional widget before the title (an avatar).
  final Widget? leading;

  /// Pinned content under the title (search bar, chips).
  final Widget? header;
  final ScrollController? controller;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;

    return Column(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: t.surface,
            border: Border(bottom: BorderSide(color: t.line)),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              MediaQuery.paddingOf(context).top + 12,
              16,
              header == null ? 14 : 12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (leading != null) ...[leading!, const SizedBox(width: 12)],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.headlineLarge,
                          ),
                          if (subtitle != null)
                            Text(
                              subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall,
                            ),
                        ],
                      ),
                    ),
                    for (final a in actions ?? const <Widget>[])
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: a,
                      ),
                  ],
                ),
                if (header != null) ...[const SizedBox(height: 12), header!],
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView(
            controller: controller,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: padding ?? const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: children,
          ),
        ),
      ],
    );
  }
}

/// Empty / placeholder state from the Stitch "System States" screen: a
/// round tinted glyph, a bold line, a muted explanation and an action.
class AppPlaceholder extends StatelessWidget {
  const AppPlaceholder({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.secondary,
    this.tone = AppTone.brand,
  });

  final AppGlyph icon;
  final String title;
  final String message;
  final Widget? action;

  /// Optional second, tonal action shown beside [action].
  final Widget? secondary;
  final AppTone tone;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);

    return Container(
      width: double.infinity,
      decoration: t.cardDecoration,
      padding: const EdgeInsets.fromLTRB(18, 24, 18, 18),
      child: Column(
        children: [
          AppIconTile(icon, tone: tone, size: 56, circle: true),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: kFontHeading,
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: t.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: kFontBody,
              fontSize: 13.5,
              height: 1.45,
              fontWeight: FontWeight.w500,
              color: t.sub,
            ),
          ),
          if (action != null) ...[
            const SizedBox(height: 16),
            if (secondary == null)
              SizedBox(width: double.infinity, child: action!)
            else
              Row(
                children: [
                  Expanded(flex: 3, child: action!),
                  const SizedBox(width: 10),
                  Expanded(flex: 1, child: secondary!),
                ],
              ),
          ],
        ],
      ),
    );
  }
}
