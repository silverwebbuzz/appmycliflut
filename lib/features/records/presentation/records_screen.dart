import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format/format.dart';
import '../../../core/network/api_result.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_scaffold.dart';
import '../../../core/widgets/app_ui.dart';
import '../../family/data/family_providers.dart';
import '../../family/data/family_repository.dart';
import '../../family/domain/family_member.dart';
import '../../profile/data/profile_providers.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/domain/patient_profile.dart';
import '../../profile/presentation/profile_avatar.dart';
import '../data/records_providers.dart';
import '../domain/medical_record.dart';

/// Route segment for each vault: `/records/rx/…`, `/records/lab/…`.
extension RecordKindRoute on RecordKind {
  String get slug => this == RecordKind.prescription ? 'rx' : 'lab';

  static RecordKind fromSlug(String? s) =>
      s == 'lab' ? RecordKind.labReport : RecordKind.prescription;
}

/// Health tab ("My Health" in the Stitch design): profile facts, family
/// profiles, prescriptions and the patient's own lab-report vault.
///
/// The reference shows blood pressure and BMI tiles; the profile API holds
/// no vitals, so the tiles show the facts it does hold (blood group, age,
/// gender). Records carry metadata plus a file, so no medicine lines are
/// shown. A Bills segment has no endpoint and is left out.
class RecordsScreen extends ConsumerStatefulWidget {
  const RecordsScreen({super.key});

