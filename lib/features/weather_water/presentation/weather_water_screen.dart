import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../data/weather_repository.dart';
import '../domain/weather_models.dart';
import '../../../core/widgets/app_bar_locale_actions.dart';

class WeatherWaterScreen extends ConsumerStatefulWidget {
  const WeatherWaterScreen({super.key});
  @override
  ConsumerState<WeatherWaterScreen> createState() => _WeatherWaterScreenState();
}

class _WeatherWaterScreenState extends ConsumerState<WeatherWaterScreen> {
  String? farmId, cropId;
  int tab = 0;
  Future<WeatherReport>? report;
  Future<IrrigationPlan>? plan;
  List<CropOption> crops = [];
  bool cropsLoading = false;
  bool cropsFailed = false;

  Future<void> selectFarm(String id) async {
    setState(() {
      farmId = id;
      cropId = null;
      crops = [];
      cropsLoading = true;
      cropsFailed = false;
      report = ref.read(weatherRepositoryProvider).forecast(id);
      plan = null;
    });
    try {
      final result = await ref.read(weatherRepositoryProvider).crops(id);
      if (mounted && farmId == id) {
        setState(() {
          crops = result;
          cropsLoading = false;
        });
      }
    } catch (_) {
      if (mounted && farmId == id) {
        setState(() {
          cropsLoading = false;
          cropsFailed = true;
        });
      }
    }
  }

  void makePlan(String id) => setState(() {
        cropId = id;
        plan = ref
            .read(weatherRepositoryProvider)
            .plan(farmId!, id, context.locale.languageCode);
      });

