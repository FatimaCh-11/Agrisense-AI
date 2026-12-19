import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'diagnosis_repository.dart';

final diagnosisRepositoryProvider = Provider<DiagnosisRepository>((ref) {
  return DiagnosisRepository(Supabase.instance.client);
});

final diagnosisHistoryProvider = FutureProvider.autoDispose((ref) {
  return ref.watch(diagnosisRepositoryProvider).getHistory();
});

final myCropChoicesProvider = FutureProvider.autoDispose((ref) {
  return ref.watch(diagnosisRepositoryProvider).getMyCrops();
});
