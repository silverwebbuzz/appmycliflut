import 'package:flutter/material.dart';

/// The app's icon vocabulary.
///
/// The Stitch reference uses Google's Material Symbols (outlined, filled when
/// active). Every glyph here maps to the matching Material icon bundled with
/// Flutter, except [AppGlyph.stethoscope], which that font lacks and is
/// drawn to the same 24px grid and stroke weight.
enum AppGlyph {
  person(Icons.person_outline),
  chevronRight(Icons.chevron_right),
  plus(Icons.add),
  flask(Icons.biotech_outlined),
  document(Icons.description_outlined),
  prescription(Icons.assignment_outlined),
  search(Icons.search),
  pin(Icons.location_on_outlined),
  myLocation(Icons.my_location),
  calendar(Icons.calendar_month_outlined),
  chevronLeft(Icons.arrow_back),
  star(Icons.star),
  cart(Icons.shopping_cart_outlined),
  heart(Icons.favorite_border),
  heartFilled(Icons.favorite),
  check(Icons.check),
  trash(Icons.delete_outline),
  attach(Icons.attach_file),
  close(Icons.close),
  truck(Icons.local_shipping_outlined),
  phone(Icons.call_outlined),
  calendarCancel(Icons.event_busy_outlined),
  calendarRepeat(Icons.event_repeat_outlined),
  people(Icons.group_outlined),
  clock(Icons.schedule),

  // Added for the Stitch screens.
  stethoscope(null),
  home(Icons.home_outlined),
  homeFilled(Icons.home),
  calendarFilled(Icons.calendar_month),
  store(Icons.storefront_outlined),
  storeFilled(Icons.storefront),
  bell(Icons.notifications_none_outlined),
  logout(Icons.logout),
  settings(Icons.settings_outlined),
  tune(Icons.tune),
  upload(Icons.upload_file_outlined),
  download(Icons.download_outlined),
  eye(Icons.visibility_outlined),
  verified(Icons.verified_outlined),
  verifiedFilled(Icons.verified),
  bookmark(Icons.bookmark_border),
  bookmarkFilled(Icons.bookmark),
  chat(Icons.sms_outlined),
  video(Icons.videocam_outlined),
  support(Icons.support_agent),
  wifiOff(Icons.wifi_off),
  error(Icons.error_outline),
  spa(Icons.spa_outlined),
  water(Icons.water_drop_outlined),
  walk(Icons.directions_walk),
  payments(Icons.payments_outlined),
  help(Icons.help_outline),
  info(Icons.info_outline),
  alerts(Icons.notifications_active_outlined),
  lock(Icons.lock_outline),
  lockReset(Icons.lock_reset),
  medication(Icons.medication_outlined),
  heartPulse(Icons.monitor_heart_outlined),
  arrowForward(Icons.arrow_forward),
  arrowCircle(Icons.arrow_circle_right_outlined),
  expand(Icons.expand_more),
  shield(Icons.shield_outlined),
  records(Icons.folder_shared_outlined),
  share(Icons.share_outlined),
  gift(Icons.card_giftcard_outlined),
  edit(Icons.edit_outlined),
  checkCircle(Icons.check_circle_outline),
  taskAlt(Icons.task_alt),
  receipt(Icons.receipt_long_outlined),
  pharmacy(Icons.local_pharmacy_outlined),
  addCart(Icons.add_shopping_cart),
  healthSafety(Icons.health_and_safety_outlined),
  child(Icons.child_care_outlined),
  face(Icons.face_retouching_natural_outlined),
  premium(Icons.workspace_premium_outlined),
  policy(Icons.policy_outlined),
  darkMode(Icons.dark_mode_outlined),
  lightMode(Icons.light_mode_outlined),
  autoMode(Icons.brightness_auto_outlined),
  filter(Icons.filter_list);

  const AppGlyph(this.icon);

  /// Null only for glyphs drawn by hand.
  final IconData? icon;
}

class AppIcon extends StatelessWidget {
  const AppIcon(this.glyph, {super.key, this.size = 20, this.color});

  final AppGlyph glyph;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? IconTheme.of(context).color ?? const Color(0xFF111C2D);
    final icon = glyph.icon;
    if (icon != null) return Icon(icon, size: size, color: c);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _StethoscopePainter(c)),
    );
  }
}

/// Material Symbols "stethoscope", redrawn on the 24px grid.
class _StethoscopePainter extends CustomPainter {
  const _StethoscopePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24.0);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;

    // Ear tubes joining into a U.
    canvas.drawPath(
      Path()
        ..moveTo(5.5, 3)
        ..lineTo(5.5, 8)
        ..cubicTo(5.5, 10.5, 7.3, 12.3, 9.5, 12.3)
        ..cubicTo(11.7, 12.3, 13.5, 10.5, 13.5, 8)
        ..lineTo(13.5, 3),
      stroke,
    );
    // Tube down and round to the chest piece.
    canvas.drawPath(
      Path()
        ..moveTo(9.5, 12.3)
        ..lineTo(9.5, 15.5)
        ..cubicTo(9.5, 18.6, 11.8, 21, 14.6, 21)
        ..cubicTo(17.3, 21, 18.6, 19, 18.6, 16.8)
        ..lineTo(18.6, 15.2),
      stroke,
    );
    canvas.drawCircle(const Offset(18.6, 12.6), 2.5, stroke);
    // Ear tips.
    canvas.drawLine(const Offset(4.5, 3), const Offset(6.5, 3), stroke);
    canvas.drawLine(const Offset(12.5, 3), const Offset(14.5, 3), stroke);
  }

  @override
  bool shouldRepaint(_StethoscopePainter old) => old.color != color;
}
