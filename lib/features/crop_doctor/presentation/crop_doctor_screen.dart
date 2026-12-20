import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_bar_locale_actions.dart';
import '../data/diagnosis_providers.dart';
import '../data/diagnosis_repository.dart';
import '../domain/diagnosis_models.dart';

class CropDoctorScreen extends ConsumerStatefulWidget {
  const CropDoctorScreen({super.key});
  @override
  ConsumerState<CropDoctorScreen> createState() => _CropDoctorScreenState();
}

class _CropDoctorScreenState extends ConsumerState<CropDoctorScreen> {
  static const _supportedCrops = [
    'wheat',
    'cotton',
    'maize',
    'rice',
    'potato',
    'sugarcane',
  ];
  final _picker = ImagePicker();
  String _cropId = 'unknown';
  String _photoName = '';
  Uint8List? _photoBytes;
  bool _busy = false;
  int _step = 0;

  Future<void> _choosePhoto(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
          source: source, maxWidth: 4096, maxHeight: 4096, imageQuality: 100);
      if (file == null || !mounted) return;
      final bytes =
          await ref.read(diagnosisRepositoryProvider).compressLeafImage(file);
      if (!mounted) return;
      setState(() {
        _photoName = file.name;
        _photoBytes = bytes;
      });
    } on DiagnosisException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('crop_doctor.image_error'.tr());
    }
  }

  Future<void> _submit() async {
    final bytes = _photoBytes;
    if (bytes == null) {
      _showMessage('crop_doctor.pick_first'.tr());
      return;
    }
    final choices =
        ref.read(myCropChoicesProvider).valueOrNull ?? const <CropChoice>[];
    CropChoice? selected;
    for (final crop in choices) {
      if (crop.id == _cropId) selected = crop;
    }
    final cropType = selected?.cropType ??
        (_cropId.startsWith('type:') ? _cropId.substring(5) : 'unknown');
    if (cropType == 'unknown') {
      _showMessage('crop_doctor.crop_required'.tr());
      return;
    }
    setState(() {
      _busy = true;
      _step = 0;
    });
    try {
      final result = await ref.read(diagnosisRepositoryProvider).submit(
            imageBytes: bytes,
            cropType: cropType,
            cropId: selected?.id,
            onProgress: (stage) {
              if (mounted) setState(() => _step = stage);
            },
          );
      ref.invalidate(diagnosisHistoryProvider);
      if (mounted) {
        await context.push('/diagnosis-result',
            extra: DiagnosisRouteData(result: result, imageBytes: bytes));
      }
    } on DiagnosisException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('crop_doctor.analysis_error'.tr());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(message), behavior: SnackBarBehavior.floating));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: ScreenAppBar(
          title: Text('crop_doctor.title'.tr(),
              style: const TextStyle(fontWeight: FontWeight.w800)),
          actions: [
            AppBarLocaleActions(speechText: 'read_aloud.crop_doctor'.tr()),
            IconButton(
              tooltip: 'crop_doctor.history'.tr(),
              onPressed: () => context.push('/diagnoses'),
              icon: const Icon(Icons.history_rounded),
            ),
            const SizedBox(width: 6),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                children: [
                  Text('crop_doctor.subtitle'.tr(),
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          height: 1.5,
                          shadows: AppTheme.wallpaperTextHalo)),
                  const SizedBox(height: 18),
                  _cropPicker(),
                  const SizedBox(height: 14),
                  _photoCard(),
                  const SizedBox(height: 14),
                  if (!_busy)
                    Row(children: [
                      Expanded(
                          child: _PhotoAction(
                              icon: Icons.camera_alt_rounded,
                              label: 'crop_doctor.camera'.tr(),
                              onTap: () => _choosePhoto(ImageSource.camera))),
                      const SizedBox(width: 12),
                      Expanded(
                          child: _PhotoAction(
                              icon: Icons.photo_library_rounded,
                              label: 'crop_doctor.gallery'.tr(),
                              onTap: () => _choosePhoto(ImageSource.gallery))),
                    ]),
                  if (_busy) _AnalysisStepper(activeStep: _step),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 56,
                    child: FilledButton.icon(
                      onPressed: _busy ? null : _submit,
                      icon: _busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.auto_awesome_rounded),
                      label: Text(_busy
                          ? 'crop_doctor.analysing'.tr()
                          : 'crop_doctor.analyse'.tr()),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18)),
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.lightbulb_outline_rounded,
                              color: AppTheme.forest),
                          const SizedBox(width: 10),
                          Expanded(
                              child: Text('crop_doctor.photo_tip'.tr(),
                                  style: TextStyle(
                                      height: 1.45,
                                      color: Colors.blueGrey.shade800))),
                        ]),
                  ),
                  const SizedBox(height: 12),
                  Row(children: [
                    const Icon(Icons.lock_outline_rounded,
                        size: 17, color: Colors.blueGrey),
                    const SizedBox(width: 7),
                    Expanded(
                        child: Text('crop_doctor.private_image'.tr(),
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    shadows: AppTheme.wallpaperTextHalo))),
                  ]),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _cropPicker() {
    final crops = ref.watch(myCropChoicesProvider);
    return crops.when(
      loading: () => const Card(
          child: Padding(
              padding: EdgeInsets.all(18), child: LinearProgressIndicator())),
      error: (error, _) => Column(children: [
        Card(
          child: ListTile(
            leading:
                const Icon(Icons.sync_problem_rounded, color: AppTheme.forest),
            title: Text('crop_doctor.crop_load_error'.tr()),
            subtitle: Text('crop_doctor.crop_type_fallback'.tr()),
            trailing: IconButton(
                tooltip: 'common.retry'.tr(),
                onPressed: () => ref.invalidate(myCropChoicesProvider),
                icon: const Icon(Icons.refresh_rounded)),
          ),
        ),
        const SizedBox(height: 8),
        _cropDropdown(const <CropChoice>[]),
      ]),
      data: (items) => Card(
        child: _cropDropdown(items),
      ),
    );
  }

  Widget _cropDropdown(List<CropChoice> crops) {
    final cropIds = crops.map((crop) => crop.id).toSet();
    final selectedValue = _cropId == 'unknown' ||
            _cropId.startsWith('type:') ||
            cropIds.contains(_cropId)
        ? _cropId
        : 'unknown';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 7, 16, 4),
      child: DropdownButtonFormField<String>(
        initialValue: selectedValue,
        decoration: InputDecoration(
            labelText: 'crop_doctor.select_crop'.tr(),
            prefixIcon: const Icon(Icons.grass_rounded),
            filled: false),
        items: [
          DropdownMenuItem(value: 'unknown', child: Text('crops.unknown'.tr())),
          ..._supportedCrops.map((cropType) => DropdownMenuItem(
                value: 'type:$cropType',
                child: Text('crops.$cropType'.tr()),
              )),
          ...crops.map((crop) => DropdownMenuItem(
                value: crop.id,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(
                      child: Text(('crops.${crop.cropType}').tr() +
                          (crop.variety.isEmpty ? '' : ' · ${crop.variety}'))),
                  if (crop.isSampleData) ...[
                    const SizedBox(width: 8),
                    _SampleChip()
                  ],
                ]),
              )),
        ],
        onChanged: _busy
            ? null
            : (value) => setState(() => _cropId = value ?? 'unknown'),
      ),
    );
  }

  Widget _photoCard() {
    final imageBytes = _photoBytes;
    if (imageBytes == null) {
      return Container(
        height: 220,
        decoration: BoxDecoration(
            color: const Color(0xFFEAF1EB),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppTheme.forest.withValues(alpha: .2))),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                  color: Colors.white, shape: BoxShape.circle),
              child: const Icon(Icons.add_a_photo_rounded,
                  size: 30, color: AppTheme.forest)),
          const SizedBox(height: 12),
          Text('crop_doctor.add_photo'.tr(),
              style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.ink)),
          const SizedBox(height: 5),
          Text('crop_doctor.photo_size'.tr(),
              style: TextStyle(color: Colors.blueGrey.shade700)),
        ]),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(children: [
        Container(
            height: 260,
            width: double.infinity,
            color: Colors.black,
            child: Image.memory(imageBytes, fit: BoxFit.contain)),
        Positioned(
            left: 12,
            bottom: 12,
            child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: .62),
                    borderRadius: BorderRadius.circular(20)),
                child: Text('${(imageBytes.length / 1024).ceil()} KB · JPEG',
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w700)))),
        if (!_busy)
          Positioned(
              right: 8,
              top: 8,
              child: IconButton.filledTonal(
                tooltip: 'crop_doctor.remove_photo'.tr(),
                onPressed: () => setState(() {
                  _photoBytes = null;
                  _photoName = '';
                }),
                icon: const Icon(Icons.close_rounded),
              )),
        if (_photoName.isNotEmpty)
          Positioned(
              left: 12,
              top: 12,
              child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: .55),
                      borderRadius: BorderRadius.circular(14)),
                  child: Text(_photoName,
                      style: const TextStyle(color: Colors.white, fontSize: 11),
                      overflow: TextOverflow.ellipsis))),
      ]),
    );
  }
}

