import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_bar_locale_actions.dart';
import '../data/diagnosis_providers.dart';
import '../data/diagnosis_repository.dart';
import '../domain/diagnosis_models.dart';

class DiagnosisResultScreen extends ConsumerStatefulWidget {
  const DiagnosisResultScreen(
      {required this.result, this.imageBytes, super.key});
  final DiagnosisResult result;
  final Uint8List? imageBytes;
  @override
  ConsumerState<DiagnosisResultScreen> createState() =>
      _DiagnosisResultScreenState();
}

class _DiagnosisResultScreenState extends ConsumerState<DiagnosisResultScreen> {
  String? _signedImageUrl;
  bool _imageLoading = false;
  bool _reviewRequested = false;
  bool _reviewPending = false;
  bool _reviewBusy = false;
  int _treatmentIndex = 0;

  @override
  void initState() {
    super.initState();
    _reviewPending = widget.result.status == 'pending_review';
    _reviewRequested = _reviewPending;
    if (widget.imageBytes == null && widget.result.imagePath.isNotEmpty) {
      _loadSignedImage();
    }
  }

  Future<void> _loadSignedImage() async {
    setState(() => _imageLoading = true);
    try {
      final url = await ref
          .read(diagnosisRepositoryProvider)
          .getSignedImageUrl(widget.result.id);
      if (mounted) setState(() => _signedImageUrl = url);
    } catch (_) {
      // Diagnosis text remains available if the short-lived private photo link is unavailable.
    } finally {
      if (mounted) setState(() => _imageLoading = false);
    }
  }

