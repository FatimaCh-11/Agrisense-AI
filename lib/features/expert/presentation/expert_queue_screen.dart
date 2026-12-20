import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_bar_locale_actions.dart';
import '../data/expert_review_repository.dart';
import '../domain/expert_review_models.dart';

class ExpertQueueScreen extends ConsumerStatefulWidget {
  const ExpertQueueScreen({super.key});
  @override
  ConsumerState<ExpertQueueScreen> createState() => _ExpertQueueScreenState();
}

class _ExpertQueueScreenState extends ConsumerState<ExpertQueueScreen> {
  List<ExpertReviewCase> _cases = [];
  String _search = '';
  String _cropFilter = 'all';
  String _severityFilter = 'all';
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final cases =
          await ref.read(expertReviewRepositoryProvider).pendingCases();
      if (mounted) {
        setState(() {
          _cases = cases;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: ScreenAppBar(
          title: Text('expert.queue_title'.tr()),
          actions: [
            AppBarLocaleActions(speechText: 'read_aloud.expert_queue'.tr()),
            IconButton(
                onPressed: _load,
                tooltip: 'common.retry'.tr(),
                icon: const Icon(Icons.refresh)),
            const SizedBox(width: 8),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _failed
                ? Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('expert.queue_error'.tr(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            shadows: AppTheme.wallpaperTextHalo)),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                        onPressed: _load,
                        icon: const Icon(Icons.refresh),
                        label: Text('common.retry'.tr())),
                  ]))
                : _cases.isEmpty
                    ? Center(
                        child: Padding(
                        padding: const EdgeInsets.all(28),
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.task_alt_rounded,
                              size: 56, color: Colors.white),
                          const SizedBox(height: 14),
                          Text('expert.queue_empty'.tr(),
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      shadows: AppTheme.wallpaperTextHalo)),
                        ]),
                      ))
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 900),
                            child: ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.all(16),
                              children: [
                                TextField(
                                  decoration: InputDecoration(
                                    prefixIcon: const Icon(Icons.search),
                                    hintText: 'expert.search'.tr(),
                                    border: const OutlineInputBorder(),
                                  ),
                                  onChanged: (value) => setState(() =>
                                      _search = value.trim().toLowerCase()),
                                ),
                                const SizedBox(height: 10),
                                DropdownButtonFormField<String>(
                                  initialValue: _cropFilter,
                                  decoration: InputDecoration(
                                      labelText: 'expert.filter_crop'.tr(),
                                      border: const OutlineInputBorder()),
                                  items: [
                                    DropdownMenuItem(
                                        value: 'all',
                                        child: Text('expert.all_crops'.tr())),
                                    for (final crop in [
                                      'wheat',
                                      'cotton',
                                      'maize',
                                      'rice',
                                      'potato',
                                      'sugarcane'
                                    ])
                                      DropdownMenuItem(
                                          value: crop,
                                          child: Text('crops.$crop'.tr())),
                                  ],
                                  onChanged: (value) => setState(
                                      () => _cropFilter = value ?? 'all'),
                                ),
                                const SizedBox(height: 10),
                                Wrap(spacing: 8, children: [
                                  for (final severity in [
                                    'all',
                                    'low',
                                    'moderate',
                                    'high'
                                  ])
                                    ChoiceChip(
                                      label: Text(severity == 'all'
                                          ? 'expert.all_severities'.tr()
                                          : 'crop_doctor.$severity'.tr()),
                                      selected: _severityFilter == severity,
                                      onSelected: (_) => setState(
                                          () => _severityFilter = severity),
                                    ),
                                ]),
                                const SizedBox(height: 8),
                                ..._filtered.map((reviewCase) => Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: _ReviewQueueCard(
                                        reviewCase: reviewCase,
                                        onTap: () async {
                                          final changed = await context.push<
                                                  bool>(
                                              '/expert-review/${reviewCase.diagnosis.id}');
                                          if (changed == true) _load();
                                        },
                                      ),
                                    )),
                                if (_filtered.isEmpty)
                                  Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 32),
                                      child: Center(
                                          child: Text(
                                              'expert.no_filter_match'.tr()))),
                              ],
                            ),
                          ),
                        ),
                      ),
      );

  List<ExpertReviewCase> get _filtered => _cases.where((item) {
        if (_cropFilter != 'all' && item.cropType != _cropFilter) return false;
        if (_severityFilter != 'all' &&
            item.diagnosis.severity != _severityFilter) {
          return false;
        }
        if (_search.isEmpty) return true;
        final haystack =
            '${item.farmerName} ${item.district} ${item.farmName} ${item.diagnosis.topPrediction.name}'
                .toLowerCase();
        return haystack.contains(_search);
      }).toList(growable: false);
}

class _ReviewQueueCard extends StatelessWidget {
  const _ReviewQueueCard({required this.reviewCase, required this.onTap});
  final ExpertReviewCase reviewCase;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final diagnosis = reviewCase.diagnosis;
    final prediction = diagnosis.topPrediction;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                  color: const Color(0xFFE4F1E8),
                  borderRadius: BorderRadius.circular(16)),
              child: const Icon(Icons.health_and_safety_outlined,
                  color: AppTheme.forest),
            ),
            const SizedBox(width: 14),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(
                      '${'crops.${reviewCase.cropType}'.tr()} · ${prediction.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 5),
                  Text(
                      '${'expert.farmer'.tr()}: ${reviewCase.farmerName}${reviewCase.district.isEmpty ? '' : ' · ${reviewCase.district}'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Text(
                      DateFormat.yMMMd(context.locale.languageCode)
                          .format(diagnosis.createdAt),
                      style: Theme.of(context).textTheme.labelSmall),
                ])),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('${(diagnosis.confidence * 100).round()}%',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, color: AppTheme.forest)),
              const SizedBox(height: 4),
              const Icon(Icons.chevron_right_rounded),
            ]),
          ]),
        ),
      ),
    );
  }
}