class _PhotoAction extends StatelessWidget {
  const _PhotoAction(
      {required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => SizedBox(
      height: 52,
      child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white.withValues(alpha: .78),
            foregroundColor: AppTheme.forest,
            side: BorderSide(color: AppTheme.forest.withValues(alpha: .65)),
          ),
          onPressed: onTap,
          icon: Icon(icon),
          label: Text(label)));
}

class _AnalysisStepper extends StatelessWidget {
  const _AnalysisStepper({required this.activeStep});
  final int activeStep;
  @override
  Widget build(BuildContext context) {
    const keys = [
      'crop_doctor.step_image',
      'crop_doctor.step_leaf',
      'crop_doctor.step_weather',
      'crop_doctor.step_advice'
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          for (var index = 0; index < keys.length; index++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: index < activeStep
                        ? AppTheme.forest
                        : index == activeStep
                            ? AppTheme.wheat
                            : const Color(0xFFE8ECE9),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: index < activeStep
                      ? const Icon(Icons.check_rounded,
                          color: Colors.white, size: 18)
                      : index == activeStep
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: AppTheme.ink))
                          : Text((index + 1).toString(),
                              style: const TextStyle(color: Colors.blueGrey)),
                ),
                const SizedBox(width: 12),
                Expanded(
                    child: Text(keys[index].tr(),
                        style: TextStyle(
                            fontWeight: index == activeStep
                                ? FontWeight.w800
                                : FontWeight.w500,
                            color: index <= activeStep
                                ? AppTheme.ink
                                : Colors.blueGrey))),
              ]),
            ),
        ]),
      ),
    );
  }
}

class _SampleChip extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
          color: const Color(0xFFFFF1D9),
          borderRadius: BorderRadius.circular(10)),
      child: Text('common.sample_data'.tr(),
          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800)));
}
