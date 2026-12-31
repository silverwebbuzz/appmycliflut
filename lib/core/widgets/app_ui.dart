import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../config/api_config.dart';
import '../network/api_result.dart';
import '../theme/app_colors.dart';
import 'app_icon.dart';
import 'app_scaffold.dart';

/// Building blocks shared by every screen, transcribed from the recurring
/// patterns in the Stitch reference: the white header with a round back
/// button and centred title, bold section headings with a green link,
/// hairline-grouped rows, soft status pills, tonal buttons and lavender
/// inputs.

/// 40px round button on the lavender `field` fill — the Stitch back button,
/// and the header actions (filters, settings, bell, bookmark, download).
class AppCircleButton extends StatelessWidget {
  const AppCircleButton({
    super.key,
    required this.glyph,
    required this.onTap,
    this.tooltip,
    this.color,
    this.badge,
    this.size = 40,
  });

  final AppGlyph glyph;
  final VoidCallback? onTap;
  final String? tooltip;
  final Color? color;

  /// Optional overlay in the top-right corner (counts, dots).
  final Widget? badge;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    Widget b = Material(
      color: t.field,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Center(
            child: AppIcon(glyph, color: color ?? t.ink, size: size * 0.55),
          ),
        ),
      ),
    );
    if (badge != null) {
      b = Stack(
        clipBehavior: Clip.none,
        children: [b, Positioned(top: -3, right: -3, child: badge!)],
      );
    }
    if (tooltip != null) b = Tooltip(message: tooltip!, child: b);
    return Semantics(button: true, label: tooltip, child: b);
  }
}

/// Full-screen page pushed above the tabs: round back button, centred
/// title (with an optional mono subtitle such as "Order #ORD-7721"), an
/// optional sticky bottom bar, and pull-to-refresh when [onRefresh] is given.
class AppSubPage extends StatelessWidget {
  const AppSubPage({
    super.key,
    required this.title,
    this.subtitle,
    this.children,
    this.body,
    this.actions,
    this.bottomBar,
    this.onRefresh,
    this.fallbackRoute = '/home',
  }) : assert(children != null || body != null);

  final String title;

  /// Small line under the title, set in the mono face.
  final String? subtitle;

  /// Scrolling content, laid out with the standard 16px gutter.
  final List<Widget>? children;

  /// Use instead of [children] for a custom body.
  final Widget? body;
  final List<Widget>? actions;
  final Widget? bottomBar;
  final Future<void> Function()? onRefresh;

  /// Where back goes when there is nothing to pop (deep link, cold start).
  final String fallbackRoute;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);

    Widget content =
        body ??
        ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            24 + (bottomBar == null ? MediaQuery.paddingOf(context).bottom : 0),
          ),
          children: children!,
        );
    if (onRefresh != null) {
      content = RefreshIndicator(onRefresh: onRefresh!, child: content);
    }

    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppHeaderBar(
        title: title,
        subtitle: subtitle,
        actions: actions,
        onBack: () =>
            context.canPop() ? context.pop() : context.go(fallbackRoute),
      ),
      body: content,
      bottomNavigationBar: bottomBar == null
          ? null
          : AppBottomBar(child: bottomBar!),
    );
  }
}

/// The Stitch sub-page header: white bar, hairline bottom border, round back
/// button, centred bold title and up to two actions on the right.
class AppHeaderBar extends StatelessWidget implements PreferredSizeWidget {
  const AppHeaderBar({
    super.key,
    required this.title,
    this.subtitle,
    this.actions,
    this.onBack,
  });

  final String title;
  final String? subtitle;
  final List<Widget>? actions;

  /// Null hides the back button.
  final VoidCallback? onBack;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final acts = actions ?? const <Widget>[];
    return AppBar(
      toolbarHeight: 64,
      automaticallyImplyLeading: false,
      leadingWidth: 64,
      leading: onBack == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Center(
                child: AppCircleButton(
                  glyph: AppGlyph.chevronLeft,
                  tooltip: 'Back',
                  onTap: onBack,
                ),
              ),
            ),
      title: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
          if (subtitle != null)
            Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.mono(size: 12, color: t.sub),
            ),
        ],
      ),
      actions: [
        for (final a in acts)
          Padding(padding: const EdgeInsets.only(left: 4), child: a),
        const SizedBox(width: 16),
      ],
    );
  }
}

