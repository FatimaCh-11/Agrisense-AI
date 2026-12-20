import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_bar_locale_actions.dart';
import '../data/diagnosis_providers.dart';
import '../domain/diagnosis_models.dart';

class DiagnosisHistoryScreen extends ConsumerWidget {
  const DiagnosisHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(diagnosisHistoryProvider);
    return Scaffold(
      appBar: ScreenAppBar(
          title: Text('crop_doctor.history_title'.tr(),
              style: const TextStyle(fontWeight: FontWeight.w800)),
          actions: [
            AppBarLocaleActions(
                speechText: 'read_aloud.diagnosis_history'.tr())
          ]),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: history.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.cloud_off_rounded,
                        size: 44, color: AppTheme.forest),
                    const SizedBox(height: 12),
                    Text('crop_doctor.history_error'.tr(),
                        textAlign: TextAlign.center),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                        onPressed: () =>
                            ref.invalidate(diagnosisHistoryProvider),
                        icon: const Icon(Icons.refresh_rounded),
                        label: Text('crop_doctor.retry'.tr())),
                  ]),
                ),
              ),
              data: (items) => items.isEmpty
                  ? _EmptyHistory(
                      onNewDiagnosis: () => context.go('/crop-doctor'))
                  : RefreshIndicator(
                      onRefresh: () async =>
                          ref.invalidate(diagnosisHistoryProvider),
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
                        itemCount: items.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(height: 10),
                        itemBuilder: (context, index) =>
                            _HistoryCard(result: items[index]),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.result});
  final DiagnosisResult result;
  @override
  Widget build(BuildContext context) {
    final top = result.topPrediction;
    final color = result.confidence >= .75
        ? AppTheme.forest
        : result.confidence >= .5
            ? const Color(0xFFAA7213)
            : const Color(0xFF8A4A3C);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () => context.push('/diagnosis-result',
            extra: DiagnosisRouteData(result: result)),
        child: Padding(
          padding: const EdgeInsets.all(17),
          child: Row(children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                  color: const Color(0xFFE6F0E8),
                  borderRadius: BorderRadius.circular(16)),
              child: const Icon(Icons.spa_rounded,
                  color: AppTheme.forest, size: 28),
            ),
            const SizedBox(width: 13),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(top.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: AppTheme.ink)),
                  const SizedBox(height: 5),
                  Text(
                      DateFormat.yMMMd(context.locale.languageCode)
                          .add_jm()
                          .format(result.createdAt.toLocal()),
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: Colors.blueGrey)),
                  const SizedBox(height: 7),
                  Wrap(spacing: 7, runSpacing: 6, children: [
                    _Tag(
                        label: _statusLabel(result.status).tr(),
                        color: result.status == 'pending_review'
                            ? const Color(0xFFFFF1D9)
                            : const Color(0xFFE7F1E9)),
                    _Tag(
                        label: '${(result.confidence * 100).round()}%',
                        color: color.withValues(alpha: .12),
                        textColor: color),
                    if (result.cropType != 'unknown')
                      _Tag(
                          label: ('crops.${result.cropType}').tr(),
                          color: const Color(0xFFEAF0F5)),
                  ]),
                ])),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right_rounded, color: Colors.blueGrey),
          ]),
        ),
      ),
    );
  }

  String _statusLabel(String status) => switch (status) {
        'pending_review' => 'crop_doctor.review_pending',
        'expert_confirmed' => 'crop_doctor.expert_confirmed',
        'expert_corrected' => 'crop_doctor.expert_corrected',
        _ => 'crop_doctor.ai_only',
      };
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory({required this.onNewDiagnosis});
  final VoidCallback onNewDiagnosis;
  @override
  Widget build(BuildContext context) => Center(
          child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 118,
              height: 118,
              decoration: const BoxDecoration(
                  color: Color(0xFFE5F0E8), shape: BoxShape.circle),
              child: const Icon(Icons.history_rounded,
                  color: AppTheme.forest, size: 56)),
          const SizedBox(height: 18),
          Text('crop_doctor.history_empty'.tr(),
              textAlign: TextAlign.center,
              style: TextStyle(height: 1.5, color: Colors.blueGrey.shade700)),
          const SizedBox(height: 16),
          FilledButton.icon(
              onPressed: onNewDiagnosis,
              icon: const Icon(Icons.add_a_photo_rounded),
              label: Text('crop_doctor.analyse'.tr())),
        ]),
      ));
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.color, this.textColor});
  final String label;
  final Color color;
  final Color? textColor;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
            color: color, borderRadius: BorderRadius.circular(12)),
        child: Text(label,
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: textColor ?? AppTheme.ink)),
      );
}
