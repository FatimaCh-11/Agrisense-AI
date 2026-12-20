import 'dart:convert';
import 'dart:math' as math;

import 'package:csv/csv.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:file_picker/file_picker.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:url_launcher/url_launcher.dart';

import '../../../core/data/auth_repository.dart';
import '../../../core/models/app_user.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_bar_locale_actions.dart';
import '../data/market_repository.dart';
import '../domain/market_models.dart';
import '../domain/market_locations.dart';

const _cropTypes = ['wheat', 'cotton', 'maize', 'rice', 'potato', 'sugarcane'];

class MarketScreen extends ConsumerStatefulWidget {
  const MarketScreen({super.key});
  @override
  ConsumerState<MarketScreen> createState() => _MarketScreenState();
}

class _MarketScreenState extends ConsumerState<MarketScreen> {
  String crop = 'wheat';
  String? mandi;
  String? selectedFarm;
  late Future<List<MarketPrice>> pricesFuture;
  final acres = TextEditingController(text: '5');
  final yieldPerAcre = TextEditingController();
  final costs = <String, TextEditingController>{};
  bool showProfit = false;

  @override
  void initState() {
    super.initState();
    pricesFuture = ref.read(marketRepositoryProvider).prices(crop);
    _setDefaults(crop);
  }

  void _setDefaults(String value) {
    final d = cropMarketDefaults[value]!;
    final referenceYield = d.yieldMaundPerAcre;
    yieldPerAcre.text = referenceYield == referenceYield.roundToDouble()
        ? referenceYield.toStringAsFixed(0)
        : referenceYield.toString();
    const keys = [
      'seed',
      'fertilizer',
      'pesticide',
      'water',
      'labour',
      'diesel'
    ];
    final values = [
      d.seed,
      d.fertilizer,
      d.pesticide,
      d.water,
      d.labour,
      d.diesel
    ];
    for (var i = 0; i < keys.length; i++) {
      costs.putIfAbsent(keys[i], () => TextEditingController());
      costs[keys[i]]!.text = values[i].toStringAsFixed(0);
    }
  }

  void _selectCrop(String value) {
    setState(() {
      crop = value;
      mandi = null;
      pricesFuture = ref.read(marketRepositoryProvider).prices(value);
      _setDefaults(value);
    });
  }