/// The sticky action bar: white surface over a hairline.
class AppBottomBar extends StatelessWidget {
  const AppBottomBar({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final inset = MediaQuery.paddingOf(context).bottom;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(top: BorderSide(color: t.line)),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 12, 16, inset > 0 ? inset + 4 : 14),
        // A bottom bar is offered the full screen height; the Column makes
        // its content size to itself instead of stretching to fill it.
        child: Column(mainAxisSize: MainAxisSize.min, children: [child]),
      ),
    );
  }
}

/// Bottom bar with a "Payable / ₹2,448" summary on the left and the main
/// action on the right, as on Cart & Checkout and Doctor Profile.
class AppTotalBar extends StatelessWidget {
  const AppTotalBar({
    super.key,
    required this.label,
    required this.amount,
    required this.action,
  });

  final String label;
  final String amount;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    // A price ("₹500") is set in mono; words ("Fee on request") in the
    // body face and smaller, so the action button keeps its room.
    final isFigure = RegExp(r'\d').hasMatch(amount);
    return Row(
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 150),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: kFontBody,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: t.sub,
                ),
              ),
              Text(
                amount,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: isFigure
                    ? AppText.mono(size: 19, weight: FontWeight.w600, color: t.ink)
                    : TextStyle(
                        fontFamily: kFontBody,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: t.ink,
                      ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(child: action),
      ],
    );
  }
}

/// Bold section heading ("Family members", "Popular specialties") with an
/// optional trailing link or widget.
class AppSectionLabel extends StatelessWidget {
  const AppSectionLabel(
    this.text, {
    super.key,
    this.trailing,
    this.actionLabel,
    this.onAction,
    this.top = 22,
    this.required = false,
  });

  final String text;
  final Widget? trailing;

  /// Shortcut for a green text link on the right ("+ Add member").
  final String? actionLabel;
  final VoidCallback? onAction;

  /// Space above the heading; 0 when it starts the page.
  final double top;

  /// Red * after the heading, for a section the user must fill in.
  final bool required;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final label = Text.rich(
      TextSpan(
        text: text,
        children: [
          if (required)
            TextSpan(
              text: ' *',
              semanticsLabel: ', required',
              style: TextStyle(color: t.red),
            ),
        ],
      ),
      style: TextStyle(
        fontFamily: kFontHeading,
        fontSize: 18,
        height: 1.25,
        fontWeight: FontWeight.w700,
        color: t.ink,
      ),
    );
    final end =
        trailing ??
        (actionLabel == null
            ? null
            : AppLinkText(actionLabel!, onTap: onAction));
    return Padding(
      padding: EdgeInsets.only(top: top, bottom: 10),
      child: end == null
          ? label
          : Row(
              children: [
                Expanded(child: label),
                const SizedBox(width: 12),
                end,
              ],
            ),
    );
  }
}

/// Small form label above an input ("Full name", "Mobile number").
/// [required] adds a red * so people can see what they must fill in.
class AppFieldLabel extends StatelessWidget {
  const AppFieldLabel(this.text, {super.key, this.top = 16, this.required = false});

  final String text;
  final double top;
  final bool required;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final style = TextStyle(
      fontFamily: kFontBody,
      fontSize: 13.5,
      fontWeight: FontWeight.w600,
      color: t.ink,
    );
    return Padding(
      padding: EdgeInsets.only(top: top, bottom: 6),
      child: Text.rich(
        TextSpan(
          text: text,
          children: [
            if (required)
              TextSpan(
                text: ' *',
                semanticsLabel: ', required',
                style: TextStyle(color: t.red, fontWeight: FontWeight.w700),
              ),
          ],
        ),
        style: style,
      ),
    );
  }
}

/// Turns a field's border red while it has an error.
extension AppFieldErrorBorder on InputDecoration {
  InputDecoration withFieldError(BuildContext context, String? error) {
    if (error == null) return this;
    final theme = Theme.of(context).inputDecorationTheme;
    return copyWith(
      enabledBorder: theme.errorBorder,
      focusedBorder: theme.focusedErrorBorder,
    );
  }
}

/// Red message shown right under the field it belongs to.
/// Draws nothing when [text] is null.
class AppFieldError extends StatelessWidget {
  const AppFieldError(this.text, {super.key});

