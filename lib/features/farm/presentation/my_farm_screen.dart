import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/widgets/app_bar_locale_actions.dart';
import '../../weather_water/data/weather_repository.dart';
import '../data/farm_repository.dart';

class MyFarmScreen extends ConsumerWidget {
  const MyFarmScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: ScreenAppBar(
          title: Text('farm.title'.tr()),
          actions: [
            AppBarLocaleActions(
                speechText: '${'farm.title'.tr()}. ${'farm.empty'.tr()}')
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _addFarm(context, ref),
          icon: const Icon(Icons.add),
          label: Text('farm.add'.tr(),
              style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
        body: ref.watch(myFarmsProvider).when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('farm.load_error'.tr()),
                TextButton(
                    onPressed: () => ref.invalidate(myFarmsProvider),
                    child: Text('common.retry'.tr()))
              ])),
              data: (farms) => farms.isEmpty
                  ? Center(
                      child: Padding(
                          padding: const EdgeInsets.all(28),
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.agriculture_outlined, size: 58),
                            const SizedBox(height: 12),
                            Text('farm.empty'.tr(),
                                textAlign: TextAlign.center),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                                onPressed: () => _addFarm(context, ref),
                                icon: const Icon(Icons.add),
                                label: Text('farm.add'.tr()))
                          ])))
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                      itemCount: farms.length,
                      itemBuilder: (context, i) => _FarmCard(farm: farms[i]),
                    ),
            ),
      );
}

class _FarmCard extends ConsumerWidget {
  const _FarmCard({required this.farm});
  final Map<String, dynamic> farm;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crops = (farm['crops'] as List? ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .where((c) => c['is_sample_data'] != true)
        .toList();
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFF9EADA6), width: 1.2)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.landscape_outlined),
            const SizedBox(width: 10),
            Expanded(
                child: Text('${farm['name']} · ${farm['district']}',
                    style: Theme.of(context).textTheme.titleMedium)),
            IconButton(
                tooltip: 'farm.delete'.tr(),
                onPressed: () => _deleteFarm(context, ref),
                icon: const Icon(Icons.delete_outline))
          ]),
          Text(
              '${farm['tehsil']} · ${farm['area_acres']} ${'farm.acres'.tr()} · ${'farm.soil_${farm['soil_type']}'.tr()}'),
          const SizedBox(height: 12),
          if (crops.isEmpty)
            Text('farm.no_crops'.tr())
          else
            ...crops.map((crop) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F8F4),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFD2DED5)),
                  ),
                  child: ListTile(
                    leading: const Icon(Icons.grass_rounded),
                    title: Text(
                        '${'crops.${crop['crop_type']}'.tr()}${(crop['variety'] as String? ?? '').isEmpty ? '' : ' · ${crop['variety']}'}',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(
                        '${'farm.stage_${crop['growth_stage']}'.tr()} · ${DateFormat.yMMMd(context.locale.languageCode).format(DateTime.parse(crop['sowing_date'] as String))}'),
                  ),
                )),
          Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FilledButton.tonalIcon(
                  onPressed: () => _addCrop(context, ref, farm['id'] as String),
                  icon: const Icon(Icons.add),
                  label: Text('farm.add_crop'.tr(),
                      style: const TextStyle(fontWeight: FontWeight.w800)))),
        ]),
      ),
    );
  }

  Future<void> _deleteFarm(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: Text('farm.delete'.tr()),
              content: Text(
                  'farm.delete_confirm'.tr(args: [farm['name'].toString()])),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: Text('common.back'.tr())),
                FilledButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: Text('farm.delete'.tr()))
              ],
            ));
    if (ok != true) return;
    try {
      await ref.read(farmRepositoryProvider).deleteFarm(farm['id'] as String);
      ref.invalidate(myFarmsProvider);
      ref.invalidate(farmOptionsProvider);
    } catch (_) {
      if (context.mounted) _snack(context, 'farm.delete_error'.tr());
    }
  }
}