  Future<void> _requestReview() async {
    setState(() => _reviewBusy = true);
    try {
      await ref
          .read(diagnosisRepositoryProvider)
          .requestExpertReview(widget.result.id);
      if (!mounted) return;
      setState(() => _reviewRequested = true);
      ref.invalidate(diagnosisHistoryProvider);
      _message('crop_doctor.requested'.tr());
    } on DiagnosisException catch (error) {
      _message(error.message);
    } finally {
      if (mounted) setState(() => _reviewBusy = false);
    }
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
          SnackBar(content: Text(value), behavior: SnackBarBehavior.floating));
  }

  @override
  Widget build(BuildContext context) {
    final result = widget.result;
    final prediction = result.topPrediction;
    final color = result.confidence >= .75
        ? AppTheme.forest
        : result.confidence >= .5
            ? const Color(0xFFAA7213)
            : const Color(0xFF8A4A3C);
    return Scaffold(
      appBar: ScreenAppBar(
        title: Text('crop_doctor.result'.tr(),
            style: const TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          AppBarLocaleActions(
            speechText: 'read_aloud.diagnosis_result'.tr(args: [
              ('crops.${result.cropType}').tr(),
              prediction.name,
              '${(result.confidence * 100).round()}',
              _reviewPending
                  ? 'crop_doctor.review_pending_warning'.tr()
                  : result.confidenceBand == 'possible'
                      ? 'crop_doctor.possible_warning'.tr()
                      : result.confidenceBand == 'uncertain'
                          ? 'crop_doctor.uncertain_warning'.tr()
                          : result.reasoningSummary,
            ]),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
              children: [
                _photo(),
                const SizedBox(height: 14),
                _confidenceCard(prediction.name, color),
                if (_reviewPending) ...[
                  const SizedBox(height: 12),
                  _Notice(
                      icon: Icons.info_outline_rounded,
                      text: 'crop_doctor.review_pending_warning'.tr(),
                      color: const Color(0xFFFFF1D9)),
                ] else if (result.confidenceBand == 'possible' ||
                    result.confidenceBand == 'uncertain') ...[
                  const SizedBox(height: 12),
                  _Notice(
                      icon: Icons.info_outline_rounded,
                      text: result.confidenceBand == 'possible'
                          ? 'crop_doctor.possible_warning'.tr()
                          : 'crop_doctor.uncertain_warning'.tr(),
                      color: result.confidenceBand == 'possible'
                          ? const Color(0xFFFFF1D9)
                          : const Color(0xFFF7E6E2)),
                ],
                const SizedBox(height: 14),
                _card(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text('crop_doctor.possibilities'.tr(),
                          style: _sectionTitle(context)),
                      const SizedBox(height: 14),
                      if (result.predictions.isEmpty)
                        Text('crop_doctor.no_evidence'.tr(),
                            style: TextStyle(color: Colors.blueGrey.shade700))
                      else
                        for (var index = 0;
                            index < result.predictions.length;
                            index++)
                          _PredictionBar(
                              prediction: result.predictions[index],
                              rank: index + 1),
                    ])),
                const SizedBox(height: 14),
                _card(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text('crop_doctor.why'.tr(),
                          style: _sectionTitle(context)),
                      const SizedBox(height: 9),
                      Text(result.reasoningSummary,
                          style: TextStyle(
                              height: 1.5, color: Colors.blueGrey.shade800)),
                      if (prediction.pathogenScientificName.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(prediction.pathogenScientificName,
                            style:
                                const TextStyle(fontStyle: FontStyle.italic)),
                      ],
                      if (prediction.spreadingNature.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text('Spread in source: ${prediction.spreadingNature}',
                            style: TextStyle(color: Colors.blueGrey.shade700)),
                      ],
                      if (prediction.sourceVerified) ...[
                        const SizedBox(height: 6),
                        Text(
                          '${prediction.sourceName.isEmpty ? (context.locale.languageCode == 'ur' ? 'سرکاری ماخذ کی تصدیق' : 'Official source checked') : prediction.sourceName} · ${prediction.agronomistReviewStatus == 'approved' ? (context.locale.languageCode == 'ur' ? 'زرعی ماہر سے منظور شدہ' : 'agronomist reviewed') : (context.locale.languageCode == 'ur' ? 'زرعی ماہر کے جائزے کا منتظر' : 'awaiting agronomist review')}',
                          style: const TextStyle(
                              color: AppTheme.forest,
                              fontWeight: FontWeight.w700),
                        ),
                      ],
                      if (prediction.sourceReference.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        SelectableText(prediction.sourceReference),
                      ],
                      const SizedBox(height: 14),
                      Text('crop_doctor.visible_evidence'.tr(),
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 7),
                      if (prediction.visibleEvidence.isEmpty)
                        Text('crop_doctor.no_evidence'.tr(),
                            style: TextStyle(color: Colors.blueGrey.shade700))
                      else
                        for (final item in prediction.visibleEvidence)
                          Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                        Icons.check_circle_outline_rounded,
                                        color: AppTheme.forest,
                                        size: 19),
                                    const SizedBox(width: 8),
                                    Expanded(
                                        child: Text(item,
                                            style: TextStyle(
                                                height: 1.4,
                                                color:
                                                    Colors.blueGrey.shade800))),
                                  ])),
                    ])),
                const SizedBox(height: 14),
                _card(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Row(children: [
                        const Icon(Icons.info_outline_rounded,
                            color: Color(0xFF8A4A3C)),
                        const SizedBox(width: 8),
                        Text('crop_doctor.limitations'.tr(),
                            style: _sectionTitle(context))
                      ]),
                      const SizedBox(height: 10),
                      for (final item in result.limitations)
                        Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Text('•  $item',
                                style: TextStyle(
                                    height: 1.45,
                                    color: Colors.blueGrey.shade800))),
                    ])),
                const SizedBox(height: 14),
                _treatmentCard(),
                const SizedBox(height: 14),
                _weatherCard(),
                const SizedBox(height: 14),
                SizedBox(
                  height: 54,
                  child: _reviewRequested
                      ? OutlinedButton.icon(
                          onPressed: null,
                          icon: const Icon(Icons.hourglass_top_rounded),
                          label: Text((_reviewPending
                                  ? 'crop_doctor.review_pending'
                                  : 'crop_doctor.requested')
                              .tr()))
                      : FilledButton.tonalIcon(
                          onPressed: _reviewBusy ? null : _requestReview,
                          icon: _reviewBusy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.support_agent_rounded),
                          label: Text('crop_doctor.request_expert'.tr()),
                        ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                      color: const Color(0xFFFFF1D9),
                      borderRadius: BorderRadius.circular(18)),
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.warning_amber_rounded,
                            color: Color(0xFF8A5B12)),
                        const SizedBox(width: 10),
                        Expanded(
                            child: Text('crop_doctor.disclaimer'.tr(),
                                style: const TextStyle(
                                    height: 1.45,
                                    fontWeight: FontWeight.w600))),
                      ]),
                ),
                const SizedBox(height: 11),
                Center(
                    child: Text(
                        [
                          'AI-generated',
                          result.modelVersion,
                          result.promptVersion
                        ].where((value) => value.isNotEmpty).join(' · '),
                        style: Theme.of(context)
                            .textTheme
                            .labelSmall
                            ?.copyWith(color: Colors.blueGrey))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _photo() {
    final bytes = widget.imageBytes;
    final url = _signedImageUrl;
    if (bytes == null && (url == null || url.isEmpty)) {
      return Container(
        height: 100,
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(20)),
        child: Center(
          child: _imageLoading
              ? const CircularProgressIndicator()
              : Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.lock_outline_rounded,
                      color: AppTheme.forest),
                  const SizedBox(width: 8),
                  Text('crop_doctor.private_photo'.tr(),
                      style: TextStyle(color: Colors.blueGrey.shade700)),
                ]),
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Container(
        height: 260,
        width: double.infinity,
        color: Colors.black,
        child: bytes != null
            ? Image.memory(bytes, fit: BoxFit.contain)
            : Image.network(url!,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stack) => Center(
                    child: Text('crop_doctor.private_photo'.tr(),
                        style: const TextStyle(color: Colors.white)))),
      ),
    );
  }

  Widget _confidenceCard(String diseaseName, Color color) => _card(
        child: LayoutBuilder(builder: (context, constraints) {
          final compact = constraints.maxWidth < 480;
          final gauge = Column(children: [
            TweenAnimationBuilder<double>(
              tween: Tween(
                  begin: 0,
                  end: widget.result.confidence.clamp(0, 1).toDouble()),
              duration: const Duration(milliseconds: 1000),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) => SizedBox(
                width: 126,
                height: 126,
                child: Stack(alignment: Alignment.center, children: [
                  SizedBox(
                      width: 126,
                      height: 126,
                      child: CircularProgressIndicator(
                          value: value,
                          strokeWidth: 11,
                          backgroundColor: const Color(0xFFE7ECE8),
                          color: color,
                          strokeCap: StrokeCap.round)),
                  Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('${(value * 100).round()}%',
                        style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            color: color)),
                    Text('crop_doctor.confidence'.tr(),
                        style: const TextStyle(
                            fontSize: 10, color: Colors.blueGrey)),
                  ]),
                ]),
              ),
            ),
            const SizedBox(height: 7),
            _Tag(
                label: _confidenceLabel(widget.result.confidenceBand).tr(),
                color: color.withValues(alpha: .13),
                textColor: color),
            const SizedBox(height: 6),
            SizedBox(
              width: 156,
              child: Text('crop_doctor.confidence_note'.tr(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 10, height: 1.3, color: Colors.blueGrey)),
            ),
          ]);
          final details =
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(diseaseName,
                style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.ink)),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _Tag(
                  label:
                      '${'crop_doctor.severity'.tr()}: ${_severityLabel(widget.result.severity).tr()}',
                  color: const Color(0xFFEAF0F5)),
              _Tag(
                  label:
                      '${'crop_doctor.affected'.tr()} ${widget.result.affectedAreaPercent.round()}%',
                  color: const Color(0xFFEAF0F5)),
            ]),
            const SizedBox(height: 10),
            Text(('crops.${widget.result.cropType}').tr(),
                style: Theme.of(context)
                    .textTheme
                    .labelMedium
                    ?.copyWith(color: Colors.blueGrey)),
          ]);
          return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            if (!compact) ...[
              gauge,
              const SizedBox(width: 25),
              Expanded(child: details)
            ] else
              Expanded(
                  child: Column(
                      children: [gauge, const SizedBox(height: 16), details])),
          ]);
        }),
      );

  Widget _treatmentCard() {
    if (!widget.result.treatmentApproved) {
      return _card(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('crop_doctor.treatment'.tr(), style: _sectionTitle(context)),
        const SizedBox(height: 10),
        Text('crop_doctor.await_approved_guidance'.tr(),
            style: TextStyle(height: 1.5, color: Colors.blueGrey.shade800)),
      ]));
    }
    final labels = [
      'crop_doctor.organic',
      'crop_doctor.chemical',
      'crop_doctor.prevention'
    ];
    final content = [
      widget.result.treatments.organic,
      widget.result.treatments.chemical.isEmpty
          ? (widget.result.topPrediction.diseaseId == 'healthy'
              ? 'crop_doctor.healthy_no_chemical'.tr()
              : 'crop_doctor.no_chemical'.tr())
          : widget.result.treatments.chemical,
      widget.result.treatments.prevention,
    ];
    return _card(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('crop_doctor.treatment'.tr(), style: _sectionTitle(context)),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 7, children: [
        for (var index = 0; index < labels.length; index++)
          ChoiceChip(
              label: Text(labels[index].tr()),
              selected: _treatmentIndex == index,
              onSelected: (_) => setState(() => _treatmentIndex = index)),
      ]),
      const SizedBox(height: 14),
      Text(content[_treatmentIndex],
          style: TextStyle(height: 1.5, color: Colors.blueGrey.shade800)),
      const SizedBox(height: 12),
      if (widget.result.treatments.sourceReference.isNotEmpty) ...[
        Text('crop_doctor.knowledge_source'.tr(),
            style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        SelectableText(widget.result.treatments.sourceReference,
            style: const TextStyle(color: AppTheme.forest)),
      ],
    ]));
  }

  Widget _weatherCard() {
    final weather = widget.result.weather;
    return _card(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(Icons.cloud_outlined, color: AppTheme.forest),
        const SizedBox(width: 8),
        Text('crop_doctor.weather_timing'.tr(), style: _sectionTitle(context))
      ]),
      const SizedBox(height: 8),
      Text(
          weather.unavailable
              ? 'crop_doctor.weather_unavailable'.tr()
              : widget.result.weatherNote,
          style: TextStyle(height: 1.45, color: Colors.blueGrey.shade800)),
      if (!weather.unavailable) ...[
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (weather.temperatureC != null)
            _Tag(
                label: '${weather.temperatureC!.round()}°C',
                color: const Color(0xFFEAF0F5)),
          if (weather.humidityPercent != null)
            _Tag(
                label: '${weather.humidityPercent!.round()}% RH',
                color: const Color(0xFFEAF0F5)),
          if (weather.windKmh != null)
            _Tag(
                label: '${weather.windKmh!.round()} km/h',
                color: const Color(0xFFEAF0F5)),
        ]),
      ],
    ]));
  }

  Widget _card({required Widget child}) =>
      Card(child: Padding(padding: const EdgeInsets.all(18), child: child));
  TextStyle? _sectionTitle(BuildContext context) => Theme.of(context)
      .textTheme
      .titleMedium
      ?.copyWith(fontWeight: FontWeight.w800);
  String _confidenceLabel(String band) => switch (band) {
        'likely' => 'crop_doctor.likely',
        'possible' => 'crop_doctor.possible',
        _ => 'crop_doctor.uncertain',
      };
  String _severityLabel(String severity) => switch (severity) {
        'high' => 'crop_doctor.high',
        'moderate' => 'crop_doctor.moderate',
        _ => 'crop_doctor.low',
      };
}

class _PredictionBar extends StatelessWidget {
  const _PredictionBar({required this.prediction, required this.rank});
  final DiseasePrediction prediction;
  final int rank;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text(prediction.name,
                    style: const TextStyle(fontWeight: FontWeight.w700))),
            Text('${(prediction.confidence * 100).round()}%',
                style: const TextStyle(
                    fontWeight: FontWeight.w800, color: AppTheme.forest)),
          ]),
          const SizedBox(height: 6),
          ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                  value: prediction.confidence.clamp(0, 1).toDouble(),
                  minHeight: 8,
                  backgroundColor: const Color(0xFFE7ECE8),
                  color: rank == 1 ? AppTheme.forest : AppTheme.wheat)),
        ]),
      );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text, required this.color});
  final IconData icon;
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.all(15),
      decoration:
          BoxDecoration(color: color, borderRadius: BorderRadius.circular(18)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: AppTheme.ink),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(height: 1.4)))
      ]));
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.color, this.textColor});
  final String label;
  final Color color;
  final Color? textColor;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration:
          BoxDecoration(color: color, borderRadius: BorderRadius.circular(13)),
      child: Text(label,
          style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: textColor ?? AppTheme.ink)));
}