  final String? text;

  @override
  Widget build(BuildContext context) {
    final msg = text;
    if (msg == null || msg.isEmpty) return const SizedBox.shrink();
    final t = AppTokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 6, left: 2),
      child: Semantics(
        liveRegion: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(Icons.error_outline, size: 15, color: t.red),
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                msg,
                style: TextStyle(
                  fontFamily: kFontBody,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: t.red,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Green inline link ("View all", "+ Add", "Change", "Edit").
class AppLinkText extends StatelessWidget {
  const AppLinkText(this.text, {super.key, this.onTap, this.color});

  final String text;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Text(
          text,
          style: TextStyle(
            fontFamily: kFontBody,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: color ?? t.brand,
          ),
        ),
      ),
    );
  }
}

/// White card with the standard hairline border and radius.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
    this.borderColor,
    this.margin,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    var deco = t.cardDecoration;
    if (color != null || borderColor != null) {
      deco = deco.copyWith(
        color: color,
        border: Border.all(color: borderColor ?? t.line),
      );
    }
    Widget body = Ink(decoration: deco, padding: padding, child: child);
    if (onTap != null) {
      body = InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: body,
      );
    }
    body = Material(color: Colors.transparent, child: body);
    return margin == null ? body : Padding(padding: margin!, child: body);
  }
}

/// Rounded tinted square holding a glyph — the icon tiles on Home, records
/// and notification rows.
class AppIconTile extends StatelessWidget {
  const AppIconTile(
    this.glyph, {
    super.key,
    this.tone = AppTone.brand,
    this.size = 44,
    this.circle = false,
  });

  final AppGlyph glyph;
  final AppTone tone;
  final double size;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = toneColors(AppTokens.of(context), tone);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(size * 0.27),
      ),
      child: AppIcon(glyph, color: fg, size: size * 0.52),
    );
  }
}

/// Lavender search bar with a green search glyph and an optional trailing
/// action (filters).
class AppSearchBar extends StatelessWidget {
  const AppSearchBar({
    super.key,
    this.controller,
    required this.hint,
    this.onSubmitted,
    this.onChanged,
    this.onTap,
    this.trailing,
    this.autofocus = false,
    this.outlined = false,
  });

  final TextEditingController? controller;
  final String hint;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;

  /// Makes the bar a button (Home): no keyboard, opens search instead.
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool autofocus;

  /// White fill with a border, as on Home, instead of the lavender fill.
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final style = TextStyle(
      fontFamily: kFontBody,
      fontSize: 15,
      fontWeight: FontWeight.w500,
      color: t.ink,
    );
    final hintStyle = style.copyWith(color: t.sub);
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: outlined ? t.card : t.field,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: t.fieldLine),
      ),
      padding: const EdgeInsets.only(left: 14, right: 6),
      child: Row(
        children: [
          AppIcon(AppGlyph.search, color: t.brand, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: onTap != null
                ? GestureDetector(
                    onTap: onTap,
                    behavior: HitTestBehavior.opaque,
                    child: Text(
                      hint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: hintStyle,
                    ),
                  )
                : TextField(
                    controller: controller,
                    autofocus: autofocus,
                    textInputAction: TextInputAction.search,
                    onSubmitted: onSubmitted,
                    onChanged: onChanged,
                    style: style,
                    decoration: InputDecoration(
                      hintText: hint,
                      hintStyle: hintStyle,
                      filled: false,
                      isDense: true,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
          ),
          if (trailing != null) trailing! else const SizedBox(width: 8),
        ],
      ),
    );
  }
}

