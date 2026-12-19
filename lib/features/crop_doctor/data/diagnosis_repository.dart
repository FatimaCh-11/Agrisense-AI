import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../domain/diagnosis_models.dart';
import '../../../core/offline/local_cache.dart';

class DiagnosisException implements Exception {
  const DiagnosisException(this.message);
  final String message;
  @override
  String toString() => message;
}

class DiagnosisRepository {
  DiagnosisRepository(this._client);
  final SupabaseClient _client;

  Future<List<CropChoice>> getMyCrops() async {
    try {
      final rows = await _client
          .from('crops_with_current_stage')
          .select('id,crop_type,variety,growth_stage,is_sample_data')
          .eq('status', 'active')
          .eq('is_sample_data', false)
          .order('sowing_date', ascending: false);
      return rows
          .map((row) => CropChoice.fromJson(Map<String, Object?>.from(row)))
          .toList(growable: false);
    } on PostgrestException catch (error) {
      debugPrint(
          'Could not load saved crops (${error.code ?? 'unknown'}): ${error.message}');
      throw const DiagnosisException(
          'Could not load your crops from the database. Choose a crop type and retry.');
    } catch (_) {
      throw const DiagnosisException(
          'Could not load your crops. Check your connection and retry.');
    }
  }

  Future<Uint8List> compressLeafImage(XFile file) async {
    try {
      final source = await file.readAsBytes();
      if (source.length > 5 * 1024 * 1024) {
        throw const DiagnosisException('Choose an image smaller than 5 MB.');
      }
      if (!_isSupportedImage(source)) {
        throw const DiagnosisException('Choose a JPEG, PNG or WebP image.');
      }
      if (kIsWeb) return _compressForWeb(source);
      for (final quality in [85, 75, 65, 55, 45, 35, 25]) {
        final output = await FlutterImageCompress.compressWithList(
          source,
          minWidth: 1024,
          minHeight: 1024,
          quality: quality,
          format: CompressFormat.jpeg,
          keepExif: false,
        );
        if (output.length <= 500 * 1024) return Uint8List.fromList(output);
      }
      throw const DiagnosisException(
          'This image will not fit under 500 KB. Try a closer, simpler photo.');
    } on DiagnosisException {
      rethrow;
    } catch (_) {
      throw const DiagnosisException(
          'We could not read that image. Choose a JPEG, PNG or WebP photo.');
    }
  }

