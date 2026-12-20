import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

enum TtsStartResult {
  started,
  stopped,
  empty,
  urduVoiceUnavailable,
  unavailable,
}

/// Cleans UI or assistant text so speech engines read it smoothly.
String normalizeSpeechText(String raw) {
  var text = raw.replaceAll(RegExp(r'https?://\S+'), ' ');
  text = text.replaceAll(RegExp(r'[*_`#~]+'), '');
  text = text.replaceAll(RegExp(r'\s*[•·|]\s*'), '. ');
  text = text.replaceAll(RegExp(r'[\r\n]+'), '. ');
  text = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  text = text.replaceAll(RegExp(r'([.۔!?؟]\s*){2,}'), '. ');
  return text.replaceAll(RegExp(r'^[.۔\s]+|[.۔\s]+$'), '').trim();
}

/// Splits text along English/Urdu sentence boundaries to avoid TTS cutoffs.
List<String> chunkTextForSpeech(String text, {int maxLength = 220}) {
  final cleaned = normalizeSpeechText(text);
  if (cleaned.isEmpty) return const [];
  if (cleaned.length <= maxLength) return [cleaned];

  final sentences = cleaned
      .split(RegExp(r'(?<=[.۔!?؟])\s+'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList(growable: false);

  final chunks = <String>[];
  final buffer = StringBuffer();

  void flush() {
    final value = buffer.toString().trim();
    if (value.isNotEmpty) chunks.add(value);
    buffer.clear();
  }

  for (final sentence in sentences) {
    if (sentence.length <= maxLength) {
      final candidateLength =
          buffer.isEmpty ? sentence.length : buffer.length + 1 + sentence.length;
      if (candidateLength > maxLength && buffer.isNotEmpty) flush();
      if (buffer.isNotEmpty) buffer.write(' ');
      buffer.write(sentence);
      continue;
    }

    flush();
    final words = sentence.split(' ');
    for (final word in words) {
      if (word.isEmpty) continue;
      final candidateLength =
          buffer.isEmpty ? word.length : buffer.length + 1 + word.length;
      if (candidateLength > maxLength && buffer.isNotEmpty) flush();
      if (buffer.isNotEmpty) buffer.write(' ');
      buffer.write(word);
    }
    flush();
  }
  flush();
  return chunks;
}

/// Selects the best installed voice map for the requested language code.
Map<String, String>? selectBestVoice(
  List<dynamic>? rawVoices,
  String languageCode,
) {
  if (rawVoices == null || rawVoices.isEmpty) return null;
  final preferred = languageCode == 'ur'
      ? const ['ur-pk', 'ur-in', 'ur']
      : const ['en-pk', 'en-gb', 'en-us', 'en'];

  final candidates = <Map<String, String>>[];
  for (final item in rawVoices) {
    if (item is! Map) continue;
    final name = item['name']?.toString().trim() ?? '';
    final locale = item['locale']?.toString().trim() ?? '';
    if (name.isEmpty || locale.isEmpty) continue;
    final normalized = locale.replaceAll('_', '-').toLowerCase();
    final matchesLanguage =
        normalized == languageCode || normalized.startsWith('$languageCode-');
    if (matchesLanguage) {
      candidates.add({'name': name, 'locale': locale});
    }
  }
  if (candidates.isEmpty) return null;

  int scoreVoice(Map<String, String> voice) {
    final locale = voice['locale']!.replaceAll('_', '-').toLowerCase();
    final name = voice['name']!.toLowerCase();
    var score = 0;
    for (var i = 0; i < preferred.length; i++) {
      final target = preferred[i];
      if (locale == target) {
        score += (preferred.length - i) * 20;
        break;
      }
      if (locale.startsWith('$target-')) {
        score += (preferred.length - i) * 10;
        break;
      }
    }
    if (name.contains('neural') || name.contains('natural')) score += 5;
    if (name.contains('google') || name.contains('microsoft')) score += 3;
    return score;
  }

  candidates.sort((a, b) => scoreVoice(b).compareTo(scoreVoice(a)));
  return candidates.first;
}

abstract class TtsService {
  Future<TtsStartResult> speak({
    required String text,
    required String languageCode,
    required VoidCallback onFinished,
  });

  Future<void> stop();
}

/// Shared wrapper around the single platform FlutterTts engine.
class FlutterTtsService implements TtsService {
  FlutterTtsService([FlutterTts? tts]) : _tts = tts ?? FlutterTts();

  final FlutterTts _tts;
  bool _initialized = false;
  int _runToken = 0;
  List<String> _pendingChunks = const [];
  VoidCallback? _onFinished;

  void _ensureInitialized() {
    if (_initialized) return;
    _initialized = true;
    _tts.setCompletionHandler(_handleChunkComplete);
    _tts.setCancelHandler(() => _finishRun());
    _tts.setErrorHandler((_) => _finishRun());
  }

  void _handleChunkComplete() {
    if (_pendingChunks.isNotEmpty) {
      final next = _pendingChunks.first;
      _pendingChunks = _pendingChunks.sublist(1);
      _tts.speak(next).then((result) {
        if (result == 0) _finishRun();
      }).catchError((_) {
        _finishRun();
      });
      return;
    }
    _finishRun();
  }

  void _finishRun() {
    _pendingChunks = const [];
    final callback = _onFinished;
    _onFinished = null;
    callback?.call();
  }

  Future<bool> _configureLanguage(String languageCode) async {
    try {
      final dynamic rawVoices = await _tts.getVoices;
      if (rawVoices is List) {
        final voice = selectBestVoice(rawVoices, languageCode);
        if (voice != null) {
          final locale = voice['locale']!.replaceAll('_', '-');
          await _tts.setLanguage(locale);
          await _tts.setVoice(voice);
          return true;
        }
      }
    } catch (_) {
      // Fall back to isLanguageAvailable below when getVoices is unsupported.
    }

    final candidates = languageCode == 'ur'
        ? const ['ur-PK', 'ur_PK', 'ur-IN', 'ur']
        : const ['en-US', 'en-GB', 'en_US', 'en'];
    for (final candidate in candidates) {
      try {
        final available = await _tts.isLanguageAvailable(candidate);
        if (available == true || available == 1) {
          await _tts.setLanguage(candidate.replaceAll('_', '-'));
          return true;
        }
      } catch (_) {}
    }

    if (languageCode == 'ur') return false;
    await _tts.setLanguage('en-US');
    return true;
  }

  @override
  Future<TtsStartResult> speak({
    required String text,
    required String languageCode,
    required VoidCallback onFinished,
  }) async {
    final chunks = chunkTextForSpeech(
      text,
      maxLength: kIsWeb ? 200 : 1200,
    );
    if (chunks.isEmpty) return TtsStartResult.empty;

    _ensureInitialized();
    final token = ++_runToken;
    _pendingChunks = const [];
    _onFinished = null;

    try {
      await _tts.stop();
      if (token != _runToken) return TtsStartResult.stopped;

      final lang = languageCode == 'ur' ? 'ur' : 'en';
      final configured = await _configureLanguage(lang);
      if (token != _runToken) return TtsStartResult.stopped;
      if (!configured) return TtsStartResult.urduVoiceUnavailable;

      // Web speechSynthesis uses 1.0 as normal speed; Android uses ~0.5.
      await _tts.setSpeechRate(kIsWeb ? 0.95 : 0.48);
      await _tts.setPitch(1.0);
      await _tts.setVolume(1.0);

      if (token != _runToken) return TtsStartResult.stopped;
      _onFinished = onFinished;
      _pendingChunks = chunks.length > 1 ? chunks.sublist(1) : const [];

      final result = await _tts.speak(chunks.first);
      if (result == 0) {
        _finishRun();
        return TtsStartResult.unavailable;
      }
      return TtsStartResult.started;
    } catch (_) {
      _finishRun();
      return TtsStartResult.unavailable;
    }
  }

  @override
  Future<void> stop() async {
    _runToken++;
    _pendingChunks = const [];
    _onFinished = null;
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