/// Card that groups rows with hairline separators.
class AppGroup extends StatelessWidget {
  const AppGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Container(
      decoration: t.cardDecoration,
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

class AppGroupRow extends StatelessWidget {
  const AppGroupRow({
    super.key,
    required this.label,
    this.sub,
    this.leading,
    this.glyph,
    this.trailing,
    this.onTap,
    this.emphasised = false,
    this.last = false,
    this.danger = false,
  });

  final String label;
  final String? sub;
  final Widget? leading;

  /// Shortcut for a green outlined icon in the leading slot.
  final AppGlyph? glyph;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Renders the label as a green link, for affordances like "+ Add member".
  final bool emphasised;
  final bool last;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final lead =
        leading ??
        (glyph == null
            ? null
            : AppIcon(glyph!, color: danger ? t.red : t.brand, size: 24));

    return InkWell(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          border: last ? null : Border(bottom: BorderSide(color: t.line)),
        ),
        padding: EdgeInsets.symmetric(
          horizontal: 16,
          vertical: sub == null ? 15 : 13,
        ),
        child: Row(
          children: [
            if (lead != null) ...[lead, const SizedBox(width: 14)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    emphasised ? '+ $label' : label,
                    style: TextStyle(
                      fontFamily: kFontBody,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: danger
                          ? t.red
                          : (emphasised ? t.brand : t.ink),
                    ),
                  ),
                  if (sub != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      sub!,
                      style: TextStyle(
                        fontFamily: kFontBody,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: t.sub,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            // Not wrapped: callers may pass a Flexible as the trailing value.
            if (trailing != null) ...[
              const SizedBox(width: 10),
              trailing!,
            ] else if (onTap != null && !emphasised)
              AppIcon(AppGlyph.chevronRight, color: t.ink, size: 22),
          ],
        ),
      ),
    );
  }
}

/// Label/value line used in summaries ("Consultation fee … ₹800").
class AppKeyValue extends StatelessWidget {
  const AppKeyValue(
    this.label,
    this.value, {
    super.key,
    this.valueColor,
    this.strong = false,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    // The value hugs the right edge (up to 62% of the row); the label takes
    // the rest. Expanded + Flexible would split the row in half instead.
    return Padding(
      padding: EdgeInsets.symmetric(vertical: strong ? 6 : 5),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: kFontBody,
                  fontSize: strong ? 17 : 14.5,
                  fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
                  color: strong ? t.ink : t.sub,
                ),
              ),
            ),
            const SizedBox(width: 12),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth * 0.62),
              // A short value ("08 Oct 2026, 11:07 AM", "₹1,299") stays on
              // one line, shrinking a little if needed; a long one wraps.
              child: value.length <= 24
                  ? FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        value,
                        maxLines: 1,
                        softWrap: false,
                        textAlign: TextAlign.right,
                        style: AppText.mono(
                          size: strong ? 20 : 14.5,
                          weight: strong ? FontWeight.w600 : FontWeight.w500,
                          color: valueColor ?? (strong ? t.brand : t.ink),
                        ),
                      ),
                    )
                  : Text(
                      value,
                      textAlign: TextAlign.right,
                      style: AppText.mono(
                        size: strong ? 20 : 14.5,
                        weight: strong ? FontWeight.w600 : FontWeight.w500,
                        color: valueColor ?? (strong ? t.brand : t.ink),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pick chips (relationship, blood group, day, slot…).
///
/// Pills by default, as in the filter rows; [boxed] gives the bordered
/// rectangles of the Stitch date and slot pickers, with the label in mono
/// when [mono] is set. The selected option fills with `brand`.
class AppChoiceChips<T> extends StatelessWidget {
  const AppChoiceChips({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    required this.labelOf,
    this.scroll = false,
    this.boxed = false,
    this.mono = false,
    this.columns,
  });

  final List<T> options;
  final T? selected;

  /// Called with null when the selected chip is tapped again.
  final ValueChanged<T?> onSelected;
  final String Function(T) labelOf;

  /// Single scrolling row instead of wrapping.
  final bool scroll;
  final bool boxed;
  final bool mono;

  /// Lay boxed chips out on an even grid with this many columns.
  final int? columns;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);

    Widget chip(T o) {
      final on = o == selected;
      final fg = on ? t.onAccent : t.ink;
      final style = mono
          ? AppText.mono(size: 14, weight: FontWeight.w500, color: fg)
          : TextStyle(
              fontFamily: kFontBody,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: fg,
            );
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => onSelected(o == selected ? null : o),
          borderRadius:
              BorderRadius.circular(boxed ? AppRadii.md : AppRadii.pill),
          child: Ink(
            padding: boxed
                ? const EdgeInsets.symmetric(horizontal: 12, vertical: 13)
                : const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: on ? t.brand : (boxed ? t.card : t.field),
              borderRadius:
                  BorderRadius.circular(boxed ? AppRadii.md : AppRadii.pill),
              border: Border.all(color: on ? t.brand : t.fieldLine),
            ),
            child: Text(
              labelOf(o),
              textAlign: TextAlign.center,
              maxLines: boxed ? 2 : 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
        ),
      );
    }

    if (columns != null) {
      final rows = <Widget>[];
      for (var i = 0; i < options.length; i += columns!) {
        rows.add(
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
            child: Row(
              children: [
                for (var j = 0; j < columns!; j++) ...[
                  if (j > 0) const SizedBox(width: 10),
                  Expanded(
                    child: i + j < options.length
                        ? chip(options[i + j])
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        );
      }
      return Column(children: rows);
    }

    final chips = [for (final o in options) chip(o)];
    if (scroll) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: Row(
          children: [
            for (final c in chips)
              Padding(padding: const EdgeInsets.only(right: 8), child: c),
          ],
        ),
      );
    }
    return Wrap(spacing: 8, runSpacing: 8, children: chips);
  }
}

/// Segmented control: a lavender track with the active segment raised on a
/// white card in brand ink (Schedule's Daily / Weekly / Monthly).
class AppSegmented<T> extends StatelessWidget {
  const AppSegmented({
    super.key,
    required this.values,
    required this.value,
    required this.onChanged,
    required this.labelOf,
    this.filled = false,
  });

  final List<T> values;
  final T value;
  final ValueChanged<T> onChanged;
  final String Function(T) labelOf;

  /// Active segment fills with brand (the login Patient / Doctor toggle).
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);

    return Container(
      decoration: BoxDecoration(
        color: t.field,
        borderRadius: BorderRadius.circular(AppRadii.md + 2),
        border: Border.all(color: t.fieldLine),
      ),
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          for (final v in values)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(v),
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOut,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: v == value
                        ? (filled ? t.brand : t.card)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadii.md - 2),
                    boxShadow: v == value && !filled ? t.shadow : null,
                  ),
                  child: Text(
                    labelOf(v),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: kFontBody,
                      fontSize: 13.5,
                      fontWeight: v == value ? FontWeight.w700 : FontWeight.w600,
                      color: v == value
                          ? (filled ? t.onAccent : t.brand)
                          : t.sub,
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

/// Label above an input, as in the Stitch forms.
class AppLabeledField extends StatelessWidget {
  const AppLabeledField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.keyboardType,
    this.maxLines = 1,
    this.enabled = true,
    this.prefixText,
    this.maxLength,
    this.textCapitalization = TextCapitalization.none,
    this.mono = false,
    this.required = false,
    this.error,
    this.onChanged,
    this.inputFormatters,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final TextInputType? keyboardType;
  final int maxLines;
  final bool enabled;
  final String? prefixText;
  final int? maxLength;
  final TextCapitalization textCapitalization;

  /// Numbers (age, phone, IDs) in the mono face.
  final bool mono;

  /// Shows a red * after the label.
  final bool required;

  /// Message under the field; also turns its border red.
  final String? error;

  final ValueChanged<String>? onChanged;
  final List<TextInputFormatter>? inputFormatters;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppFieldLabel(label, required: required),
        TextField(
          controller: controller,
          enabled: enabled,
          onChanged: onChanged,
          inputFormatters: inputFormatters,
          keyboardType: keyboardType,
          maxLines: maxLines,
          maxLength: maxLength,
          textCapitalization: textCapitalization,
          style: mono
              ? AppText.mono(size: 15, color: t.ink)
              : TextStyle(
                  fontFamily: kFontBody,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: enabled ? t.ink : t.sub,
                ),
          decoration: InputDecoration(
            hintText: hint,
            prefixText: prefixText,
            counterText: '',
          ).withFieldError(context, error),
        ),
        AppFieldError(error),
      ],
    );
  }
}

