import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_bar_locale_actions.dart';
import '../data/expert_review_repository.dart';
import '../domain/expert_review_models.dart';

class ExpertReviewDetailScreen extends ConsumerStatefulWidget {
  const ExpertReviewDetailScreen({required this.diagnosisId, super.key});
  final String diagnosisId;
  @override
  ConsumerState<ExpertReviewDetailScreen> createState() =>
      _ExpertReviewDetailScreenState();
}

class _ExpertReviewDetailScreenState
    extends ConsumerState<ExpertReviewDetailScreen> {
  final _notes = TextEditingController();
  ExpertReviewCase? _reviewCase;
  List<KnowledgeBaseDisease> _knowledge = [];
  String? _imageUrl;
  String? _correctedId;
  bool _loading = true, _failed = false, _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final repo = ref.read(expertReviewRepositoryProvider);
      final reviewCase = await repo.caseById(widget.diagnosisId);
      final knowledge = await repo.knowledgeForCrop(reviewCase.cropType);
      String? imageUrl;
      try {
        imageUrl = await repo.signedImageUrl(widget.diagnosisId);
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _reviewCase = reviewCase;
        _knowledge = knowledge;
        _imageUrl = imageUrl;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  KnowledgeBaseDisease? get _sourceDisease {
    final reviewCase = _reviewCase;
    if (reviewCase == null || _knowledge.isEmpty) return null;
    for (final disease in _knowledge) {
      if (disease.id == reviewCase.topDiseaseId) return disease;
    }
    final name = reviewCase.diagnosis.topPrediction.name.toLowerCase();
    for (final disease in _knowledge) {
      if (disease.nameEn.toLowerCase() == name ||
          disease.nameUr == reviewCase.diagnosis.topPrediction.name) {
        return disease;
      }
    }
    return null;
  }

  Future<void> _submit(String verdict) async {
    final reviewCase = _reviewCase;
    final notes = _notes.text.trim();
    if (reviewCase == null || _saving) return;
    if (notes.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('expert.notes_required'.tr())));
      return;
    }
    if (verdict == 'corrected' && _correctedId == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('expert.choose_disease'.tr())));
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(expertReviewRepositoryProvider).submit(
            diagnosisId: reviewCase.diagnosis.id,
            verdict: verdict,
            correctedDiseaseId: verdict == 'corrected' ? _correctedId : null,
            notes: notes,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('expert.submit_error'.tr())));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: ScreenAppBar(
          title: Text('expert.review_title'.tr()),
          actions: [
            AppBarLocaleActions(speechText: 'read_aloud.expert_review'.tr())
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _failed || _reviewCase == null
                ? Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('expert.case_error'.tr()),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                        onPressed: _load,
                        icon: const Icon(Icons.refresh),
                        label: Text('common.retry'.tr())),
                  ]))
                : _reviewBody(_reviewCase!),
      );

  Widget _reviewBody(ExpertReviewCase item) {
    final source = _sourceDisease;
    return SafeArea(
        child: Center(
            child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1180),
      child: ListView(padding: const EdgeInsets.all(16), children: [
        _caseHeader(item),
        const SizedBox(height: 12),
        LayoutBuilder(builder: (context, constraints) {
          final image = _photoCard();
          final ai = _aiCard(item);
          final kb = _knowledgeCard(source);
          if (constraints.maxWidth >= 820) {
            return Column(children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: image),
                const SizedBox(width: 12),
                Expanded(child: ai)
              ]),
              const SizedBox(height: 12),
              kb,
            ]);
          }
          return Column(children: [
            image,
            const SizedBox(height: 10),
            ai,
            const SizedBox(height: 10),
            kb
          ]);
        }),
        const SizedBox(height: 12),
        _decisionCard(),
        const SizedBox(height: 20),
        Text('crop_doctor.disclaimer'.tr(),
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center),
      ]),
    )));
  }

  Widget _caseHeader(ExpertReviewCase item) => Card(
          child: Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
            spacing: 14,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const CircleAvatar(
                  backgroundColor: Color(0xFFE4F1E8),
                  child: Icon(Icons.person_outline, color: AppTheme.forest)),
              Text(item.farmerName,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 17)),
              Chip(
                  avatar: const Icon(Icons.grass, size: 16),
                  label: Text('crops.${item.cropType}'.tr())),
              if (item.variety.isNotEmpty) Text(item.variety),
              if (item.farmName.isNotEmpty) Text(item.farmName),
              if (item.district.isNotEmpty) Text(item.district),
              Text(DateFormat.yMMMd(context.locale.languageCode)
                  .format(item.diagnosis.createdAt)),
            ]),
      ));

  Widget _photoCard() => _card('expert.leaf_photo'.tr(),
      child: _imageUrl == null
          ? Column(children: [
              const Icon(Icons.image_not_supported_outlined, size: 48),
              Text('expert.photo_unavailable'.tr()),
              TextButton.icon(
                  onPressed: () async {
                    try {
                      final url = await ref
                          .read(expertReviewRepositoryProvider)
                          .signedImageUrl(widget.diagnosisId);
                      if (mounted) setState(() => _imageUrl = url);
                    } catch (_) {}
                  },
                  icon: const Icon(Icons.refresh),
                  label: Text('common.retry'.tr())),
            ])
          : ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: InteractiveViewer(
                minScale: .8,
                maxScale: 5,
                child: Image.network(
                  _imageUrl!,
                  fit: BoxFit.contain,
                  width: double.infinity,
                  height: 320,
                  errorBuilder: (_, __, ___) =>
                      Center(child: Text('expert.photo_unavailable'.tr())),
                ),
              ),
            ));

  Widget _aiCard(ExpertReviewCase item) {
    final diagnosis = item.diagnosis;
    return _card('expert.ai_assessment'.tr(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (diagnosis.predictions.isEmpty)
            Text('expert.no_prediction'.tr())
          else
            ...diagnosis.predictions.take(3).map((prediction) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                              child: Text(prediction.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700))),
                          Text('${(prediction.confidence * 100).round()}%')
                        ]),
                        const SizedBox(height: 4),
                        LinearProgressIndicator(
                            value:
                                prediction.confidence.clamp(0, 1).toDouble()),
                        if (prediction.visibleEvidence.isNotEmpty)
                          Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                  prediction.visibleEvidence.join(' · '),
                                  style:
                                      Theme.of(context).textTheme.bodySmall)),
                      ]),
                )),
          if (diagnosis.reasoningSummary.isNotEmpty)
            Text(diagnosis.reasoningSummary),
          const Divider(height: 24),
          Text(
              '${'crop_doctor.confidence'.tr()}: ${(diagnosis.confidence * 100).round()}% · ${diagnosis.severity}',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          if (diagnosis.limitations.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('crop_doctor.limitations'.tr(),
                style: const TextStyle(fontWeight: FontWeight.w700)),
            ...diagnosis.limitations.map((line) => Text('• $line')),
          ],
        ]));
  }

  Widget _knowledgeCard(KnowledgeBaseDisease? disease) =>
      _card('expert.knowledge_entry'.tr(),
          child: disease == null
              ? Text('expert.no_kb_match'.tr())
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${disease.nameEn} / ${disease.nameUr}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 17)),
                  const SizedBox(height: 8),
                  _kbLine('expert.symptoms'.tr(), disease.symptoms),
                  _kbLine('expert.causes'.tr(), disease.causes),
                  _kbLine('crop_doctor.organic'.tr(), disease.organicTreatment),
                  _kbLine(
                      'crop_doctor.chemical'.tr(), disease.chemicalTreatment),
                  _kbLine('crop_doctor.prevention'.tr(), disease.prevention),
                  const SizedBox(height: 8),
                  Text('${'expert.reference'.tr()}: ${disease.sourceReference}',
                      style: Theme.of(context).textTheme.labelSmall),
                ]));

  Widget _kbLine(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text.rich(TextSpan(children: [
          TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          TextSpan(text: value)
        ])),
      );

  Widget _decisionCard() => _card('expert.decision_title'.tr(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('expert.decision_help'.tr()),
        const SizedBox(height: 12),
        TextFormField(
          controller: _notes,
          minLines: 3,
          maxLines: 6,
          maxLength: 2000,
          decoration: InputDecoration(
              labelText: 'expert.notes'.tr(),
              border: const OutlineInputBorder(),
              alignLabelWithHint: true),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: _correctedId,
          decoration: InputDecoration(
              labelText: 'expert.corrected_disease'.tr(),
              border: const OutlineInputBorder()),
          items: _knowledge
              .map((disease) => DropdownMenuItem(
                  value: disease.id,
                  child: Text('${disease.nameEn} / ${disease.nameUr}',
                      overflow: TextOverflow.ellipsis)))
              .toList(),
          onChanged:
              _saving ? null : (value) => setState(() => _correctedId = value),
        ),
        const SizedBox(height: 14),
        Wrap(spacing: 10, runSpacing: 8, children: [
          FilledButton.icon(
            onPressed: _saving ? null : () => _submit('confirmed'),
            icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.check_circle_outline),
            label: Text('expert.confirm'.tr()),
          ),
          OutlinedButton.icon(
            onPressed: _saving ? null : () => _submit('corrected'),
            icon: const Icon(Icons.edit_note_rounded),
            label: Text('expert.correct'.tr()),
          ),
        ]),
      ]));

  Widget _card(String title, {required Widget child}) => Card(
          child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          child,
        ]),
      ));
}
