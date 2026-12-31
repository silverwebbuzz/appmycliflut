import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/files/file_actions.dart';
import '../../../core/format/format.dart';
import '../../../core/network/api_result.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_ui.dart';
import '../data/records_providers.dart';
import '../domain/medical_record.dart';

/// One prescription or lab report: its metadata plus the attached file.
/// Laid out after the Stitch "Lab Report" screen.
///
/// The database stores a file and a label snapshot only — no medicine lines,
/// results or ranges — so the design's parameter table is replaced by the
/// record's real details, and the attached file is shown below. Images show
/// inline; PDFs open in the system viewer. Both are fetched with the Bearer
/// header, since `?action=file` is not public.
///
/// Pops `true` when the record was removed, so the list can refresh.
class RecordDetailScreen extends ConsumerStatefulWidget {
  const RecordDetailScreen({super.key, required this.kind, required this.id});

  final RecordKind kind;
  final int id;

  @override
  ConsumerState<RecordDetailScreen> createState() => _RecordDetailScreenState();
}

class _RecordDetailScreenState extends ConsumerState<RecordDetailScreen> {
  ApiResult<MedicalRecord>? _result;
  Uint8List? _bytes;
  String? _fileError;
  bool _fileLoading = false;
  bool _removing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await ref.read(recordsRepositoryProvider).detail(widget.kind, widget.id);
    if (!mounted) return;
    setState(() => _result = r);
    if (r case ApiSuccess(:final value) when value.isImage) _fetchFile();
  }

  Future<Uint8List?> _fetchFile() async {
    if (_bytes != null) return _bytes;
    setState(() {
      _fileLoading = true;
      _fileError = null;
    });
    final r = await ref.read(recordsRepositoryProvider).file(widget.kind, widget.id);
    if (!mounted) return null;
    setState(() {
      _fileLoading = false;
      switch (r) {
        case ApiSuccess(:final value):
          _bytes = value;
        case ApiFailure():
          _fileError = friendlyMessage(r);
      }
    });
    return _bytes;
  }

  Future<void> _openExternally(MedicalRecord rec) async {
    final bytes = await _fetchFile();
    if (bytes == null || !mounted) return;
    final ext = rec.isPdf ? 'pdf' : (rec.fileMime?.split('/').last ?? 'jpg');
    final err = await openBytesExternally(bytes, '${rec.kind.name}-${rec.id}.$ext');
    if (err != null && mounted) showAppSnack(context, err);
  }

  Future<void> _remove(MedicalRecord rec) async {
    final ok = await confirmAction(
      context,
      title: 'Delete this ${rec.kind.label.toLowerCase()}?',
      message: 'It will be removed from your records.',
      confirmLabel: 'Delete',
    );
    if (!ok || !mounted) return;
    setState(() => _removing = true);
    final r = await ref.read(recordsRepositoryProvider).remove(rec.kind, rec.id);
    if (!mounted) return;
    setState(() => _removing = false);
    switch (r) {
      case ApiSuccess():
        context.pop(true);
      case ApiFailure():
        showAppSnack(context, friendlyMessage(r));
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    final isRx = widget.kind == RecordKind.prescription;
    final rec = r is ApiSuccess<MedicalRecord> ? r.value : null;
    return AppSubPage(
      title: isRx ? 'Prescription' : 'Lab Report',
      subtitle: '${isRx ? 'Rx' : 'Report'} #${widget.id}',
      fallbackRoute: '/records',
      actions: [
        if (rec != null && rec.hasFile)
          AppCircleButton(
            glyph: AppGlyph.download,
            tooltip: rec.isPdf ? 'Open PDF' : 'Open file',
            color: AppTokens.of(context).brand,
            onTap: () => _openExternally(rec),
          ),
      ],
      bottomBar: rec == null
          ? null
          : AppPrimaryButton(
              label: isRx ? 'Consult Doctor' : 'Consult Doctor with Report',
              onPressed: () => context.go('/doctors'),
            ),
      children: switch (r) {
        null => const [AppLoadingView()],
        ApiFailure() => [AppFailureView(failure: r, onRetry: _load)],
        ApiSuccess(:final value) => _content(context, value),
      },
    );
  }

  List<Widget> _content(BuildContext context, MedicalRecord rec) {
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final isRx = rec.kind == RecordKind.prescription;
    final metaLine = [
      if (rec.dateIso != null)
        '${isRx ? 'Issued' : 'Collected'} ${formatDate(rec.dateIso)}',
      if (rec.labName?.isNotEmpty ?? false) rec.labName!,
    ].join(' • ');

    final rows = <(String, String)>[
      if (rec.testType != null) ('Test type', rec.testType!),
      if (rec.labName != null) ('Lab', rec.labName!),
      if (rec.doctorName != null) ('Doctor', rec.doctorName!),
      if (rec.clinicName != null) ('Clinic', rec.clinicName!),
      if (rec.dateIso != null)
        (isRx ? 'Issued on' : 'Reported on', formatDate(rec.dateIso)),
      ('Attachment', !rec.hasFile ? 'None' : (rec.isPdf ? 'PDF' : 'Image')),
    ];

    return [
      AppCard(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppStatusPill(
                    rec.isClinic ? 'Shared by clinic' : 'Uploaded by you',
                    tone: rec.isClinic ? AppTone.ok : AppTone.muted,
                  ),
                  const SizedBox(height: 8),
                  Text(rec.label, style: text.titleLarge),
                  if (metaLine.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(metaLine, style: AppText.mono(size: 12.5, color: t.sub)),
                  ],
                ],
              ),
            ),
            if (rec.isClinic) ...[
              const SizedBox(width: 10),
              AppIcon(AppGlyph.verified, color: t.brand, size: 30),
            ],
          ],
        ),
      ),
      const SizedBox(height: 18),
      Container(
        decoration: t.cardDecoration,
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: t.field,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Expanded(child: Text('Detail', style: text.labelLarge)),
                  Text('Value', style: text.labelLarge),
                ],
              ),
            ),
            for (final (i, (k, v)) in rows.indexed)
              Container(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: t.line)),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: Text(k, style: text.titleSmall)),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        v,
                        textAlign: TextAlign.right,
                        style: i == rows.length - 1 || k.endsWith(' on')
                            ? AppText.mono(size: 14, color: t.ink)
                            : text.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      if (rec.notes != null) ...[
        const AppSectionLabel('Notes'),
        AppNote(rec.notes!, tone: AppTone.brand),
      ],
      if (rec.hasFile) ...[
        const AppSectionLabel('File'),
        if (_bytes != null && rec.isImage)
          GestureDetector(
            onTap: () => _openExternally(rec),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.card),
              child: Image.memory(_bytes!, fit: BoxFit.contain),
            ),
          )
        else if (_fileLoading)
          const AppLoadingView(count: 1)
        else if (_fileError != null)
          AppNote(_fileError!, tone: AppTone.err),
        const SizedBox(height: 10),
        AppSoftButton(
          label: rec.isPdf ? 'Open PDF' : 'Open full size',
          glyph: AppGlyph.eye,
          busy: _fileLoading,
          onTap: () => _openExternally(rec),
        ),
      ],
      const SizedBox(height: 22),
      AppSoftButton(
        label: 'Delete',
        glyph: AppGlyph.trash,
        tone: AppTone.err,
        busy: _removing,
        onTap: () => _remove(rec),
      ),
    ];
  }
}
