import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/format/format.dart';
import '../../../core/network/api_result.dart';
import '../../../core/network/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../core/widgets/app_ui.dart';
import '../../appointments/data/appointments_repository.dart';
import '../../appointments/domain/appointment.dart';
import '../../shop/data/store_repository.dart';
import '../../shop/domain/store_models.dart';

/// Notifications & Help, after the Stitch screen of that name.
///
/// "Recent updates" is assembled from data the app already has (the next
/// visit from `home.php`, the latest orders from the store); there is no
/// separate notification feed in the API. "Need help?" uses the support
/// contacts from `config.php`.
class HelpScreen extends ConsumerStatefulWidget {
  const HelpScreen({super.key});

  @override
  ConsumerState<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends ConsumerState<HelpScreen> {
  bool _loading = true;
  Appointment? _next;
  List<OrderListItem> _orders = const [];
  String? _email;
  String? _phone;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final homeF = ref.read(appointmentsRepositoryProvider).home();
    final ordersF = ref.read(storeRepositoryProvider).orders();
    final cfg = await ref.read(apiClientProvider).get('/config.php');
    final home = await homeF;
    final orders = await ordersF;
    if (!mounted) return;
    setState(() {
      _loading = false;
      _next = home is ApiSuccess<HomeSummary> ? home.value.nextAppointment : null;
      _orders = orders is ApiSuccess<List<OrderListItem>>
          ? orders.value.take(3).toList()
          : const [];
      if (cfg case ApiSuccess(:final value)) {
        final s = value['support'];
        if (s is Map) {
          _email = s['email']?.toString();
          _phone = s['phone']?.toString();
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final updates = <Widget>[
      if (_next != null)
        _UpdateRow(
          glyph: AppGlyph.calendar,
          tone: AppTone.brand,
          title: _next!.isLead
              ? 'Request sent to ${_next!.title}'
              : 'Upcoming visit with ${_next!.title}',
          sub: _next!.whenLabel.isEmpty ? _next!.statusLabel : _next!.whenLabel,
          onTap: () => context.go('/appointments'),
        ),
      for (final o in _orders)
        _UpdateRow(
          glyph: AppGlyph.truck,
          tone: AppTone.info,
          title: 'Order #${o.orderNo} · ${o.statusLabel}',
          sub: [
            if (o.placedAt != null) formatDate(o.placedAt),
            formatPaise(o.grandTotalPaise),
          ].join(' • '),
          onTap: () => context.push('/shop/orders/${o.orderNo}'),
        ),
    ];

    return AppSubPage(
      title: 'Notifications & Help',
      onRefresh: _load,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text('Recent updates', style: text.headlineSmall),
        ),
        if (_loading)
          const AppLoadingView(count: 1)
        else if (updates.isEmpty)
          const AppPlaceholder(
            icon: AppGlyph.bell,
            title: 'You’re all caught up',
            message: 'Booking and order updates will show up here.',
          )
        else
          AppGroup(
            children: [
              for (final (i, u) in updates.indexed)
                i == updates.length - 1
                    ? u
                    : DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border(bottom: BorderSide(color: t.line)),
                        ),
                        child: u,
                      ),
            ],
          ),
        const SizedBox(height: 18),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Need help?', style: text.headlineSmall),
              const SizedBox(height: 6),
              Text(
                'Our care team can help with bookings, orders and your '
                'account.',
                style: text.bodyMedium?.copyWith(color: t.sub),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: AppPrimaryButton(
                      label: 'Email Support',
                      compact: true,
                      onPressed: () => launchUrl(Uri(
                        scheme: 'mailto',
                        path: _email ?? 'hello@eclinicpro.com',
                      )),
                    ),
                  ),
                  if (_phone != null && _phone!.isNotEmpty) ...[
                    const SizedBox(width: 10),
                    AppSoftButton(
                      label: 'Call',
                      height: 44,
                      onTap: () => launchUrl(Uri(scheme: 'tel', path: _phone)),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _UpdateRow extends StatelessWidget {
  const _UpdateRow({
    required this.glyph,
    required this.tone,
    required this.title,
    required this.sub,
    this.onTap,
  });

  final AppGlyph glyph;
  final AppTone tone;
  final String title;
  final String sub;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            AppIconTile(glyph, tone: tone, size: 44, circle: true),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: text.titleSmall),
                  const SizedBox(height: 2),
                  Text(sub, style: text.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
