import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../data/admin_repository.dart';
import '../domain/admin_models.dart';

const _crops = ['wheat', 'cotton', 'maize', 'rice', 'potato', 'sugarcane'];

class AdminKnowledgeScreen extends ConsumerStatefulWidget {
  const AdminKnowledgeScreen({super.key});
  @override
  ConsumerState<AdminKnowledgeScreen> createState() =>
      _AdminKnowledgeScreenState();
}

class _AdminKnowledgeScreenState extends ConsumerState<AdminKnowledgeScreen> {
  List<AdminDisease> _diseases = [];
  String _crop = 'all', _search = '';
  final _searchController = TextEditingController();
  bool _loading = true, _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final rows = await ref.read(adminRepositoryProvider).diseases();
      if (mounted) {
        setState(() {
          _diseases = rows;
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

  List<AdminDisease> get _filtered => _diseases.where((disease) {
        if (_crop != 'all' && disease.cropType != _crop) {
          return false;
        }
        final text = '${disease.nameEn} ${disease.nameUr} ${disease.symptoms}'
            .toLowerCase();
        return text.contains(_search);
      }).toList(growable: false);

  Future<void> _edit(AdminDisease? disease) async {
    final values = await _diseaseDialog(disease);
    if (values == null || !mounted) return;
    try {
      await ref
          .read(adminRepositoryProvider)
          .saveDisease(id: disease?.id, values: values);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('admin.kb_saved'.tr())));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('admin.kb_save_error'.tr())));
      }
    }
  }

  Future<void> _delete(AdminDisease disease) async {
    final approved = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
              title: Text('admin.delete_kb'.tr()),
              content:
                  Text('admin.delete_kb_confirm'.tr(args: [disease.nameEn])),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog, false),
                    child: Text('common.back'.tr())),
                FilledButton(
                    onPressed: () => Navigator.pop(dialog, true),
                    child: Text('admin.delete'.tr())),
              ],
            ));
    if (approved != true) return;
    try {
      await ref.read(adminRepositoryProvider).deleteDisease(disease.id);
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('admin.kb_save_error'.tr())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_failed) {
      return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('admin.kb_load_error'.tr()),
        const SizedBox(height: 12),
        FilledButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh),
            label: Text('common.retry'.tr())),
      ]));
    }
    return Column(children: [
      Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(children: [
            Expanded(
                child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText: 'admin.search_kb'.tr(),
                        border: const OutlineInputBorder()),
                    onChanged: (value) =>
                        setState(() => _search = value.toLowerCase().trim()))),
            const SizedBox(width: 8),
            IconButton.filled(
                onPressed: () => _edit(null),
                tooltip: 'admin.add_kb'.tr(),
                icon: const Icon(Icons.add)),
          ])),
      Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: DropdownButtonFormField<String>(
            key: ValueKey(_crop),
            initialValue: _crop,
            decoration: InputDecoration(
                labelText: 'admin.filter_crop'.tr(),
                labelStyle: const TextStyle(
                    color: AppTheme.ink, fontWeight: FontWeight.w700),
                floatingLabelStyle: const TextStyle(
                    color: AppTheme.forest, fontWeight: FontWeight.w800),
                filled: true,
                fillColor: Colors.white,
                border: const OutlineInputBorder()),
            items: [
              DropdownMenuItem(
                  value: 'all', child: Text('admin.all_crops'.tr())),
              for (final crop in _crops)
                DropdownMenuItem(value: crop, child: Text('crops.$crop'.tr()))
            ],
            onChanged: (value) => setState(() => _crop = value ?? 'all'),
          )),
      Expanded(
          child: _filtered.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.menu_book_outlined,
                          size: 44, color: AppTheme.forest),
                      const SizedBox(height: 12),
                      Text(
                          (_diseases.isEmpty
                                  ? 'admin.kb_no_records'
                                  : 'admin.kb_empty')
                              .tr(),
                          textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      if (_diseases.isEmpty)
                        FilledButton.icon(
                          onPressed: () => _edit(null),
                          icon: const Icon(Icons.add),
                          label: Text('admin.add_kb'.tr()),
                        )
                      else
                        TextButton(
                          onPressed: () => setState(() {
                            _crop = 'all';
                            _search = '';
                            _searchController.clear();
                          }),
                          child: Text('admin.clear_kb_filters'.tr()),
                        ),
                    ]),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    itemCount: _filtered.length,
                    itemBuilder: (context, index) {
                      final disease = _filtered[index];
                      return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Card(
                              child: ListTile(
                            leading: const CircleAvatar(
                                backgroundColor: Color(0xFFE4F1E8),
                                child: Icon(Icons.eco_outlined,
                                    color: AppTheme.forest)),
                            title: Text('${disease.nameEn} / ${disease.nameUr}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                    spacing: 6,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                          '${'crops.${disease.cropType}'.tr()} · ${disease.sourceReference}'),
                                      if (disease.sample)
                                        Chip(
                                          label:
                                              Text('common.sample_data'.tr()),
                                          visualDensity: VisualDensity.compact,
                                          materialTapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        ),
                                      if (disease.verified &&
                                          disease.agronomistReviewStatus !=
                                              'approved')
                                        Chip(
                                          label: const Text(
                                              'Prior verification · expert review history not recorded'),
                                          visualDensity: VisualDensity.compact,
                                          materialTapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        ),
                                      if (disease.agronomistReviewStatus ==
                                          'approved')
                                        Chip(
                                          label:
                                              const Text('Agronomist approved'),
                                          visualDensity: VisualDensity.compact,
                                          materialTapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        ),
                                      if (disease.sourceVerified &&
                                          disease.agronomistReviewStatus ==
                                              'pending')
                                        Chip(
                                          label: const Text(
                                              'Source checked · review pending'),
                                          visualDensity: VisualDensity.compact,
                                          materialTapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        ),
                                    ]),
                                Text(disease.symptoms,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis),
                              ],
                            ),
                            isThreeLine: true,
                            trailing: PopupMenuButton<String>(
                                onSelected: (value) => value == 'edit'
                                    ? _edit(disease)
                                    : _delete(disease),
                                itemBuilder: (_) => [
                                      PopupMenuItem(
                                          value: 'edit',
                                          child: Text('admin.edit'.tr())),
                                      PopupMenuItem(
                                          value: 'delete',
                                          child: Text('admin.delete'.tr())),
                                    ]),
                            onTap: () => _edit(disease),
                          )));
                    },
                  ))),
    ]);
  }

  Future<Map<String, dynamic>?> _diseaseDialog(AdminDisease? initial) async {
    final formKey = GlobalKey<FormState>();
    var crop = initial?.cropType ?? 'wheat';
    final fields = <String, TextEditingController>{
      'name_en': TextEditingController(text: initial?.nameEn ?? ''),
      'name_ur': TextEditingController(text: initial?.nameUr ?? ''),
      'symptoms': TextEditingController(text: initial?.symptoms ?? ''),
      'causes': TextEditingController(text: initial?.causes ?? ''),
      'organic_treatment':
          TextEditingController(text: initial?.organicTreatment ?? ''),
      'chemical_treatment':
          TextEditingController(text: initial?.chemicalTreatment ?? ''),
      'prevention': TextEditingController(text: initial?.prevention ?? ''),
      'source_reference':
          TextEditingController(text: initial?.sourceReference ?? ''),
      'favorable_weather': TextEditingController(
          text: const JsonEncoder.withIndent('  ')
              .convert(initial?.favorableWeather ?? <String, dynamic>{})),
      'severity_guide': TextEditingController(
          text: const JsonEncoder.withIndent('  ')
              .convert(initial?.severityGuide ?? <String, dynamic>{})),
    };
    String? jsonError;
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
                title: Text(initial == null
                    ? 'admin.add_kb'.tr()
                    : 'admin.edit_kb'.tr()),
                content: SizedBox(
                    width: 620,
                    child: SingleChildScrollView(
                        child: Form(
                            key: formKey,
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  DropdownButtonFormField<String>(
                                      initialValue: crop,
                                      decoration: InputDecoration(
                                          labelText: 'admin.crop'.tr()),
                                      items: [
                                        for (final item in _crops)
                                          DropdownMenuItem(
                                              value: item,
                                              child: Text('crops.$item'.tr()))
                                      ],
                                      onChanged: (value) => setDialogState(
                                          () => crop = value ?? crop)),
                                  for (final entry in fields.entries)
                                    Padding(
                                        padding: const EdgeInsets.only(top: 8),
                                        child: TextFormField(
                                          controller: entry.value,
                                          minLines: entry.key == 'name_en' ||
                                                  entry.key == 'name_ur' ||
                                                  entry.key ==
                                                      'source_reference'
                                              ? 1
                                              : 2,
                                          maxLines: entry.key == 'name_en' ||
                                                  entry.key == 'name_ur' ||
                                                  entry.key ==
                                                      'source_reference'
                                              ? 2
                                              : 5,
                                          decoration: InputDecoration(
                                              labelText:
                                                  'admin.kb_${entry.key}'.tr(),
                                              border:
                                                  const OutlineInputBorder()),
                                          validator: (value) => (entry.key ==
                                                          'name_en' ||
                                                      entry.key ==
                                                          'source_reference') &&
                                                  (value == null ||
                                                      value.trim().isEmpty)
                                              ? 'market.required'.tr()
                                              : null,
                                        )),
                                  if (jsonError != null)
                                    Padding(
                                        padding: const EdgeInsets.only(top: 8),
                                        child: Text(jsonError!,
                                            style: TextStyle(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .error))),
                                ])))),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: Text('common.back'.tr())),
                  FilledButton(
                      onPressed: () {
                        setDialogState(() => jsonError = null);
                        if (!formKey.currentState!.validate()) return;
                        try {
                          final source =
                              fields['source_reference']!.text.trim();
                          if (!source.startsWith('https://')) {
                            setDialogState(() => jsonError =
                                'admin.kb_verified_source_required'.tr());
                            return;
                          }
                          final weather =
                              jsonDecode(fields['favorable_weather']!.text);
                          final severity =
                              jsonDecode(fields['severity_guide']!.text);
                          if (weather is! Map || severity is! Map) {
                            throw const FormatException();
                          }
                          Navigator.pop(dialogContext, {
                            'crop_type': crop,
                            for (final key in [
                              'name_en',
                              'name_ur',
                              'symptoms',
                              'causes',
                              'organic_treatment',
                              'chemical_treatment',
                              'prevention',
                              'source_reference'
                            ])
                              key: fields[key]!.text.trim(),
                            'favorable_weather': weather,
                            'severity_guide': severity,
                            'is_sample_data': initial?.sample ?? false,
                          });
                        } catch (_) {
                          setDialogState(
                              () => jsonError = 'admin.valid_json'.tr());
                        }
                      },
                      child: Text('admin.save'.tr())),
                ],
              )),
    );
    for (final controller in fields.values) {
      controller.dispose();
    }
    return result;
  }
}
