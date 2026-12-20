import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_bar_locale_actions.dart';

class ExpertDiseaseKbScreen extends ConsumerStatefulWidget {
  const ExpertDiseaseKbScreen({super.key});
  @override
  ConsumerState<ExpertDiseaseKbScreen> createState() =>
      _ExpertDiseaseKbScreenState();
}

class _ExpertDiseaseKbScreenState extends ConsumerState<ExpertDiseaseKbScreen> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  String? _error;

  bool get _urdu => context.locale.languageCode == 'ur';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await Supabase.instance.client
          .from('diseases_kb')
          .select(
              'id,crop_type,name_en,pathogen_scientific_name,symptoms,causes,organic_treatment,chemical_treatment,prevention,favorable_weather,spreading_nature,source_name,source_reference,source_notes,publication_date,agronomist_review_status')
          .eq('source_verified', true)
          .eq('agronomist_review_status', 'pending')
          .eq('is_sample_data', false)
          .order('crop_type')
          .order('name_en');
      if (mounted)
        setState(() {
          _rows = rows.map((e) => Map<String, dynamic>.from(e)).toList();
          _loading = false;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _loading = false;
          _error = _urdu
              ? 'بیماریوں کا جائزہ لوڈ نہیں ہو سکا۔ دوبارہ کوشش کریں۔'
              : 'Could not load source-verified disease records. Retry.';
        });
    }
  }

  Future<void> _review(Map<String, dynamic> row) async {
    final note = TextEditingController();
    var symptoms = false,
        conditions = false,
        prevention = false,
        management = false;
    final hasSymptoms = (row['symptoms'] as String? ?? '').trim().isNotEmpty;
    final hasConditions = row['favorable_weather'] is Map &&
        (row['favorable_weather'] as Map).isNotEmpty;
    final hasPrevention =
        (row['prevention'] as String? ?? '').trim().isNotEmpty;
    final hasManagement =
        (row['organic_treatment'] as String? ?? '').trim().isNotEmpty ||
            (row['chemical_treatment'] as String? ?? '').trim().isNotEmpty;
    String? dialogError;
    final decision = await showDialog<String>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
              builder: (context, setDialog) => AlertDialog(
                title: Text(_urdu ? 'زرعی ماہر کا جائزہ' : 'Agronomist review'),
                content: SizedBox(
                    width: 560,
                    child: SingleChildScrollView(
                        child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${row['name_en']} · ${row['crop_type']}'),
                        const SizedBox(height: 8),
                        Text(_urdu
                            ? 'منظوری صرف اسی وقت دیں جب تمام معلومات معتبر ذرائع سے جانچ لی ہوں۔ خالی معلومات کو پہلے درج کرنا ضروری ہے۔'
                            : 'Approve only after checking the record against reliable agricultural sources. Fill missing facts before approving.'),
                        const SizedBox(height: 10),
                        CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            value: symptoms,
                            onChanged: hasSymptoms
                                ? (v) => setDialog(() => symptoms = v ?? false)
                                : null,
                            title: Text(_urdu
                                ? 'علامات کی تصدیق'
                                : 'Symptoms verified')),
                        CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            value: conditions,
                            onChanged: hasConditions
                                ? (v) =>
                                    setDialog(() => conditions = v ?? false)
                                : null,
                            title: Text(_urdu
                                ? 'بیماری کے حالات کی تصدیق'
                                : 'Disease conditions verified')),
                        CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            value: prevention,
                            onChanged: hasPrevention
                                ? (v) =>
                                    setDialog(() => prevention = v ?? false)
                                : null,
                            title: Text(_urdu
                                ? 'بچاؤ کی تصدیق'
                                : 'Prevention verified')),
                        CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            value: management,
                            onChanged: hasManagement
                                ? (v) =>
                                    setDialog(() => management = v ?? false)
                                : null,
                            title: Text(_urdu
                                ? 'انتظام/علاج کی تصدیق'
                                : 'Management verified')),
                        TextField(
                            controller: note,
                            minLines: 2,
                            maxLines: 4,
                            decoration: InputDecoration(
                                labelText: _urdu
                                    ? 'جائزے کے نوٹس (لازمی)'
                                    : 'Review notes (required)',
                                border: const OutlineInputBorder())),
                        if (dialogError != null)
                          Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(dialogError!,
                                  style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .error))),
                      ],
                    ))),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: Text(_urdu ? 'واپس' : 'Cancel')),
                  OutlinedButton(
                      onPressed: () {
                        if (note.text.trim().length < 3) {
                          setDialog(() => dialogError = _urdu
                              ? 'براہِ کرم مختصر وجہ لکھیں۔'
                              : 'Enter review notes (at least 3 characters).');
                          return;
                        }
                        Navigator.pop(dialogContext, 'rejected');
                      },
                      child: Text(_urdu ? 'مسترد کریں' : 'Reject')),
                  FilledButton(
                      onPressed: () {
                        if (!(symptoms &&
                                conditions &&
                                prevention &&
                                management) ||
                            note.text.trim().length < 3) {
                          setDialog(() => dialogError = _urdu
                              ? 'منظوری کے لیے چاروں جانچ کے خانے اور نوٹس ضروری ہیں۔'
                              : 'Approval requires all four checks and review notes.');
                          return;
                        }
                        Navigator.pop(dialogContext, 'approved');
                      },
                      child: Text(_urdu ? 'منظور کریں' : 'Approve')),
                ],
              ),
            ));
    if (decision == null || !mounted) {
      note.dispose();
      return;
    }
    try {
      await Supabase.instance.client.rpc('review_disease_kb', params: {
        'p_disease_id': row['id'],
        'p_decision': decision,
        'p_notes': note.text.trim(),
        'p_checklist': {
          'symptoms_verified': symptoms,
          'conditions_verified': conditions,
          'prevention_verified': prevention,
          'management_verified': management
        },
      });
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(decision == 'approved'
                ? (_urdu ? 'جائزہ منظور ہو گیا۔' : 'Disease record approved.')
                : (_urdu
                    ? 'ریکارڈ مسترد کر دیا گیا۔'
                    : 'Disease record rejected.'))));
      await _load();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(_urdu
                ? 'جائزہ محفوظ نہیں ہو سکا۔ ماہر کا اختیار اور ڈیٹابیس مائیگریشن چیک کریں۔'
                : 'Could not save review. Check expert access and database migration.')));
    } finally {
      note.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: ScreenAppBar(
          title: Text(_urdu
              ? 'بیماریوں کا علم: ماہر جائزہ'
              : 'Disease knowledge review'),
          actions: [
            AppBarLocaleActions(
                speechText: _urdu
                    ? 'زراعتی ماہر کے لیے بیماریوں کے علم کے ریکارڈ کا جائزہ'
                    : 'Expert review of sourced disease knowledge records')
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(_error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            shadows: AppTheme.wallpaperTextHalo)),
                    const SizedBox(height: 12),
                    FilledButton(
                        onPressed: _load,
                        child: Text(_urdu ? 'دوبارہ کوشش' : 'Retry'))
                  ]))
                : _rows.isEmpty
                    ? Center(
                        child: Text(
                            _urdu
                                ? 'جائزے کے لیے کوئی زیرِ التوا ریکارڈ نہیں۔'
                                : 'No pending source-verified records.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                shadows: AppTheme.wallpaperTextHalo)))
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: Center(
                            child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 900),
                                child: ListView(
                                    padding: const EdgeInsets.all(16),
                                    children: [
                                      Text(
                                          _urdu
                                              ? 'ماخذ سے تصدیق شدہ معلومات امیدوار شناخت میں مدد دیتی ہیں؛ یہ خود بخود زرعی منظوری نہیں بنتی۔'
                                              : 'Source-checked facts may support candidate identification. They are not agronomist approval.',
                                          style: TextStyle(
                                              color: Colors.blueGrey.shade700)),
                                      const SizedBox(height: 12),
                                      for (final row in _rows)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 14),
                                          child: Card(
                                              color: Colors.white,
                                              child: Padding(
                                                  padding:
                                                      const EdgeInsets.all(16),
                                                  child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Text(
                                                            '${row['name_en']} · ${(row['crop_type'] as String).toUpperCase()}',
                                                            style: Theme.of(
                                                                    context)
                                                                .textTheme
                                                                .titleMedium
                                                                ?.copyWith(
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w800)),
                                                        if ((row['pathogen_scientific_name']
                                                                    as String? ??
                                                                '')
                                                            .isNotEmpty)
                                                          Text(
                                                              'Pathogen: ${row['pathogen_scientific_name']}',
                                                              style: const TextStyle(
                                                                  fontStyle:
                                                                      FontStyle
                                                                          .italic)),
                                                        if ((row['spreading_nature']
                                                                    as String? ??
                                                                '')
                                                            .isNotEmpty)
                                                          Text(
                                                              'Spread: ${row['spreading_nature']}'),
                                                        const SizedBox(
                                                            height: 8),
                                                        _field('Symptoms',
                                                            row['symptoms']),
                                                        _field('Causes',
                                                            row['causes']),
                                                        _field(
                                                            'Favorable conditions',
                                                            row['favorable_weather']),
                                                        _field('Prevention',
                                                            row['prevention']),
                                                        _field('Management',
                                                            '${row['organic_treatment'] ?? ''} ${row['chemical_treatment'] ?? ''}'),
                                                        if ((row['source_notes']
                                                                    as String? ??
                                                                '')
                                                            .isNotEmpty)
                                                          Text(
                                                              'Source note: ${row['source_notes']}'),
                                                        const SizedBox(
                                                            height: 6),
                                                        SelectableText(
                                                            '${row['source_name'] ?? ''} · ${row['source_reference']}',
                                                            style: const TextStyle(
                                                                color: AppTheme
                                                                    .forest)),
                                                        const SizedBox(
                                                            height: 10),
                                                        FilledButton.icon(
                                                            onPressed: () =>
                                                                _review(row),
                                                            icon: const Icon(Icons
                                                                .fact_check_outlined),
                                                            label: Text(_urdu
                                                                ? 'جائزہ لیں'
                                                                : 'Review record')),
                                                      ]))),
                                        ),
                                    ])))),
      );

  Widget _field(String label, dynamic value) {
    final text = value is Map
        ? (value.isEmpty ? '' : value.toString())
        : (value as String? ?? '').trim();
    return Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
            '$label: ${text.isEmpty ? (_urdu ? 'ماخذ میں درج نہیں' : 'not provided in source') : text}'));
  }
}