/// Field-styled tap target for pickers (date, file). [onClear] adds a ×.
class AppPickerTile extends StatelessWidget {
  const AppPickerTile({
    super.key,
    required this.glyph,
    required this.label,
    required this.onTap,
    this.onClear,
  });

  final AppGlyph glyph;
  final String label;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.md),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: t.field,
            borderRadius: BorderRadius.circular(AppRadii.md),
            border: Border.all(color: t.fieldLine),
          ),
          child: Row(
            children: [
              AppIcon(glyph, color: t.brand, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: kFontBody,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: t.ink,
                  ),
                ),
              ),
              if (onClear != null)
                GestureDetector(
                  onTap: onClear,
                  child: AppIcon(AppGlyph.close, color: t.sub, size: 18),
                )
              else
                AppIcon(AppGlyph.expand, color: t.sub, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

/// Status tone. The store sends `ok|warn|err|muted`.
enum AppTone { ok, warn, err, muted, brand, info }

AppTone toneFrom(String? raw) => switch (raw) {
  'ok' => AppTone.ok,
  'warn' => AppTone.warn,
  'err' => AppTone.err,
  'muted' => AppTone.muted,
  'info' => AppTone.info,
  _ => AppTone.brand,
};

/// (background, foreground) for a tone: the Stitch soft pills — green
/// ("Primary", "Default"), bright green ("Paid • UPI", "Active"), peach
/// ("Pending"), red, blue ("Devices", "Home Collection") and lavender.
(Color, Color) toneColors(AppTokens t, AppTone tone) => switch (tone) {
  AppTone.brand => (t.brandSoft, t.brand),
  AppTone.ok => (t.okSoft, t.ok),
  AppTone.warn => (t.amberSoft, t.amber),
  AppTone.err => (t.redSoft, t.red),
  AppTone.info => (t.infoSoft, t.info),
  AppTone.muted => (t.field, t.sub),
};

class AppStatusPill extends StatelessWidget {
  const AppStatusPill(
    this.text, {
    super.key,
    this.tone = AppTone.brand,
    this.mono = false,
  });

  final String text;
  final AppTone tone;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = toneColors(AppTokens.of(context), tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: mono
            ? AppText.mono(size: 12, weight: FontWeight.w600, color: fg)
            : TextStyle(
                fontFamily: kFontBody,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
      ),
    );
  }
}