  @override
  ConsumerState<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends ConsumerState<RecordsScreen> {
  RecordKind _tab = RecordKind.prescription;
  final _results = <RecordKind, ApiResult<List<MedicalRecord>>>{};
  ApiResult<ProfileResult>? _profile;
  ApiResult<FamilyListResult>? _family;

  /// Family filter: null shows everyone's records.
  FamilyMember? _member;

  @override
  void initState() {
    super.initState();
    _load(_tab);
    _loadPeople();
  }

  Future<void> _loadPeople() async {
    final pf = ref.read(profileRepositoryProvider).get();
    final family = await ref.read(familyRepositoryProvider).list();
    final profile = await pf;
    if (!mounted) return;
    setState(() {
      _profile = profile;
      _family = family;
    });
  }

  Future<void> _load(RecordKind kind) async {
    final r = await ref.read(recordsRepositoryProvider).list(kind);
    if (!mounted) return;
    setState(() => _results[kind] = r);
  }

  Future<void> _refresh() => Future.wait([_load(_tab), _loadPeople()]);

  void _select(RecordKind kind) {
    setState(() => _tab = kind);
    if (!_results.containsKey(kind)) _load(kind);
  }

  Future<void> _add() async {
    final changed = await context.push<bool>('/records/${_tab.slug}/new');
    if (changed == true) _load(_tab);
  }

  Future<void> _open(MedicalRecord r) async {
    final changed = await context.push<bool>('/records/${r.kind.slug}/${r.id}');
    if (changed == true) _load(r.kind);
  }

  Future<void> _addMember() async {
    await context.push('/family/new');
    if (mounted) _loadPeople();
  }

  bool _matches(MedicalRecord r) {
    final m = _member;
    if (m == null) return true;
    if (m.isSelf) return r.familyMemberId == null || r.familyMemberId == m.id;
    return r.familyMemberId == m.id;
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final r = _results[_tab];
    final profile = switch (_profile) {
      ApiSuccess(:final value) => value.profile,
      _ => null,
    };
    final members = switch (_family) {
      ApiSuccess(:final value) => value.members,
      _ => const <FamilyMember>[],
    };
    final canAdd = switch (_family) {
      ApiSuccess(:final value) => value.canAdd,
      _ => false,
    };

    final list = switch (r) {
      ApiSuccess(:final value) => value.where(_matches).toList(),
      _ => const <MedicalRecord>[],
    };

    return RefreshIndicator(
      onRefresh: _refresh,
      child: AppTabPage(
        title: 'My Health',
        subtitle: _headerSub(profile),
        leading: profile == null
            ? const ProfileAvatarPlaceholder(size: 44)
            : ProfileAvatar(profile: profile, size: 44),
        actions: [
          AppCircleButton(
            glyph: AppGlyph.settings,
            tooltip: 'Profile & Settings',
            onTap: () async {
              await context.push('/more');
              if (mounted) _loadPeople();
            },
          ),
        ],
        children: [
          if (profile != null) ...[
            _FactsRow(profile: profile),
            const SizedBox(height: 6),
          ],

          if (members.isNotEmpty) ...[
            AppSectionLabel(
              'Family profiles',
              actionLabel: canAdd ? '+ Add member' : null,
              onAction: canAdd ? _addMember : null,
            ),
            // Not clipped at the page margin: a chip that doesn't fit runs
            // to the screen edge, which reads as "scroll for more".
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(
                children: [
                  _PersonChip(
                    label: 'Everyone',
                    selected: _member == null,
                    onTap: () => setState(() => _member = null),
                  ),
                  for (final m in members)
                    _PersonChip(
                      label: m.isSelf
                          ? '${m.name.split(' ').first} (Self)'
                          // "father (father)" when the name is the relation.
                          : (m.relation == null ||
                                  m.relation!.isEmpty ||
                                  m.relation!.trim().toLowerCase() ==
                                      m.name.trim().toLowerCase()
                              ? m.name
                              : '${m.name} (${m.relation})'),
                      selected: _member?.id == m.id,
                      self: m.isSelf,
                      onTap: () => setState(() => _member = m),
                      onLongPress: m.isSelf
                          ? null
                          : () async {
                              await context.push('/family/${m.id}');
                              if (mounted) _loadPeople();
                            },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
          ],

          AppSectionLabel(
            _tab == RecordKind.prescription
                ? 'Digital prescriptions'
                : 'Lab reports & records',
            trailing: r is ApiSuccess
                ? Text(
                    '${list.length} ${list.length == 1 ? 'record' : 'records'}',
                    style: Theme.of(context).textTheme.bodySmall,
                  )
                : null,
          ),
          AppSegmented<RecordKind>(
            values: RecordKind.values,
            value: _tab,
            onChanged: _select,
            labelOf: (k) =>
                k == RecordKind.prescription ? 'Prescriptions' : 'Lab reports',
          ),
          const SizedBox(height: 12),
          ...switch (r) {
            null => const [AppLoadingView()],
            ApiFailure() => [
                AppFailureView(
                  failure: r,
                  onRetry: () => _load(_tab),
                  signInMessage:
                      'Your prescriptions and reports are private to your '
                      'account. Sign in to see them.',
                ),
              ],
            ApiSuccess() when list.isEmpty => [
                AppPlaceholder(
                  icon: _tab == RecordKind.prescription
                      ? AppGlyph.prescription
                      : AppGlyph.document,
                  title: _tab == RecordKind.prescription
                      ? 'No prescriptions yet'
                      : 'No lab reports yet',
                  message: _tab == RecordKind.prescription
                      ? 'Prescriptions shared by your doctor will appear '
                          'here. You can also upload your own.'
                      : 'Upload a report to keep it in one place and share it '
                          'at your next visit.',
                  action: FilledButton(
                    onPressed: _add,
                    child: Text(_tab == RecordKind.prescription
                        ? 'Upload a prescription'
                        : 'Upload a report'),
                  ),
                ),
              ],
            ApiSuccess() => [
                for (final rec in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: rec.kind == RecordKind.prescription
                        ? _RxCard(record: rec, onOpen: () => _open(rec))
                        : _ReportCard(record: rec, onOpen: () => _open(rec)),
                  ),
                _UploadCard(
                  label: _tab == RecordKind.prescription
                      ? 'Upload a prescription'
                      : 'Upload a lab report',
                  onTap: _add,
                ),
              ],
          },

          const SizedBox(height: 18),
          _LinkCard(
            glyph: AppGlyph.bookmark,
            title: 'Saved Doctors',
            sub: 'Quick re-booking with your specialists',
            onTap: () => context.push('/saved-doctors'),
          ),
          const SizedBox(height: 10),
          _LinkCard(
            glyph: AppGlyph.spa,
            title: 'Wellness Hub',
            sub: 'Doctor-reviewed guides & saved tips',
            onTap: () => context.push('/health-tips'),
          ),
          SizedBox(height: t.isDark ? 8 : 4),
        ],
      ),
    );
  }

  String? _headerSub(PatientProfile? p) {
    if (p == null) return null;
    final parts = <String>[
      if (p.name.isNotEmpty) p.name,
      if (p.age != null) '${p.age} yrs',
      if (p.gender != null && p.gender!.isNotEmpty) _genderLabel(p.gender!),
    ];
    return parts.isEmpty ? null : parts.join(' • ');
  }
}

String _genderLabel(String g) => switch (g) {
      'M' => 'Male',
      'F' => 'Female',
      _ => g,
    };

class _FactsRow extends StatelessWidget {
  const _FactsRow({required this.profile});

  final PatientProfile profile;

  @override
  Widget build(BuildContext context) {
    final facts = <(String, String)>[
      ('Blood Group', profile.bloodGroup ?? '—'),
      ('Age', profile.age == null ? '—' : '${profile.age}'),
      (
        'Gender',
        profile.gender == null || profile.gender!.isEmpty
            ? '—'
            : _genderLabel(profile.gender!)
      ),
    ];
    final t = AppTokens.of(context);
    return Row(
      children: [
        for (final (i, (label, value)) in facts.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Container(
              decoration: t.cardDecoration,
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
              child: Column(
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      value,
                      // Mono for figures ("26", "O+"); a word like "Male"
                      // reads better in the body face.
                      style: i == 2
                          ? TextStyle(
                              fontFamily: kFontBody,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: t.ink,
                            )
                          : AppText.mono(
                              size: 20,
                              weight: FontWeight.w600,
                              color: i == 0 ? t.brand : t.ink,
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _PersonChip extends StatelessWidget {
  const _PersonChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.onLongPress,
    this.self = false,
  });

  final String label;
  final bool selected;
  final bool self;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final fg = selected ? t.onBrand : t.ink;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: selected ? t.brand : t.card,
        shape: StadiumBorder(
          side: BorderSide(color: selected ? t.brand : t.fieldLine),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (self) ...[
                  AppIcon(AppGlyph.person, size: 16, color: fg),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: kFontBody,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: fg,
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

class _RxCard extends StatelessWidget {
  const _RxCard({required this.record, required this.onOpen});

  final MedicalRecord record;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final who = [
      if (record.doctorName?.isNotEmpty ?? false) record.doctorName!,
      if (record.clinicName?.isNotEmpty ?? false) record.clinicName!,
    ].join(' • ');
    final notes = record.notes?.trim() ?? '';

    return AppCard(
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppStatusPill(
                record.isClinic ? 'From clinic' : 'Uploaded',
                tone: record.isClinic ? AppTone.brand : AppTone.muted,
              ),
              const Spacer(),
              AppIcon(AppGlyph.prescription, color: t.brand, size: 24),
            ],
          ),
          const SizedBox(height: 10),
          Text(record.label, style: text.titleMedium),
          if (who.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(who, style: text.bodyMedium?.copyWith(color: t.sub)),
          ],
          if (record.dateIso != null) ...[
            const SizedBox(height: 4),
            Text(
              'Issued ${formatDate(record.dateIso)}',
              style: AppText.mono(size: 12.5, color: t.sub),
            ),
          ],
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              decoration: t.insetDecoration,
              padding: const EdgeInsets.all(12),
              child: Text(
                notes,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: text.bodyMedium,
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: AppPrimaryButton(
                  label: 'Order Medicines',
                  compact: true,
                  onPressed: () => context.go('/shop'),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton(
                onPressed: onOpen,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                ),
                child: const Text('View Rx'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.record, required this.onOpen});

  final MedicalRecord record;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final meta = [
      if (record.dateIso != null) formatDate(record.dateIso),
      if (record.subtitle != null) record.subtitle!,
    ].join(' • ');

    return AppCard(
      onTap: onOpen,
      child: Row(
        children: [
          const AppIconTile(AppGlyph.records, tone: AppTone.info, size: 44),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(record.label, style: text.titleSmall),
                if (meta.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(meta, style: text.bodySmall),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          AppIcon(
            record.hasFile ? AppGlyph.download : AppGlyph.chevronRight,
            color: record.hasFile ? t.brand : t.ink,
            size: 22,
          ),
        ],
      ),
    );
  }
}

class _UploadCard extends StatelessWidget {
  const _UploadCard({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return AppCard(
      onTap: onTap,
      color: t.brandSoft,
      borderColor: t.brand.withValues(alpha: 0.35),
      child: Row(
        children: [
          AppIcon(AppGlyph.upload, color: t.brand, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: kFontBody,
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: t.brand,
              ),
            ),
          ),
          Text(
            'PDF, JPG, PNG',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _LinkCard extends StatelessWidget {
  const _LinkCard({
    required this.glyph,
    required this.title,
    required this.sub,
    required this.onTap,
  });

  final AppGlyph glyph;
  final String title;
  final String sub;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          AppIconTile(glyph, size: 44),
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
          AppIcon(AppGlyph.chevronRight, color: t.ink, size: 22),
        ],
      ),
    );
  }
}
