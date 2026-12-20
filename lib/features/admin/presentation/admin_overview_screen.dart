import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map_marker_cluster/flutter_map_marker_cluster.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/theme/app_theme.dart';
import '../data/admin_repository.dart';
import '../domain/admin_models.dart';

class AdminOverviewScreen extends ConsumerStatefulWidget {
  const AdminOverviewScreen({super.key});
  @override
  ConsumerState<AdminOverviewScreen> createState() =>
      _AdminOverviewScreenState();
}

class _AdminOverviewScreenState extends ConsumerState<AdminOverviewScreen> {
  int _days = 30;
  AdminDashboardData? _data;
  bool _loading = true, _failed = false, _generating = false;
  late DateTime _from, _to;

  @override
  void initState() {
    super.initState();
    _to = DateTime.now();
    _from = _to.subtract(const Duration(days: 29));
    _load();
  }

  Future<void> _load({bool generateReport = false}) async {
    setState(() {
      _loading = _data == null;
      _failed = false;
      _generating = generateReport;
    });
    try {
      final data = await ref.read(adminRepositoryProvider).report(
            from: _from,
            to: _to,
            language: context.locale.languageCode == 'ur' ? 'ur' : 'en',
            generateAiReport: generateReport,
          );
      if (mounted) {
        setState(() {
          _data = data;
          _loading = false;
        });
      }
    } catch (error, stackTrace) {
      debugPrint('Admin report request failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  void _selectDays(int days) {
    setState(() {
      _days = days;
      _to = DateTime.now();
      _from = _to.subtract(Duration(days: days - 1));
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_failed && _data == null) {
      return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Card(
                child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Text('admin.report_error'.tr(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w700))))),
        const SizedBox(height: 12),
        FilledButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh),
            label: Text('common.retry'.tr())),
      ]));
    }
    final data = _data;
    if (data == null) return const SizedBox.shrink();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('admin.period'.tr(),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                for (final days in [30, 90, 365])
                  ChoiceChip(
                      label: Text('admin.last_days'.tr(args: ['$days'])),
                      selected: _days == days,
                      onSelected: (_) => _selectDays(days)),
                Text(
                    '${DateFormat.yMMMd(context.locale.languageCode).format(_from)} – ${DateFormat.yMMMd(context.locale.languageCode).format(_to)}',
                    style: Theme.of(context).textTheme.labelMedium),
              ]),
          if (_failed) ...[
            const SizedBox(height: 8),
            Card(
                child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text('admin.report_error'.tr(),
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                            fontWeight: FontWeight.w700)))),
          ],
          const SizedBox(height: 14),
          _kpis(data),
          const SizedBox(height: 14),
          _card('admin.diagnoses_over_time'.tr(), child: _timeline(data)),
          const SizedBox(height: 14),
          _card('admin.disease_hotspots'.tr(), child: _outbreakMap(data)),
          const SizedBox(height: 14),
          LayoutBuilder(builder: (context, constraints) {
            final width = constraints.maxWidth >= 760
                ? (constraints.maxWidth - 12) / 2
                : constraints.maxWidth;
            return Wrap(spacing: 12, runSpacing: 12, children: [
              SizedBox(
                  width: width,
                  child: _metricList('admin.by_disease'.tr(), data.byDisease,
                      cropAware: true)),
              SizedBox(
                  width: width,
                  child: _metricList('admin.by_crop'.tr(), data.byCrop)),
              SizedBox(
                  width: width,
                  child:
                      _metricList('admin.by_district'.tr(), data.byDistrict)),
            ]);
          }),
          const SizedBox(height: 14),
          _card('admin.ai_report'.tr(),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('admin.ai_report_note'.tr()),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: _generating
                          ? null
                          : () => _load(generateReport: true),
                      icon: _generating
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.auto_awesome_outlined),
                      label: Text(_generating
                          ? 'admin.generating'.tr()
                          : 'admin.generate_report'.tr()),
                    ),
                    if (data.aiReport != null) ...[
                      const Divider(height: 24),
                      SelectableText(data.aiReport!,
                          style: const TextStyle(height: 1.55)),
                    ],
                  ])),
          const SizedBox(height: 16),
          Text('admin.aggregate_disclaimer'.tr(),
              style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }

  Widget _kpis(AdminDashboardData data) =>
      LayoutBuilder(builder: (context, constraints) {
        final columns = constraints.maxWidth > 780 ? 4 : 2;
        final items = [
          (
            Icons.people_outline,
            'admin.users_total'.tr(),
            '${data.totalUsers}',
            '${data.farmers} ${'admin.farmers'.tr()}'
          ),
          (
            Icons.document_scanner_outlined,
            'admin.diagnoses_total'.tr(),
            '${data.totalDiagnoses}',
            '${data.pendingReviews} ${'admin.pending'.tr()}'
          ),
          (
            Icons.rate_review_outlined,
            'admin.review_rate'.tr(),
            '${data.reviewRate.toStringAsFixed(1)}%',
            '${data.reviewCount} ${'admin.expert_reviews'.tr()}'
          ),
          (
            Icons.verified_outlined,
            'admin.agreement'.tr(),
            '${data.agreementRate.toStringAsFixed(1)}%',
            'admin.confirmed_label'.tr()
          ),
        ];
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: constraints.maxWidth > 780 ? 1.8 : 1.65),
          itemBuilder: (context, index) {
            final item = items[index];
            return Card(
                child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(item.$1, color: AppTheme.forest),
                          const SizedBox(height: 7),
                          Text(item.$2,
                              style: Theme.of(context).textTheme.labelMedium),
                          Text(item.$3,
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.w800)),
                          Text(item.$4,
                              style: Theme.of(context).textTheme.labelSmall),
                        ])));
          },
        );
      });

  Widget _timeline(AdminDashboardData data) {
    final points = data.diagnosesOverTime;
    final maxCount =
        points.fold<int>(0, (maxValue, item) => math.max(maxValue, item.count));
    return SizedBox(
      height: 245,
      child: points.isEmpty
          ? Center(child: Text('admin.no_data'.tr()))
          : LineChart(LineChartData(
              minX: 0,
              maxX: math.max(1, points.length - 1).toDouble(),
              minY: 0,
              maxY: math.max(1, maxCount + 1).toDouble(),
              gridData: const FlGridData(show: true, drawVerticalLine: false),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles:
                    const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles:
                    const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 32,
                        interval:
                            math.max(1, (maxCount / 4).ceil()).toDouble())),
                bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                  showTitles: true,
                  interval: math.max(1, (points.length / 5).floor()).toDouble(),
                  getTitlesWidget: (value, meta) {
                    final index = value.round();
                    if (index < 0 || index >= points.length) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                        padding: const EdgeInsets.only(top: 7),
                        child: Text(
                            DateFormat.Md(context.locale.languageCode)
                                .format(points[index].date),
                            style: const TextStyle(fontSize: 10)));
                  },
                )),
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: [
                    for (var i = 0; i < points.length; i++)
                      FlSpot(i.toDouble(), points[i].count.toDouble())
                  ],
                  isCurved: true,
                  color: AppTheme.forest,
                  barWidth: 3,
                  dotData: FlDotData(show: points.length <= 30),
                  belowBarData: BarAreaData(
                      show: true,
                      color: AppTheme.forest.withValues(alpha: .12)),
                )
              ],
            )),
    );
  }

  Widget _outbreakMap(AdminDashboardData data) {
    if (data.outbreakCells.isEmpty) {
      return SizedBox(
          height: 220, child: Center(child: Text('admin.no_geo_data'.tr())));
    }
    final markers = data.outbreakCells
        .map((cell) => Marker(
              point: LatLng(cell.latitude, cell.longitude),
              width: 54,
              height: 56,
              child: Tooltip(
                message:
                    '${cell.district} · ${cell.disease}\n${cell.count} ${'admin.case_count'.tr()} · ${'crops.${cell.cropType}'.tr()}',
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                          color: cell.highSeverityCount > 0
                              ? Colors.red.shade700
                              : AppTheme.forest,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2)),
                      child: Text('${cell.count}',
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 11))),
                  const Icon(Icons.location_on,
                      size: 20, color: AppTheme.forest),
                ]),
              ),
            ))
        .toList(growable: false);
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: 330,
        child: Stack(children: [
          FlutterMap(
            options: const MapOptions(
                initialCenter: LatLng(30.6612, 73.1085),
                initialZoom: 7,
                maxZoom: 17),
            children: [
              TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'pk.agrisense.ai'),
              MarkerClusterLayerWidget(
                  options: MarkerClusterLayerOptions(
                markers: markers,
                maxClusterRadius: 48,
                size: const Size(48, 48),
                maxZoom: 16,
                builder: (context, markers) => Container(
                  decoration: BoxDecoration(
                      color: AppTheme.forest,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3)),
                  child: Center(
                      child: Text('${markers.length}',
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800))),
                ),
              )),
            ],
          ),
          Positioned(
              left: 8,
              bottom: 6,
              child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                  color: Colors.white.withValues(alpha: .88),
                  child: const Text('© OpenStreetMap contributors',
                      style: TextStyle(fontSize: 10)))),
        ]),
      ),
    );
  }

  Widget _metricList(String title, List<AdminMetric> values,
      {bool cropAware = false}) {
    final maxCount =
        values.fold<int>(1, (maxValue, item) => math.max(maxValue, item.count));
    return _card(title,
        child: values.isEmpty
            ? Text('admin.no_data'.tr())
            : Column(
                children: values
                    .take(8)
                    .map((item) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Column(children: [
                            Row(children: [
                              Expanded(
                                  child: Text(cropAware
                                      ? '${item.label.split('|').first} · ${'crops.${item.label.split('|').last}'.tr()}'
                                      : (const [
                                          'wheat',
                                          'cotton',
                                          'maize',
                                          'rice',
                                          'potato',
                                          'sugarcane'
                                        ].contains(item.label)
                                          ? 'crops.${item.label}'.tr()
                                          : item.label))),
                              Text('${item.count}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700))
                            ]),
                            const SizedBox(height: 5),
                            LinearProgressIndicator(
                                value: item.count / maxCount, minHeight: 5),
                          ]),
                        ))
                    .toList()));
  }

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