/// Tinted note block.
class AppNote extends StatelessWidget {
  const AppNote(this.text, {super.key, this.tone = AppTone.warn});

  final String text;
  final AppTone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = toneColors(AppTokens.of(context), tone);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: kFontBody,
          fontSize: 13,
          height: 1.5,
          fontWeight: FontWeight.w500,
          color: fg,
        ),
      ),
    );
  }
}

/// Tonal secondary button: lavender fill with brand ink ("Home", "Retry",
/// "Call", "View PDF"), or red-soft for destructive actions ("Sign Out").
class AppSoftButton extends StatelessWidget {
  const AppSoftButton({
    super.key,
    required this.label,
    required this.onTap,
    this.tone = AppTone.brand,
    this.busy = false,
    this.glyph,
    this.compact = false,
    this.height,
  });

  final String label;
  final VoidCallback? onTap;
  final AppTone tone;
  final bool busy;
  final AppGlyph? glyph;

  /// 36px tall, for inline actions inside cards.
  final bool compact;

  /// Explicit height, e.g. 44 to sit beside a compact primary button.
  final double? height;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final (bg, fg) = switch (tone) {
      AppTone.brand => (t.field, t.brand),
      AppTone.muted => (t.field, t.ink),
      _ => toneColors(t, tone),
    };
    final enabled = onTap != null && !busy;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(AppRadii.md),
        child: Ink(
          height: height ?? (compact ? 36 : 48),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppRadii.md),
          ),
          child: Center(
            widthFactor: 1,
            child: busy
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (glyph != null) ...[
                        AppIcon(glyph!, color: fg, size: 18),
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: kFontBody,
                            fontSize: compact ? 13 : 14,
                            fontWeight: FontWeight.w600,
                            color: enabled ? fg : fg.withValues(alpha: 0.5),
                          ),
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

/// Primary filled button with an inline spinner while [busy], and an
/// optional trailing glyph ("Get Started →", "Verify & Continue ✓").
class AppPrimaryButton extends StatelessWidget {
  const AppPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.trailingGlyph,
    this.leadingGlyph,
    this.compact = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final AppGlyph? trailingGlyph;
  final AppGlyph? leadingGlyph;

  /// 44px tall, for actions inside cards.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final enabled = onPressed != null && !busy;
    final fg = enabled ? t.onAccent : t.sub;
    return FilledButton(
      onPressed: busy ? null : onPressed,
      style: compact
          ? FilledButton.styleFrom(
              minimumSize: const Size(0, 44),
              textStyle: const TextStyle(
                fontFamily: kFontBody,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            )
          : null,
      child: busy
          ? SizedBox(
              height: 22,
              width: 22,
              child: CircularProgressIndicator(strokeWidth: 2, color: t.sub),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (leadingGlyph != null) ...[
                  AppIcon(leadingGlyph!, color: fg, size: 20),
                  const SizedBox(width: 8),
                ],
                // A label that doesn't fit shrinks a little rather than
                // being cut ("Request Appo…") on narrow phones.
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label, maxLines: 1, softWrap: false),
                  ),
                ),
                if (trailingGlyph != null) ...[
                  const SizedBox(width: 8),
                  AppIcon(trailingGlyph!, color: fg, size: 20),
                ],
              ],
            ),
    );
  }
}