  @override
  void dispose() {
    acres.dispose();
    yieldPerAcre.dispose();
    for (final c in costs.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider).valueOrNull;
    final isAdmin = user?.role == UserRole.admin;
    final farms = ref.watch(marketFarmLocationsProvider);
    return Scaffold(
        appBar: ScreenAppBar(title: Text('market.title'.tr()), actions: [
          if (isAdmin)
            IconButton(
                tooltip: 'market.import_csv'.tr(),
                onPressed: _importCsv,
                icon: const Icon(Icons.upload_file)),
          if (isAdmin)
            IconButton(
                tooltip: 'market.add_price'.tr(),
                onPressed: () => _editPrice(),
                icon: const Icon(Icons.add_chart)),
          AppBarLocaleActions(speechText: 'read_aloud.market'.tr()),
        ]),
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1000),
                    child:
                        ListView(padding: const EdgeInsets.all(20), children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final cropField = _cropSelector();
                              final farmField = _farmSelector(farms);
                              if (constraints.maxWidth >= 650) {
                                return Row(
                                  children: [
                                    Expanded(child: cropField),
                                    const SizedBox(width: 14),
                                    Expanded(child: farmField),
                                  ],
                                );
                              }
                              return Column(
                                children: [
                                  cropField,
                                  const SizedBox(height: 12),
                                  farmField,
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      FutureBuilder<List<MarketPrice>>(
                          future: pricesFuture,
                          builder: (context, snapshot) {
                            if (snapshot.connectionState ==
                                ConnectionState.waiting) {
                              return const Padding(
                                  padding: EdgeInsets.all(40),
                                  child: Center(
                                      child: CircularProgressIndicator()));
                            }
                            if (snapshot.hasError) {
                              return _error(
                                  'market.load_error'.tr(),
                                  () => setState(() => pricesFuture = ref
                                      .read(marketRepositoryProvider)
                                      .prices(crop)));
                            }
                            final prices = snapshot.data ?? [];
                            if (prices.isEmpty) {
                              return Column(children: [
                                _marketSelector(
                                    mandi, mandiCoordinates.keys.toList()),
                                _empty(),
                              ]);
                            }
                            final markets = <String>{
                              ...mandiCoordinates.keys,
                              ...prices.map((p) => p.mandi),
                            }.toList()
                              ..sort();
                            final chosen = markets.contains(mandi)
                                ? mandi!
                                : prices.first.mandi;
                            final series = prices
                                .where((p) => p.mandi == chosen)
                                .toList()
                              ..sort((a, b) => a.date.compareTo(b.date));
                            if (series.isEmpty) {
                              return Column(children: [
                                _marketSelector(chosen, markets),
                                _empty(),
                              ]);
                            }
                            final sortedLatest = <String, MarketPrice>{};
                            for (final p in prices) {
                              final old = sortedLatest[p.mandi];
                              if (old == null || p.date.isAfter(old.date)) {
                                sortedLatest[p.mandi] = p;
                              }
                            }
                            final location = _firstOrNull(farms.valueOrNull
                                    ?.where((f) => f.name == selectedFarm) ??
                                const <FarmLocation>[]);
                            final nearby = sortedLatest.values
                                .map((p) => (
                                      price: p,
                                      distance: location == null
                                          ? double.infinity
                                          : _distance(
                                              location.latitude,
                                              location.longitude,
                                              mandiCoordinates[p.mandi])
                                    ))
                                .where((m) => m.distance <= 200)
                                .toList()
                              ..sort((a, b) =>
                                  b.price.price.compareTo(a.price.price));
                            final chart = _chartSeries(series);
                            final forecastPrice = _movingAverage(series);
                            final hasForecastHistory =
                                series.map((p) => p.date).toSet().length >= 4;
                            final chartTitles = FlTitlesData(
                              leftTitles: const AxisTitles(
                                  sideTitles: SideTitles(
                                      showTitles: true, reservedSize: 54)),
                              rightTitles: const AxisTitles(
                                  sideTitles: SideTitles(showTitles: false)),
                              topTitles: const AxisTitles(
                                  sideTitles: SideTitles(showTitles: false)),
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: 32,
                                  interval: math.max(1, chart.maxX / 4),
                                  getTitlesWidget: (x, _) => Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Text(
                                      DateFormat.MMMd(
                                              context.locale.languageCode)
                                          .format(chart.start
                                              .add(Duration(days: x.toInt()))),
                                      style: const TextStyle(fontSize: 10),
                                    ),
                                  ),
                                ),
                              ),
                            );
                            final chartData = LineChartData(
                              gridData: const FlGridData(
                                  show: true, drawVerticalLine: false),
                              titlesData: chartTitles,
                              lineBarsData: [
                                LineChartBarData(
                                  spots: chart.spots,
                                  isCurved: true,
                                  color: AppTheme.forest,
                                  barWidth: 3,
                                  dotData: const FlDotData(show: true),
                                ),
                                if (hasForecastHistory)
                                  LineChartBarData(
                                    spots: [
                                      FlSpot(chart.maxX, series.last.price),
                                      FlSpot(chart.maxX + 30, forecastPrice),
                                    ],
                                    color: AppTheme.wheat,
                                    dashArray: [6, 4],
                                    barWidth: 2,
                                    dotData: const FlDotData(show: true),
                                  ),
                              ],
                              minY: chart.minY,
                              maxY: chart.maxY,
                              lineTouchData: LineTouchData(
                                touchTooltipData: LineTouchTooltipData(
                                  getTooltipItems: (spots) => spots
                                      .map((s) => LineTooltipItem(
                                          'PKR ${s.y.toStringAsFixed(0)}',
                                          const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold)))
                                      .toList(),
                                ),
                              ),
                            );
                            return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (prices.any((p) => p.sample))
                                    Align(
                                        alignment: Alignment.centerLeft,
                                        child: Chip(
                                            avatar: const Icon(
                                                Icons.science_outlined,
                                                size: 18),
                                            label: Text(
                                                'common.sample_data'.tr()))),
                                  Card(
                                      child: Padding(
                                          padding: const EdgeInsets.all(16),
                                          child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                    (series.length > 1
                                                            ? 'market.six_month_trend'
                                                            : 'market.latest_rate')
                                                        .tr(),
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .titleLarge
                                                        ?.copyWith(
                                                            fontWeight:
                                                                FontWeight
                                                                    .w800)),
                                                const SizedBox(height: 3),
                                                Text(
                                                  'market.observation_count'.tr(
                                                      args: [
                                                        series.length.toString()
                                                      ]),
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .bodySmall,
                                                ),
                                                const SizedBox(height: 6),
                                                DropdownButtonFormField<String>(
                                                    initialValue: chosen,
                                                    decoration: InputDecoration(
                                                        labelText:
                                                            'market.mandi'
                                                                .tr()),
                                                    items: markets
                                                        .map((m) =>
                                                            DropdownMenuItem(
                                                                value: m,
                                                                child: Text(m)))
                                                        .toList(),
                                                    onChanged: (v) => setState(
                                                        () => mandi = v)),
                                                const SizedBox(height: 12),
                                                if (series.length > 1) ...[
                                                  SizedBox(
                                                      height: 260,
                                                      child: LineChart(
                                                          chartData)),
                                                  const SizedBox(height: 6),
                                                  Wrap(spacing: 16, children: [
                                                    const _Legend(
                                                        color: AppTheme.forest,
                                                        labelKey:
                                                            'market.history'),
                                                    if (hasForecastHistory)
                                                      const _Legend(
                                                          color: AppTheme.wheat,
                                                          labelKey:
                                                              'market.moving_average')
                                                  ]),
                                                ] else
                                                  _singleObservation(
                                                      series.last),
                                                const SizedBox(height: 10),
                                                _sourceSummary(series.last),
                                                if (series.last.originalUnit !=
                                                    null)
                                                  Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                            top: 4),
                                                    child: Text(
                                                      '${'market.original_unit'.tr()}: ${series.last.originalUnit}',
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .bodySmall,
                                                    ),
                                                  ),
                                                if (series.last.sourceUrl !=
                                                    null)
                                                  Align(
                                                    alignment:
                                                        AlignmentDirectional
                                                            .centerStart,
                                                    child: TextButton.icon(
                                                      onPressed: () =>
                                                          launchUrl(
                                                        Uri.parse(series.last
                                                            .sourceUrl!),
                                                        mode: LaunchMode
                                                            .externalApplication,
                                                      ),
                                                      icon: const Icon(
                                                          Icons.open_in_new,
                                                          size: 18),
                                                      label: Text(
                                                          'market.open_source'
                                                              .tr()),
                                                    ),
                                                  ),
                                                if (series.last.delayed == true)
                                                  Text('market.delayed'.tr()),
                                                Text(
                                                    '${'market.thirty_day_change'.tr()}: ${_thirtyDayChange(series)}',
                                                    style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w700)),
                                                if (hasForecastHistory)
                                                  Text(
                                                      '${'market.next_30_estimate'.tr()}: PKR ${forecastPrice.toStringAsFixed(0)}/${'market.maund'.tr()} · ${'market.estimate_disclaimer'.tr()}',
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .bodySmall),
                                              ]))),
                                  const SizedBox(height: 16),
                                  Card(
                                    margin: const EdgeInsets.only(top: 16),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(18),
                                      side: const BorderSide(
                                          color: Color(0xFFD2DED5)),
                                    ),
                                    child: ExpansionTile(
                                      leading: const Icon(
                                          Icons.storefront_outlined,
                                          color: AppTheme.forest),
                                      title: Text('market.nearby_title'.tr(),
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w800)),
                                      subtitle:
                                          Text('market.distance_note'.tr()),
                                      children: [
                                        if (nearby.isEmpty)
                                          Padding(
                                            padding: const EdgeInsets.all(16),
                                            child:
                                                Text('market.no_nearby'.tr()),
                                          ),
                                        ...nearby.map((m) => ListTile(
                                            leading: Icon(
                                                m == nearby.first
                                                    ? Icons.star_rounded
                                                    : Icons.storefront_outlined,
                                                color: AppTheme.forest),
                                            title: Text(
                                                '${m.price.mandi} · ${m.distance.round()} km'),
                                            subtitle: Text(
                                                '${DateFormat.yMMMd(context.locale.languageCode).format(m.price.date)} · ${m.price.sample ? 'common.sample_data'.tr() : m.price.source}'),
                                            trailing: Text(
                                                'PKR ${m.price.price.toStringAsFixed(0)}',
                                                style: const TextStyle(
                                                    fontWeight:
                                                        FontWeight.w800)),
                                            onTap: () => setState(
                                                () => mandi = m.price.mandi))),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  _profitCard(prices, chosen),
                                  if (isAdmin) ...[
                                    const SizedBox(height: 20),
                                    Row(children: [
                                      Expanded(
                                          child: Text(
                                              'market.admin_prices'.tr(),
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleLarge
                                                  ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w800))),
                                      TextButton.icon(
                                          onPressed: _importCsv,
                                          icon: const Icon(Icons.upload_file),
                                          label: Text('market.import_csv'.tr()))
                                    ]),
                                    ...prices.reversed
                                        .where((p) => !p.liveFeed)
                                        .take(30)
                                        .map((p) => Card(
                                            child: ListTile(
                                                title: Text(
                                                    '${'crops.${p.crop}'.tr()} · ${p.mandi}'),
                                                subtitle: Text(
                                                    '${p.district} · ${DateFormat.yMMMd(context.locale.languageCode).format(p.date)} · ${p.source}'),
                                                trailing: IconButton(
                                                    tooltip: 'market.edit'.tr(),
                                                    onPressed: () =>
                                                        _editPrice(existing: p),
                                                    icon: const Icon(Icons
                                                        .edit_outlined))))),
                                  ],
                                ]);
                          }),
                    ])))));
  }

  Widget _cropSelector() => DropdownButtonFormField<String>(
        initialValue: crop,
        decoration: InputDecoration(
          labelText: 'market.crop'.tr(),
          prefixIcon: const Icon(Icons.grass),
        ),
        items: _cropTypes
            .map((value) => DropdownMenuItem(
                value: value, child: Text('crops.$value'.tr())))
            .toList(),
        onChanged: (value) {
          if (value != null) _selectCrop(value);
        },
      );

  Widget _farmSelector(AsyncValue<List<FarmLocation>> farms) => farms.when(
        data: (items) {
          if (items.isEmpty) return const SizedBox.shrink();
          final farm = items.any((item) => item.name == selectedFarm)
              ? selectedFarm
              : items.first.name;
          if (selectedFarm == null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && selectedFarm == null) {
                setState(() => selectedFarm = farm);
              }
            });
          }
          return DropdownButtonFormField<String>(
            initialValue: farm,
            decoration: InputDecoration(
              labelText: 'market.farm_location'.tr(),
              prefixIcon: const Icon(Icons.location_on_outlined),
            ),
            items: items
                .map((item) => DropdownMenuItem(
                    value: item.name,
                    child: Text('${item.name} · ${item.district}')))
                .toList(),
            onChanged: (value) => setState(() => selectedFarm = value),
          );
        },
        error: (_, __) => const SizedBox.shrink(),
        loading: () => const LinearProgressIndicator(),
      );

  Widget _profitCard(List<MarketPrice> all, String chosen) {
    final latest = all.where((p) => p.mandi == chosen).fold<MarketPrice?>(
        null, (old, p) => old == null || p.date.isAfter(old.date) ? p : old);
    final costPerAcre =
        costs.values.fold<double>(0, (sum, c) => sum + (_value(c) ?? 0));
    final acresValue = _value(acres) ?? 0,
        yieldValue = _value(yieldPerAcre) ?? 0;
    final estimate = ProfitEstimate.calculate(
        acres: acresValue,
        yieldPerAcre: yieldValue,
        pricePerMaund: latest?.price ?? 0,
        costsPerAcre: costPerAcre);
    return Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFD2DED5)),
        ),
        child: Padding(
            padding: const EdgeInsets.all(18),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              InkWell(
                  onTap: () => setState(() => showProfit = !showProfit),
                  child: Row(children: [
                    Expanded(
                        child: Text('market.profit_title'.tr(),
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800))),
                    Icon(showProfit ? Icons.expand_less : Icons.expand_more)
                  ])),
              if (showProfit) ...[
                const SizedBox(height: 6),
                Text('market.profit_intro'.tr(),
                    style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 14),
                Wrap(spacing: 12, runSpacing: 12, children: [
                  SizedBox(
                      width: 145,
                      child: _field('market.acres'.tr(), acres,
                          onChanged: (_) => setState(() {}))),
                  SizedBox(
                      width: 190,
                      child: _field('market.yield_per_acre'.tr(), yieldPerAcre,
                          onChanged: (_) => setState(() {})))
                ]),
                const SizedBox(height: 12),
                Text('market.costs_per_acre'.tr(),
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                Wrap(spacing: 12, runSpacing: 12, children: [
                  for (final entry in costs.entries)
                    SizedBox(
                        width: 145,
                        child: _field(
                            'market.cost_${entry.key}'.tr(), entry.value,
                            onChanged: (_) => setState(() {})))
                ]),
                const SizedBox(height: 14),
                Text(
                    '${'market.using_price'.tr()}: ${latest?.mandi ?? chosen} · PKR ${(latest?.price ?? 0).toStringAsFixed(0)}/${'market.maund'.tr()} (${latest == null ? '' : DateFormat.yMMMd(context.locale.languageCode).format(latest.date)})',
                    style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 12),
                Wrap(spacing: 10, runSpacing: 10, children: [
                  _resultMetric('market.total_cost'.tr(), estimate.totalCost),
                  _resultMetric('market.revenue'.tr(), estimate.revenue),
                  _resultMetric('market.profit'.tr(), estimate.profit,
                      emphasize: true),
                  _resultMetric(
                      'market.break_even'.tr(), estimate.breakEvenPrice,
                      unit: '/${'market.maund'.tr()}'),
                ]),
                const SizedBox(height: 10),
                Text(
                    'market.profit_assumptions'.tr(args: [
                      yieldValue.toStringAsFixed(2),
                      acresValue.toStringAsFixed(1)
                    ]),
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ])));
  }

  Widget _singleObservation(MarketPrice price) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 2),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF4ED),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(15),
              ),
              child: const Icon(Icons.price_change_outlined,
                  color: AppTheme.forest),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'PKR ${NumberFormat('#,##0', context.locale.languageCode).format(price.price)}',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          color: AppTheme.darkForest,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    DateFormat.yMMMd(context.locale.languageCode)
                        .format(price.date),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'market.sparse_history'.tr(),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: const Color(0xFF52645B),
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _sourceSummary(MarketPrice price) => Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Icon(Icons.article_outlined,
              size: 18, color: AppTheme.forest),
          Text(
            '${'market.last_updated'.tr()}: ${DateFormat.yMMMd(context.locale.languageCode).format(price.date)}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          Chip(
            visualDensity: VisualDensity.compact,
            label: Text(price.sample
                ? 'common.sample_data'.tr()
                : price.liveFeed
                    ? 'market.live_source'.tr()
                    : price.source),
          ),
          if (price.delayed == true)
            Chip(
              visualDensity: VisualDensity.compact,
              avatar: const Icon(Icons.schedule, size: 16),
              label: Text('market.delayed'.tr()),
            ),
        ],
      );

  Widget _field(String label, TextEditingController controller,
          {required ValueChanged<String> onChanged}) =>
      TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: label, isDense: true),
          onChanged: onChanged);
  Widget _resultMetric(String label, double value,
          {String unit = '', bool emphasize = false}) =>
      Container(
          width: 165,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color:
                  emphasize ? const Color(0xFFE6F2E9) : const Color(0xFFF3F6F3),
              borderRadius: BorderRadius.circular(14)),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(fontSize: 12)),
            const SizedBox(height: 4),
            Text('PKR ${value.toStringAsFixed(0)}$unit',
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: emphasize ? AppTheme.forest : AppTheme.ink))
          ]));
  Widget _error(String text, VoidCallback retry) => Card(
      child: ListTile(
          leading: const Icon(Icons.cloud_off_outlined),
          title: Text(text),
          trailing:
              IconButton(onPressed: retry, icon: const Icon(Icons.refresh))));
  Widget _empty() => Card(
      child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text('market.no_prices'.tr())));

  Widget _marketSelector(String? selected, List<String> markets) =>
      DropdownButtonFormField<String>(
        key: ValueKey(selected),
        initialValue: selected,
        decoration: InputDecoration(labelText: 'market.mandi'.tr()),
        items: markets
            .map((m) => DropdownMenuItem(value: m, child: Text(m)))
            .toList(),
        onChanged: (v) => setState(() => mandi = v),
      );

  Future<void> _editPrice({MarketPrice? existing}) async {
    String cropValue = existing?.crop ?? crop;
    final mandiController = TextEditingController(text: existing?.mandi ?? '');
    final districtController =
        TextEditingController(text: existing?.district ?? '');
    final priceController =
        TextEditingController(text: existing?.price.toStringAsFixed(0) ?? '');
    final dateController = TextEditingController(
        text:
            DateFormat('yyyy-MM-dd').format(existing?.date ?? DateTime.now()));
    final sourceController =
        TextEditingController(text: existing?.source ?? '');
    final formKey = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
                title: Text(existing == null
                    ? 'market.add_price'.tr()
                    : 'market.edit_price'.tr()),
                content: Form(
                    key: formKey,
                    child: SingleChildScrollView(
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                      DropdownButtonFormField<String>(
                          initialValue: cropValue,
                          decoration:
                              InputDecoration(labelText: 'market.crop'.tr()),
                          items: _cropTypes
                              .map((c) => DropdownMenuItem(
                                  value: c, child: Text('crops.$c'.tr())))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) cropValue = v;
                          }),
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: DropdownButtonFormField<String>(
                          initialValue: mandiCoordinates.containsKey(
                                  canonicalMandiName(mandiController.text))
                              ? canonicalMandiName(mandiController.text)
                              : null,
                          decoration:
                              InputDecoration(labelText: 'market.mandi'.tr()),
                          items: mandiCoordinates.keys
                              .map((m) => DropdownMenuItem(
                                  value: m,
                                  child: Text(m == 'Chishtian'
                                      ? 'Chishtian · Bahawalnagar'
                                      : m)))
                              .toList(),
                          onChanged: (v) {
                            if (v == null) return;
                            mandiController.text = v;
                            if (v == 'Chishtian') {
                              districtController.text = 'Bahawalnagar';
                            }
                          },
                        ),
                      ),
                      for (final entry
                          in <(String, TextEditingController, TextInputType)>[
                        (
                          'market.mandi'.tr(),
                          mandiController,
                          TextInputType.text
                        ),
                        (
                          'market.district'.tr(),
                          districtController,
                          TextInputType.text
                        ),
                        (
                          'market.price'.tr(),
                          priceController,
                          const TextInputType.numberWithOptions(decimal: true)
                        ),
                        (
                          'market.date'.tr(),
                          dateController,
                          TextInputType.datetime
                        ),
                        (
                          'market.source'.tr(),
                          sourceController,
                          TextInputType.text
                        )
                      ])
                        Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: TextFormField(
                                controller: entry.$2,
                                keyboardType: entry.$3,
                                decoration:
                                    InputDecoration(labelText: entry.$1),
                                validator: (v) =>
                                    (v == null || v.trim().isEmpty)
                                        ? 'market.required'.tr()
                                        : null))
                    ]))),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(dialogContext, false),
                      child: Text('common.back'.tr())),
                  FilledButton(
                      onPressed: () {
                        final priceValue =
                            double.tryParse(priceController.text);
                        if (formKey.currentState!.validate() &&
                            priceValue != null &&
                            priceValue > 0 &&
                            DateTime.tryParse(dateController.text) != null) {
                          Navigator.pop(dialogContext, true);
                        }
                      },
                      child: Text('common.continue'.tr()))
                ]));
    if (saved == true && mounted) {
      try {
        await ref.read(marketRepositoryProvider).savePrice(
            id: existing?.id,
            crop: cropValue,
            mandi: mandiController.text,
            district: districtController.text,
            price: double.parse(priceController.text),
            date: DateTime.parse(dateController.text),
            source: sourceController.text);
        setState(() {
          crop = cropValue;
          pricesFuture = ref.read(marketRepositoryProvider).prices(crop);
        });
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text('market.saved'.tr())));
        }
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text('market.save_error'.tr())));
        }
      }
    }
    for (final c in [
      mandiController,
      districtController,
      priceController,
      dateController,
      sourceController
    ]) {
      c.dispose();
    }
  }

  Future<void> _importCsv() async {
    try {
      final pick = await FilePicker.platform.pickFiles(
          type: FileType.custom, allowedExtensions: ['csv'], withData: true);
      if (pick == null || pick.files.single.bytes == null) return;
      if (pick.files.single.bytes!.length > 3 * 1024 * 1024) {
        throw const FormatException('size');
      }
      final rows = const CsvToListConverter(eol: '\n').convert(
          utf8.decode(pick.files.single.bytes!, allowMalformed: false));
      if (rows.isEmpty || rows.length > 2001) {
        throw const FormatException('empty');
      }
      final header =
          rows.first.map((x) => x.toString().trim().toLowerCase()).toList();
      const needed = [
        'crop_type',
        'mandi_name',
        'district',
        'price_per_maund_pkr',
        'date',
        'source'
      ];
      if (!needed.every(header.contains)) throw const FormatException('header');
      final repo = ref.read(marketRepositoryProvider);
      var imported = 0;
      for (final row in rows.skip(1)) {
        if (row.isEmpty || row.every((v) => v.toString().trim().isEmpty)) {
          continue;
        }
        final values = {
          for (var i = 0; i < header.length && i < row.length; i++)
            header[i]: row[i].toString().trim()
        };
        final c = values['crop_type']!.toLowerCase();
        final p = double.tryParse(values['price_per_maund_pkr']!);
        final d = DateTime.tryParse(values['date']!);
        if (!_cropTypes.contains(c) ||
            p == null ||
            p <= 0 ||
            d == null ||
            values['mandi_name']!.isEmpty ||
            values['district']!.isEmpty ||
            values['source']!.isEmpty) {
          throw const FormatException('row');
        }
        await repo.savePrice(
            crop: c,
            mandi: values['mandi_name']!,
            district: values['district']!,
            price: p,
            date: d,
            source: values['source']!);
        imported++;
      }
      if (!mounted) return;
      setState(
          () => pricesFuture = ref.read(marketRepositoryProvider).prices(crop));
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('market.imported'.tr(args: [imported.toString()]))));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('market.csv_error'.tr())));
      }
    }
  }

  ({List<FlSpot> spots, DateTime start, double maxX, double minY, double maxY})
      _chartSeries(List<MarketPrice> prices) {
    final start = prices.first.date;
    final spots = prices
        .map((p) => FlSpot(p.date.difference(start).inDays.toDouble(), p.price))
        .toList();
    final ys = prices.map((p) => p.price).toList();
    final lowest = ys.reduce(math.min), highest = ys.reduce(math.max);
    final spread = highest - lowest;
    final padding = spread == 0 ? math.max(highest.abs() * .04, 1) : spread * .15;
    return (
      spots: spots,
      start: start,
      maxX: math.max(1, spots.last.x),
      minY: math.max(0, lowest - padding),
      maxY: highest + padding
    );
  }

  double _movingAverage(List<MarketPrice> data) {
    final recent = data.reversed.take(4).map((p) => p.price).toList();
    return recent.reduce((a, b) => a + b) / recent.length;
  }

  String _thirtyDayChange(List<MarketPrice> data) {
    final cutoff = data.last.date.subtract(const Duration(days: 30));
    final before = data.where((p) => !p.date.isAfter(cutoff)).toList();
    final base = before.isEmpty ? null : before.last;
    if (base == null || base.price == 0) {
      return 'market.insufficient_history'.tr();
    }
    final pct = ((data.last.price - base.price) / base.price) * 100;
    return '${pct >= 0 ? '+' : ''}${pct.toStringAsFixed(1)}%';
  }

  double _distance(double lat, double lon, List<double>? target) {
    if (target == null) return double.infinity;
    const r = 6371.0;
    final dLat = _rad(target[0] - lat), dLon = _rad(target[1] - lon);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_rad(lat)) *
            math.cos(_rad(target[0])) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    return 2 * r * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  double _rad(double degrees) => degrees * math.pi / 180;
  double? _value(TextEditingController c) => double.tryParse(c.text.trim());
}

T? _firstOrNull<T>(Iterable<T> values) {
  final iterator = values.iterator;
  return iterator.moveNext() ? iterator.current : null;
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.labelKey});
  final Color color;
  final String labelKey;
  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 18, height: 3, color: color),
        const SizedBox(width: 5),
        Text(labelKey.tr(), style: const TextStyle(fontSize: 12))
      ]);
}
