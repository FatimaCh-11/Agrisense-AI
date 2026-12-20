import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'tts_service.dart';

class ReadAloudState {
  const ReadAloudState({this.activeOwnerId});

  final String? activeOwnerId;

  bool isSpeaking(String ownerId) => activeOwnerId == ownerId;
}

final ttsServiceProvider = Provider<TtsService>((ref) {
  final service = FlutterTtsService();
  ref.onDispose(() {
    service.stop();
  });
  return service;
});

final readAloudViewModelProvider =
    NotifierProvider<ReadAloudViewModel, ReadAloudState>(
  ReadAloudViewModel.new,
);

class ReadAloudViewModel extends Notifier<ReadAloudState> {
  int _sessionToken = 0;

  @override
  ReadAloudState build() => const ReadAloudState();

  Future<TtsStartResult> toggle({
    required String ownerId,
    required String text,
    required String languageCode,
  }) async {
    if (state.isSpeaking(ownerId)) {
      await stop(ifOwnerId: ownerId);
      return TtsStartResult.stopped;
    }
    return speak(ownerId: ownerId, text: text, languageCode: languageCode);
  }

  Future<TtsStartResult> speak({
    required String ownerId,
    required String text,
    required String languageCode,
  }) async {
    final token = ++_sessionToken;
    state = ReadAloudState(activeOwnerId: ownerId);
    final result = await ref.read(ttsServiceProvider).speak(
          text: text,
          languageCode: languageCode,
          onFinished: () {
            if (token == _sessionToken) {
              state = const ReadAloudState();
            }
          },
        );
    if (token == _sessionToken && result != TtsStartResult.started) {
      state = const ReadAloudState();
    }
    return result;
  }

  Future<void> stop({String? ifOwnerId, bool deferState = false}) async {
    if (state.activeOwnerId == null) return;
    if (ifOwnerId != null && state.activeOwnerId != ifOwnerId) return;
    _sessionToken++;
    if (deferState) {
      final token = _sessionToken;
      Future.microtask(() {
        if (token == _sessionToken) state = const ReadAloudState();
      });
    } else {
      state = const ReadAloudState();
    }
    await ref.read(ttsServiceProvider).stop();
  }
}
