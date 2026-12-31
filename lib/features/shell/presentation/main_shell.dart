import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/api_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_icon.dart';
import '../../shop/data/cart_controller.dart';
import '../../shop/presentation/shop_widgets.dart';

/// The primary destinations, in tab order — the Stitch bottom bar:
/// Home · Doctors · Bookings · Store · Health.
///
/// Health is the "My Health" hub (records, family, prescriptions, saved
/// doctors) routed at `/records`; Profile & Settings opens from its gear and
/// from Home, at `/more`.
enum ShellTab {
  home('Home', '/home', AppGlyph.home, AppGlyph.homeFilled),
  doctors('Doctors', '/doctors', AppGlyph.stethoscope, AppGlyph.stethoscope),
  labs('Labs', '/labs', AppGlyph.flask, AppGlyph.flask),
  bookings('Bookings', '/appointments', AppGlyph.calendar, AppGlyph.calendarFilled),
  shop('Store', '/shop', AppGlyph.store, AppGlyph.storeFilled),
  records('Health', '/records', AppGlyph.heart, AppGlyph.heartFilled);

  const ShellTab(this.label, this.path, this.glyph, this.activeGlyph);

  final String label;
  final String path;
  final AppGlyph glyph;
  final AppGlyph activeGlyph;

  /// Tabs actually shown, in order. The router builds one branch per entry,
  /// so branch index == position in this list.
  static List<ShellTab> get visible => [
        for (final t in values)
          if (t != ShellTab.labs || kLabsEnabled) t,
      ];
}

/// Bottom tab scaffold for the signed-in app.
class MainShell extends StatelessWidget {
  const MainShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _onTap(int index) {
    // Tapping the active tab pops that branch back to its root.
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: _ShellNavBar(
        currentIndex: navigationShell.currentIndex,
        onTap: _onTap,
      ),
    );
  }
}

/// Solid white bar over a hairline; active tab in brand green with the
/// filled glyph, inactive in muted ink with the outlined one.
class _ShellNavBar extends ConsumerWidget {
  const _ShellNavBar({required this.currentIndex, required this.onTap});

  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppTokens.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final cartCount = ref.watch(cartCountProvider);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.navBg,
        border: Border(top: BorderSide(color: t.line)),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(4, 8, 4, bottomInset > 0 ? bottomInset : 10),
        child: Row(
          children: [
            for (final (i, tab) in ShellTab.visible.indexed)
              Expanded(
                child: _NavItem(
                  tab: tab,
                  selected: i == currentIndex,
                  badge: tab == ShellTab.shop ? cartCount : 0,
                  onTap: () => onTap(i),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.tab,
    required this.selected,
    required this.onTap,
    this.badge = 0,
  });

  final ShellTab tab;
  final bool selected;
  final VoidCallback onTap;

  /// Cart count on the Store tab; 0 hides it.
  final int badge;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final color = selected ? t.brand : t.sub;

    return Semantics(
      selected: selected,
      button: true,
      label: tab.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.md),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 5),
          padding: const EdgeInsets.symmetric(vertical: 5),
          decoration: BoxDecoration(
            color: selected ? t.brandSoft : null,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  AppIcon(
                    selected ? tab.activeGlyph : tab.glyph,
                    color: color,
                    size: 24,
                  ),
                  if (badge > 0)
                    Positioned(top: -6, right: -12, child: CountBadge(badge)),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                tab.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: kFontBody,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