Future<void> _addFarm(BuildContext context, WidgetRef ref) async {
  final formKey = GlobalKey<FormState>();
  final name = TextEditingController();
  final district = TextEditingController(text: 'Sahiwal');
  final tehsil = TextEditingController(text: 'Sahiwal');
  final acres = TextEditingController();
  String soil = 'loam';
  LatLng? point;
  final values = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (context, setState) {
            return AlertDialog(
              title: Text('farm.add'.tr()),
              content: SizedBox(
                width: 480,
                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      _field(name, 'farm.name'.tr()),
                      _field(district, 'farm.district'.tr()),
                      _field(tehsil, 'farm.tehsil'.tr()),
                      _field(acres, 'farm.acres'.tr(), number: true),
                      DropdownButtonFormField<String>(
                          initialValue: soil,
                          decoration:
                              InputDecoration(labelText: 'farm.soil'.tr()),
                          items: ['loam', 'clay', 'sandy', 'silt']
                              .map((s) => DropdownMenuItem(
                                  value: s, child: Text('farm.soil_$s'.tr())))
                              .toList(),
                          onChanged: (v) => setState(() => soil = v ?? soil)),
                      const SizedBox(height: 12),
                      Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text('farm.location'.tr())),
                      SizedBox(
                        height: 190,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: FlutterMap(
                            options: MapOptions(
                              initialCenter: const LatLng(30.6682, 73.1114),
                              initialZoom: 8,
                              onTap: (_, p) => setState(() => point = p),
                            ),
                            children: [
                              TileLayer(
                                  urlTemplate:
                                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                  userAgentPackageName: 'com.agrisense.ai'),
                              if (point != null)
                                MarkerLayer(markers: [
                                  Marker(
                                      point: point!,
                                      child: const Icon(Icons.location_pin,
                                          color: Colors.red, size: 40))
                                ]),
                              RichAttributionWidget(attributions: [
                                TextSourceAttribution(
                                    'OpenStreetMap contributors',
                                    onTap: () {})
                              ]),
                            ],
                          ),
                        ),
                      ),
                      Text(point == null
                          ? 'farm.pick_location'.tr()
                          : '${point!.latitude.toStringAsFixed(5)}, ${point!.longitude.toStringAsFixed(5)}'),
                    ]),
                  ),
                ),
              ),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: Text('common.back'.tr())),
                FilledButton(
                  onPressed: () {
                    if (!formKey.currentState!.validate() || point == null) {
                      return;
                    }
                    Navigator.pop(dialogContext, {
                      'name': name.text.trim(),
                      'district': district.text.trim(),
                      'tehsil': tehsil.text.trim(),
                      'area_acres': double.parse(acres.text),
                      'soil_type': soil,
                      'latitude': point!.latitude,
                      'longitude': point!.longitude,
                    });
                  },
                  child: Text('farm.save'.tr()),
                )
              ],
            );
          }));
  if (values == null) return;
  try {
    await ref.read(farmRepositoryProvider).createFarm(values);
    ref.invalidate(myFarmsProvider);
    ref.invalidate(farmOptionsProvider);
  } catch (_) {
    if (context.mounted) _snack(context, 'farm.save_error'.tr());
  }
}

Future<void> _addCrop(
    BuildContext context, WidgetRef ref, String farmId) async {
  String type = 'wheat';
  final variety = TextEditingController();
  DateTime sowing = DateTime.now();
  final values = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
          builder: (context, setState) => AlertDialog(
                title: Text('farm.add_crop'.tr()),
                content: Column(mainAxisSize: MainAxisSize.min, children: [
                  DropdownButtonFormField<String>(
                      initialValue: type,
                      decoration: InputDecoration(labelText: 'farm.crop'.tr()),
                      items: [
                        'wheat',
                        'cotton',
                        'maize',
                        'rice',
                        'potato',
                        'sugarcane'
                      ]
                          .map((v) => DropdownMenuItem(
                              value: v, child: Text('crops.$v'.tr())))
                          .toList(),
                      onChanged: (v) => setState(() => type = v ?? type)),
                  TextField(
                      controller: variety,
                      decoration:
                          InputDecoration(labelText: 'farm.variety'.tr())),
                  TextButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                            context: context,
                            initialDate: sowing,
                            firstDate: DateTime(2000),
                            lastDate: DateTime.now());
                        if (picked != null) setState(() => sowing = picked);
                      },
                      icon: const Icon(Icons.calendar_month),
                      label: Text(
                          '${'farm.sowing_date'.tr()}: ${DateFormat.yMMMd().format(sowing)}')),
                ]),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: Text('common.back'.tr())),
                  FilledButton(
                      onPressed: () => Navigator.pop(dialogContext, {
                            'crop_type': type,
                            'variety': variety.text.trim(),
                            'sowing_date':
                                DateFormat('yyyy-MM-dd').format(sowing),
                            'status': 'active'
                          }),
                      child: Text('farm.save'.tr()))
                ],
              )));
  if (values == null) return;
  try {
    await ref.read(farmRepositoryProvider).addCrop(farmId, values);
    ref.invalidate(myFarmsProvider);
    ref.invalidate(farmOptionsProvider);
  } catch (_) {
    if (context.mounted) _snack(context, 'farm.save_error'.tr());
  }
}

Widget _field(TextEditingController controller, String label,
        {bool number = false}) =>
    TextFormField(
      controller: controller,
      keyboardType: number
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      decoration: InputDecoration(labelText: label),
      validator: (v) {
        if (v == null || v.trim().isEmpty) return 'farm.required'.tr();
        if (number && (double.tryParse(v) == null || double.parse(v) <= 0)) {
          return 'farm.valid_area'.tr();
        }
        return null;
      },
    );

void _snack(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