/// Initials (or glyph) on a soft tile — the stand-in for a photo.
class AppInitialsTile extends StatelessWidget {
  const AppInitialsTile({
    super.key,
    required this.text,
    this.size = 40,
    this.tone = AppTone.brand,
    this.circle = false,
  });

  final String text;
  final double size;
  final AppTone tone;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = toneColors(AppTokens.of(context), tone);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(size * 0.27),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: kFontHeading,
          fontSize: size * 0.34,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

/// A public network image with a soft placeholder. Store images may be null;
/// that renders the placeholder too.
class AppNetImage extends StatelessWidget {
  const AppNetImage(
    this.url, {
    super.key,
    this.width,
    this.height,
    this.radius = AppRadii.md,
    this.fit = BoxFit.cover,
    this.placeholderGlyph = AppGlyph.cart,
  });

  final String? url;
  final double? width;
  final double? height;
  final double radius;
  final BoxFit fit;
  final AppGlyph placeholderGlyph;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final placeholder = Container(
      width: width,
      height: height,
      color: t.field,
      alignment: Alignment.center,
      child: AppIcon(
        placeholderGlyph,
        color: t.sub.withValues(alpha: 0.55),
        size: 22,
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: url == null || url!.isEmpty
          ? placeholder
          : CachedNetworkImage(
              imageUrl: url!,
              width: width,
              height: height,
              fit: fit,
              placeholder: (_, _) => placeholder,
              errorWidget: (_, _, _) => placeholder,
            ),
    );
  }
}

/// Pulsing grey block for skeleton loaders.
class AppSkeleton extends StatefulWidget {
  const AppSkeleton({
    super.key,
    this.width,
    this.height = 12,
    this.radius = AppRadii.pill,
    this.circle = false,
  });

  final double? width;
  final double height;
  final double radius;
  final bool circle;

  @override
  State<AppSkeleton> createState() => _AppSkeletonState();
}

class _AppSkeletonState extends State<AppSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final base = t.isDark ? t.field : t.infoSoft.withValues(alpha: 0.55);
    return FadeTransition(
      opacity: Tween(begin: 0.45, end: 1.0).animate(_c),
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: base,
          shape: widget.circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: widget.circle
              ? null
              : BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}

/// Loading state for a page: the Stitch skeleton card ("Loading …"), with
/// an avatar disc and two text bars, repeated.
class AppLoadingView extends StatelessWidget {
  const AppLoadingView({super.key, this.label, this.count = 2});