  @override
  Widget build(BuildContext context) {
    final farms = ref.watch(farmOptionsProvider);
    return Scaffold(
        appBar: ScreenAppBar(
          title: Text('weather_water.title'.tr()),
          actions: [
            AppBarLocaleActions(speechText: 'read_aloud.weather_water'.tr())
          ],
        ),
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 900),
                    child: farms.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (_, __) => _ErrorCard(
                          message: 'weather_water.farms_error'.tr(),
                          retry: () => ref.invalidate(farmOptionsProvider)),
                      data: (items) {
                        if (items.isEmpty) {
                          return Center(
                              child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Text('weather_water.no_farms'.tr(),
                                      textAlign: TextAlign.center)));
                        }
                        final selectedFarm = items.any((f) => f.id == farmId)
                            ? farmId
                            : items.first.id;
                        if (farmId == null) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted && farmId == null) {
                              selectFarm(selectedFarm!);
                            }
                          });
                        }
                        return ListView(
                            padding: const EdgeInsets.all(20),
                            children: [
                              DropdownButtonFormField<String>(
                                  initialValue: selectedFarm,
                                  decoration: InputDecoration(
                                      labelText: 'weather_water.farm'.tr(),
                                      prefixIcon:
                                          const Icon(Icons.agriculture)),
                                  items: items
                                      .map((f) => DropdownMenuItem(
                                          value: f.id,
                                          child: Text(
                                              '${f.name} · ${f.district}${f.sample ? ' · ${'common.sample_data'.tr()}' : ''}')))
                                      .toList(),
                                  onChanged: (id) {
                                    if (id != null) selectFarm(id);
                                  }),
                              const SizedBox(height: 18),
                              SegmentedButton<int>(
                                  style: ButtonStyle(
                                    foregroundColor:
                                        WidgetStateProperty.all(AppTheme.ink),
                                    backgroundColor:
                                        WidgetStateProperty.resolveWith(
                                            (states) {
                                      if (states
                                          .contains(WidgetState.selected)) {
                                        return const Color(0xFFD6EBDD);
                                      }
                                      return Colors.white;
                                    }),
                                  ),
                                  segments: [
                                    ButtonSegment(
                                        value: 0,
                                        label:
                                            Text('weather_water.forecast'.tr()),
                                        icon: const Icon(Icons.cloud_outlined)),
                                    ButtonSegment(
                                        value: 1,
                                        label: Text(
                                            'weather_water.irrigation'.tr()),
                                        icon: const Icon(
                                            Icons.water_drop_outlined))
                                  ],
                                  selected: {tab},
                                  onSelectionChanged: (v) =>
                                      setState(() => tab = v.first)),
                              const SizedBox(height: 18),
                              if (tab == 0)
                                _forecastView()
                              else
                                _irrigationView(),
                            ]);
                      },
                    )))));
  }

  Widget _forecastView() => FutureBuilder<WeatherReport>(
        future: report,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting ||
              snapshot.connectionState == ConnectionState.none) {
            return const Center(
                child: Padding(
                    padding: EdgeInsets.all(32),
                    child: CircularProgressIndicator()));
          }
          if (snapshot.hasError) {
            return _ErrorCard(
                message: 'weather_water.load_error'.tr(),
                retry: () {
                  if (farmId != null) {
                    setState(() => report =
                        ref.read(weatherRepositoryProvider).forecast(farmId!));
                  }
                });
          }
          final data = snapshot.data!;
          return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('weather_water.seven_day'.tr(),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: .15,
                        shadows: AppTheme.wallpaperTextHalo)),
                const SizedBox(height: 10),
                if (data.cached)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.history),
                      title: Text('weather_water.cached_forecast'.tr()),
                    ),
                  ),
                if (data.areaFallback)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.location_on_outlined),
                      title: Text('weather_water.area_forecast'.tr()),
                      subtitle: Text('weather_water.area_forecast_note'.tr()),
                    ),
                  ),
                if (!data.areaFallback && data.alerts.isEmpty)
                  Card(
                      child: ListTile(
                          leading: const Icon(Icons.check_circle_outline,
                              color: AppTheme.forest),
                          title: Text('weather_water.no_alerts'.tr()))),
                ...data.alerts.map((a) => Card(
                      color: a.severity == 'high'
                          ? const Color(0xFFFFE8E4)
                          : const Color(0xFFFFF3D9),
                      child: ListTile(
                          leading: Icon(_alertIcon(a.type),
                              color: a.severity == 'high'
                                  ? Colors.red.shade800
                                  : Colors.orange.shade900),
                          title: Text('weather_water.alert_${a.type}'.tr()),
                          subtitle: Text(
                              '${DateFormat.MMMd(context.locale.languageCode).format(a.date)} · ${a.evidence}')),
                    )),
                const SizedBox(height: 8),
                ...data.days.map((d) => Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Expanded(
                                    child: Text(
                                        DateFormat.MMMEd(
                                                context.locale.languageCode)
                                            .format(d.date),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w800))),
                                Text(
                                    '${d.high.toStringAsFixed(0)}° / ${d.low.toStringAsFixed(0)}°',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700)),
                              ]),
                              const SizedBox(height: 12),
                              Wrap(spacing: 16, runSpacing: 8, children: [
                                _metric(Icons.water_drop_outlined,
                                    '${d.rain.toStringAsFixed(1)} mm'),
                                _metric(Icons.opacity,
                                    '${d.humidity.toStringAsFixed(0)}%'),
                                _metric(Icons.grass_outlined,
                                    '${d.et0.toStringAsFixed(1)} mm ET₀'),
                                _metric(Icons.air,
                                    '${d.wind.toStringAsFixed(0)} km/h'),
                              ]),
                            ]),
                      ),
                    )),
                const SizedBox(height: 8),
                Text('weather_water.alert_disclaimer'.tr(),
                    style: Theme.of(context).textTheme.bodySmall),
              ]);
        },
      );

  Widget _irrigationView() =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (cropsLoading) const LinearProgressIndicator(),
        if (cropsFailed)
          _ErrorCard(
              message: 'weather_water.crops_error'.tr(),
              retry: () {
                if (farmId != null) selectFarm(farmId!);
              }),
        if (!cropsLoading && !cropsFailed && crops.isEmpty)
          Padding(
              padding: const EdgeInsets.all(12),
              child: Text('weather_water.no_crops'.tr())),
        if (crops.isNotEmpty)
          DropdownButtonFormField<String>(
              initialValue: crops.any((c) => c.id == cropId) ? cropId : null,
              decoration: InputDecoration(
                  labelText: 'weather_water.crop'.tr(),
                  prefixIcon: const Icon(Icons.grass)),
              items: crops
                  .map((c) => DropdownMenuItem(
                      value: c.id,
                      child: Text(
                          '${'crops.${c.type}'.tr()} · ${'weather_water.stage_${c.stage}'.tr()}${c.sample ? ' · ${'common.sample_data'.tr()}' : ''}')))
                  .toList(),
              onChanged: (id) {
                if (id != null) makePlan(id);
              }),
        if (plan != null)
          FutureBuilder<IrrigationPlan>(
              future: plan,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: CircularProgressIndicator()));
                }
                if (snapshot.hasError) {
                  return _ErrorCard(
                      message: 'weather_water.plan_error'.tr(),
                      retry: () {
                        if (cropId != null) makePlan(cropId!);
                      });
                }
                final p = snapshot.data!;
                return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 16),
                      if (p.cached)
                        Card(
                          child: ListTile(
                            leading: const Icon(Icons.history),
                            title: Text('weather_water.cached_plan'.tr()),
                          ),
                        ),
                      Card(
                          color: Colors.white,
                          child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(Icons.auto_awesome,
                                        color: AppTheme.forest),
                                    const SizedBox(width: 12),
                                    Expanded(
                                        child: Text(p.summary,
                                            style:
                                                const TextStyle(height: 1.45)))
                                  ]))),
                      Text('weather_water.schedule'.tr(),
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  letterSpacing: .15,
                                  shadows: AppTheme.wallpaperTextHalo)),
                      const SizedBox(height: 8),
                      ...p.days.map((d) => Card(
                          child: Padding(
                              padding: const EdgeInsets.all(15),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(children: [
                                      Expanded(
                                          child: Text(
                                              DateFormat.MMMEd(context
                                                      .locale.languageCode)
                                                  .format(d.date),
                                              style: const TextStyle(
                                                  fontWeight:
                                                      FontWeight.w800))),
                                      Text('${d.mm.toStringAsFixed(1)} mm',
                                          style: const TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.w800,
                                              color: AppTheme.forest))
                                    ]),
                                    const SizedBox(height: 8),
                                    Text(
                                        '${d.inches.toStringAsFixed(2)} in  ·  ${d.litres.toStringAsFixed(0)} L/acre'),
                                    Text(
                                        'weather_water.calculation_line'
                                            .tr(args: [
                                          d.et0.toStringAsFixed(1),
                                          p.kc.toStringAsFixed(2),
                                          d.rain.toStringAsFixed(1),
                                          d.mm.toStringAsFixed(1),
                                        ]),
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall)
                                  ])))),
                      ExpansionTile(
                          title: Text('weather_water.method'.tr()),
                          childrenPadding:
                              const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          children: [
                            Text('weather_water.formula'
                                .tr(args: [p.kc.toStringAsFixed(2)])),
                            const SizedBox(height: 8),
                            Text('weather_water.assumptions'.tr()),
                            ...p.assumptions.map((a) => Padding(
                                padding: const EdgeInsets.only(top: 5),
                                child: Text('• $a')))
                          ]),
                      Text('weather_water.water_disclaimer'.tr(),
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  shadows: AppTheme.wallpaperTextHalo)),
                    ]);
              }),
      ]);

  Widget _metric(IconData icon, String text) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 17, color: AppTheme.forest),
        const SizedBox(width: 4),
        Text(text, style: const TextStyle(fontSize: 12))
      ]);
  IconData _alertIcon(String type) => switch (type) {
        'heat' => Icons.local_fire_department_outlined,
        'heavy_rain' => Icons.water,
        'frost' => Icons.ac_unit,
        _ => Icons.air
      };
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.retry});
  final String message;
  final VoidCallback retry;
  @override
  Widget build(BuildContext context) => Card(
      child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 10),
            OutlinedButton.icon(
                onPressed: retry,
                icon: const Icon(Icons.refresh),
                label: Text('common.retry'.tr()))
          ])));
}