  bool _isSupportedImage(Uint8List bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xff &&
        bytes[1] == 0xd8 &&
        bytes[2] == 0xff) {
      return true;
    }
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4e &&
        bytes[3] == 0x47) {
      return true;
    }
    return bytes.length >= 12 &&
        String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
        String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP';
  }

  Uint8List _compressForWeb(Uint8List bytes) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      throw const DiagnosisException(
          'We could not read that image. Choose another photo.');
    }
    final scale = math.min(1.0, 1024 / math.max(decoded.width, decoded.height));
    final resized = scale < 1
        ? img.copyResize(decoded,
            width: (decoded.width * scale).round(),
            height: (decoded.height * scale).round())
        : decoded;
    for (final quality in [85, 75, 65, 55, 45, 35, 25]) {
      final output = img.encodeJpg(resized, quality: quality);
      if (output.length <= 500 * 1024) return Uint8List.fromList(output);
    }
    throw const DiagnosisException(
        'This image will not fit under 500 KB. Try a closer, simpler photo.');
  }

  Future<DiagnosisResult> submit({
    required Uint8List imageBytes,
    required String cropType,
    String? cropId,
    void Function(int stage)? onProgress,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const DiagnosisException(
          'Please sign in again before sending a photo.');
    }
    final imagePath = '${user.id}/${DateTime.now().microsecondsSinceEpoch}.jpg';
    RealtimeChannel? progressChannel;
    try {
      if (imageBytes.isEmpty || imageBytes.length > 500 * 1024) {
        throw const DiagnosisException(
            'The compressed photo must be 500 KB or smaller.');
      }
      await _client.storage.from('leaf-images').uploadBinary(
            imagePath,
            imageBytes,
            fileOptions:
                const FileOptions(contentType: 'image/jpeg', upsert: false),
          );
      final progressId = const Uuid().v4();
      final subscribed = Completer<void>();
      final channel = _client
          .channel('diagnosis-progress-$progressId')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'diagnosis_progress',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'id',
              value: progressId,
            ),
            callback: (payload) {
              final stage = payload.newRecord['stage'] as String?;
              const stages = [
                'checking_image',
                'analysing_leaf',
                'checking_weather',
                'preparing_advice'
              ];
              final index = stages.indexOf(stage ?? '');
              if (index >= 0) onProgress?.call(index);
            },
          )
          .subscribe((status, error) {
        if (status == RealtimeSubscribeStatus.subscribed &&
            !subscribed.isCompleted) {
          subscribed.complete();
        } else if ((status == RealtimeSubscribeStatus.channelError ||
                status == RealtimeSubscribeStatus.timedOut) &&
            !subscribed.isCompleted) {
          subscribed.completeError(
              error ?? StateError('Realtime progress is unavailable'));
        }
      });
      progressChannel = channel;
      try {
        await subscribed.future.timeout(const Duration(seconds: 5));
      } catch (_) {
        onProgress?.call(0);
      }
      final response = await _client.functions.invoke(
        'diagnose-crop',
        body: {
          'image_path': imagePath,
          'progress_id': progressId,
          'crop_type': cropType,
          'crop_id': cropId,
        },
      );
      if (response.data is! Map) {
        throw const DiagnosisException(
            'The diagnosis service returned an unreadable result.');
      }
      final data = Map<String, Object?>.from(response.data as Map);
      if (data['rejected'] == true) {
        try {
          await _client.storage.from('leaf-images').remove([imagePath]);
        } catch (_) {}
        throw DiagnosisException(data['user_message'] as String? ??
            'Please take a clear, close-up photo of a leaf in daylight.');
      }
      onProgress?.call(3);
      return DiagnosisResult.fromJson(data);
    } on DiagnosisException {
      rethrow;
    } on FunctionException catch (error) {
      throw DiagnosisException(_functionMessage(error));
    } on StorageException {
      throw const DiagnosisException(
          'We could not securely upload this photo. Check your connection and try again.');
    } catch (_) {
      throw const DiagnosisException(
          'Diagnosis failed. Your photo is private; please retry.');
    } finally {
      if (progressChannel != null) {
        try {
          await _client.removeChannel(progressChannel);
        } catch (_) {}
      }
    }
  }

  String _functionMessage(FunctionException error) {
    final context = error.details;
    if (context is Map && context['error'] is String) {
      return context['error'] as String;
    }
    if (error.status == 429) {
      return 'You have reached the hourly diagnosis limit. Try again later.';
    }
    return 'We could not complete the diagnosis. Check your connection and retry.';
  }

  Future<List<DiagnosisResult>> getHistory() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return const [];
    try {
      final rows = await _client
          .from('diagnoses')
          .select(
              'id,image_path,ai_result,confidence,severity,status,weather_snapshot,model_version,prompt_version,created_at,crop:crops(crop_type)')
          .order('created_at', ascending: false)
          .limit(50);
      final normalized = rows.map<Map<String, dynamic>>((row) {
        final json = Map<String, dynamic>.from(row);
        final crop = json.remove('crop');
        if (crop is Map) json['crop_type'] = crop['crop_type'];
        return json;
      }).toList(growable: false);
      try {
        await LocalCache.instance
            .putRows(userId, 'diagnoses', 'history', normalized);
      } catch (_) {}
      return normalized
          .map(
              (row) => DiagnosisResult.fromJson(Map<String, Object?>.from(row)))
          .toList(growable: false);
    } catch (_) {
      final cached =
          LocalCache.instance.getRows(userId, 'diagnoses', 'history');
      if (cached != null) {
        return cached
            .map((row) => DiagnosisResult.fromJson(row))
            .toList(growable: false);
      }
      throw const DiagnosisException(
          'Could not load your diagnosis history. Check your connection and retry.');
    }
  }

  Future<void> requestExpertReview(String diagnosisId) async {
    try {
      await _client.functions
          .invoke('request-expert-review', body: {'diagnosis_id': diagnosisId});
    } on FunctionException catch (error) {
      throw DiagnosisException(_functionMessage(error));
    } catch (_) {
      throw const DiagnosisException(
          'Could not send the expert review request. Please try again.');
    }
  }

  Future<String> getSignedImageUrl(String diagnosisId) async {
    try {
      final response = await _client.functions
          .invoke('diagnosis-image', body: {'diagnosis_id': diagnosisId});
      if (response.data is! Map) {
        throw const DiagnosisException(
            'The private photo link was unreadable.');
      }
      final url = (response.data as Map)['signed_url'];
      if (url is! String || url.isEmpty) {
        throw const DiagnosisException('The private photo is unavailable.');
      }
      return url;
    } on FunctionException catch (error) {
      throw DiagnosisException(_functionMessage(error));
    } on DiagnosisException {
      rethrow;
    } catch (_) {
      throw const DiagnosisException(
          'Could not open the private photo. Check your connection and retry.');
    }
  }
}