  final String? label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Semantics(
      label: label ?? 'Loading',
      child: Column(
        children: [
          for (var i = 0; i < count; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (label != null && i == 0) ...[
                      Text(
                        label!,
                        style: TextStyle(
                          fontFamily: kFontBody,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: t.sub,
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    const Row(
                      children: [
                        AppSkeleton(width: 48, height: 48, circle: true),
                        SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AppSkeleton(height: 14),
                              SizedBox(height: 10),
                              FractionallySizedBox(
                                widthFactor: 0.6,
                                child: AppSkeleton(height: 12),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Offline banner card from the Stitch "System States" screen.
class AppOfflineCard extends StatelessWidget {
  const AppOfflineCard({super.key, this.message, this.onRetry});

  final String? message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return AppCard(
      child: Row(
        children: [
          const AppIconTile(AppGlyph.wifiOff, tone: AppTone.warn, size: 44),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'You are offline',
                  style: TextStyle(
                    fontFamily: kFontBody,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: t.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  message ?? 'Check your internet connection and try again.',
                  style: TextStyle(
                    fontFamily: kFontBody,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: t.sub,
                  ),
                ),
              ],
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(width: 10),
            AppSoftButton(label: 'Retry', onTap: onRetry, compact: true),
          ],
        ],
      ),
    );
  }
}

/// Failure state for a load. A `login_required` gets a sign-in prompt
/// rather than an error, since that is the normal signed-out case; a
/// network error gets the offline card.
class AppFailureView extends StatelessWidget {
  const AppFailureView({
    super.key,
    required this.failure,
    this.onRetry,
    this.signInMessage = 'Sign in with your mobile number to see this.',
  });

  final ApiFailure<Object?> failure;
  final VoidCallback? onRetry;
  final String signInMessage;

  @override
  Widget build(BuildContext context) {
    if (failure.isLoginRequired) {
      return AppPlaceholder(
        icon: AppGlyph.lock,
        title: 'Sign in required',
        message: kSkipWhatsAppOtp
            ? '$signInMessage\n\nTest mode is on, so there is no server '
                  'session. Set kSkipWhatsAppOtp to false and sign in with the '
                  'WhatsApp code to use this.'
            : signInMessage,
        action: kSkipWhatsAppOtp
            ? null
            : AppPrimaryButton(
                label: 'Sign in',
                onPressed: () => context.push('/login'),
              ),
      );
    }
    if (failure.error == 'network_error') {
      return AppOfflineCard(onRetry: onRetry);
    }
    return AppPlaceholder(
      icon: AppGlyph.error,
      tone: AppTone.err,
      title: 'Something went wrong',
      message: friendlyMessage(failure),
      action: onRetry == null
          ? null
          : AppPrimaryButton(label: 'Retry', onPressed: onRetry),
    );
  }
}

/// Text for a failure: the server's own `message` wins (the store writes
/// customer-facing copy there), then known codes, then a generic line.
String friendlyMessage(ApiFailure<Object?> f) {
  if (f.message != null &&
      f.message!.trim().isNotEmpty &&
      f.error != 'server_error') {
    return f.message!;
  }
  return switch (f.error) {
    'network_error' => 'Please check your internet connection.',
    'login_required' => 'Please sign in to continue.',
    'not_found' || 'item_not_found' || 'product_not_found' =>
      'This is no longer available. Please go back and refresh.',
    'store_unavailable' => 'The shop is not available right now.',
    'store_temporarily_unavailable' => 'Please try again shortly.',
    'too_many_attempts' ||
    'too_many_requests' => 'Too many attempts. Please wait a few minutes.',
    'file_too_large' => 'That file is too large.',
    'file_type_not_allowed' => 'That file type is not supported.',
    'name_required' => 'Please enter a name.',
    'label_required' => 'Please enter a title.',
    'email_in_use' => 'That email is already used by another account.',
    'invalid_email' => 'Please enter a valid email address.',
    'member_limit_reached' => 'You can add up to 6 family members.',
    'cannot_remove_self' => 'You cannot remove your own profile.',
    _ => 'Something went wrong. Please try again.',
  };
}

void showAppSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Explains why a signed-in action failed and offers the login screen.
Future<void> promptSignIn(BuildContext context, {String? reason}) async {
  final go = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Sign in to continue'),
      content: Text(
        kSkipWhatsAppOtp
            ? '${reason ?? 'This needs a signed-in account.'}\n\nTest mode is '
                  'on (kSkipWhatsAppOtp), so there is no server session. Turn '
                  'it off and sign in with the WhatsApp code.'
            : reason ?? 'This needs a signed-in account.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(c).pop(false),
          child: const Text('Not now'),
        ),
        if (!kSkipWhatsAppOtp)
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
            onPressed: () => Navigator.of(c).pop(true),
            child: const Text('Sign in'),
          ),
      ],
    ),
  );
  if (go == true && context.mounted) context.push('/login');
}

/// Yes/no confirmation. Returns true only on an explicit confirm.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  String? message,
  String confirmLabel = 'Confirm',
  String cancelLabel = 'Cancel',
  bool destructive = true,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) {
      final t = AppTokens.of(c);
      return AlertDialog(
        title: Text(title),
        content: message == null ? null : Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: Text(cancelLabel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 42),
              backgroundColor: destructive ? t.redSoft : t.brand,
              foregroundColor: destructive ? t.red : t.onAccent,
            ),
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
  return ok == true;
}
