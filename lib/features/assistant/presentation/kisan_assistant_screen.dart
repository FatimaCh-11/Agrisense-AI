import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:go_router/go_router.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_bar_locale_actions.dart';
import '../data/chat_repository.dart';
import '../domain/chat_models.dart';

class KisanAssistantScreen extends ConsumerStatefulWidget {
  const KisanAssistantScreen({super.key});
  @override
  ConsumerState<KisanAssistantScreen> createState() =>
      _KisanAssistantScreenState();
}

class _KisanAssistantScreenState extends ConsumerState<KisanAssistantScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _speech = stt.SpeechToText();
  final _tts = FlutterTts();
  List<ChatSession> _sessions = [];
  ChatSession? _session;
  List<ChatMessage> _messages = [];
  bool _loading = true,
      _sending = false,
      _listening = false,
      _speechAvailable = false;
  bool _loadFailed = false;
  String? _retryMessage;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _loadFailed = false;
      });
    }
    try {
      final repo = ref.read(chatRepositoryProvider);
      var items = await repo.sessions();
      final session = items.isEmpty ? await repo.createSession() : items.first;
      if (items.isEmpty) items = [session];
      final messages = await repo.messages(session.id);
      if (!mounted) return;
      setState(() {
        _sessions = items;
        _session = session;
        _messages = messages;
        _loading = false;
      });
      _speechAvailable = await _speech.initialize(onStatus: (status) {
        if (mounted && status != 'listening') {
          setState(() => _listening = false);
        }
      }, onError: (_) {
        if (mounted) setState(() => _listening = false);
      });
      _scrollToBottom();
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadFailed = _session == null;
        });
      }
    }
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    _speech.cancel();
    _tts.stop();
    super.dispose();
  }

  Future<void> _newConversation() async {
    if (_sending) return;
    try {
      final session = await ref.read(chatRepositoryProvider).createSession();
      setState(() {
        _session = session;
        _sessions = [session, ..._sessions];
        _messages = [];
      });
    } catch (_) {
      _snack('assistant.session_error'.tr());
    }
  }

  Future<void> _openHistory() async {
    if (_sending) return;
    try {
      _sessions = await ref.read(chatRepositoryProvider).sessions();
    } catch (_) {}
    if (!mounted) return;
    final selected = await showModalBottomSheet<ChatSession>(
        context: context,
        showDragHandle: true,
        builder: (sheet) => SafeArea(
                child: ListView(padding: const EdgeInsets.all(16), children: [
              Text('assistant.conversations'.tr(),
                  style: Theme.of(sheet).textTheme.titleLarge),
              const SizedBox(height: 8),
              if (_sessions.isEmpty) Text('assistant.empty_history'.tr()),
              ..._sessions.map((s) => ListTile(
                  leading: const Icon(Icons.chat_bubble_outline),
                  title: Text(
                      s.title.isEmpty ? 'assistant.new_chat'.tr() : s.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  subtitle: Text(DateFormat.yMMMd(context.locale.languageCode)
                      .format(s.updatedAt)),
                  onTap: () => Navigator.pop(sheet, s)))
            ])));
    if (selected == null || !mounted) return;
    try {
      final messages =
          await ref.read(chatRepositoryProvider).messages(selected.id);
      if (!mounted) return;
      setState(() {
        _session = selected;
        _messages = messages;
      });
      _scrollToBottom();
    } catch (_) {
      _snack('assistant.load_error'.tr());
    }
  }

  Future<void> _toggleMic() async {
    if (!_speechAvailable) {
      _snack('assistant.voice_unavailable'.tr());
      return;
    }
    if (_listening) {
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    final isUrdu = context.locale.languageCode == 'ur';
    final available = await _speech.locales();
    final preferred = isUrdu ? 'ur_PK' : 'en_US';
    final localeId = available
            .any((l) => l.localeId.toLowerCase() == preferred.toLowerCase())
        ? preferred
        : (available
                .where((l) =>
                    l.localeId.toLowerCase().startsWith(isUrdu ? 'ur' : 'en'))
                .firstOrNull
                ?.localeId ??
            preferred);
    setState(() => _listening = true);
    await _speech.listen(
        listenOptions: stt.SpeechListenOptions(localeId: localeId),
        onResult: (result) {
          _input.value = TextEditingValue(
              text: result.recognizedWords,
              selection: TextSelection.collapsed(
                  offset: result.recognizedWords.length));
        });
  }

  Future<void> _readAloud(String text) async {
    final language = context.locale.languageCode == 'ur' ? 'ur-PK' : 'en-US';
    try {
      await _tts.stop();
      await _tts.setLanguage(language);
      await _tts.setSpeechRate(.46);
      await _tts.speak(text);
    } catch (_) {
      _snack('assistant.read_aloud_error'.tr());
    }
  }

  Future<void> _send([String? suggested]) async {
    final message = (suggested ?? _input.text).trim();
    final session = _session;
    if (_sending ||
        message.isEmpty ||
        message.length > 500 ||
        session == null) {
      return;
    }
    _input.clear();
    final user = ChatMessage(
        id: 'local-user-${DateTime.now().microsecondsSinceEpoch}',
        role: 'user',
        content: message,
        sourceUsed: false,
        createdAt: DateTime.now());
    final assistantId =
        'local-assistant-${DateTime.now().microsecondsSinceEpoch}';
    var assistant = ChatMessage(
        id: assistantId,
        role: 'assistant',
        content: '',
        sourceUsed: false,
        createdAt: DateTime.now());
    setState(() {
      _messages = [..._messages, user, assistant];
      _sending = true;
      _retryMessage = null;
    });
    _scrollToBottom();
    try {
      await ref.read(chatRepositoryProvider).streamReply(
          sessionId: session.id,
          message: message,
          language: context.locale.languageCode == 'ur' ? 'ur' : 'en',
          onSource: (value) {
            assistant = ChatMessage(
                id: assistant.id,
                role: assistant.role,
                content: assistant.content,
                sourceUsed: value,
                createdAt: assistant.createdAt);
            _replaceMessage(assistantId, assistant);
          },
          onDelta: (delta) {
            assistant = ChatMessage(
                id: assistant.id,
                role: assistant.role,
                content: '${assistant.content}$delta',
                sourceUsed: assistant.sourceUsed,
                createdAt: assistant.createdAt);
            _replaceMessage(assistantId, assistant);
            _scrollToBottom();
          },
          onError: (message) {
            if (mounted) setState(() => _retryMessage = user.content);
            assistant = ChatMessage(
                id: assistant.id,
                role: assistant.role,
                content: 'assistant.stream_error'.tr(),
                sourceUsed: assistant.sourceUsed,
                createdAt: assistant.createdAt);
            _replaceMessage(assistantId, assistant);
          });
      try {
        final recent = await ref.read(chatRepositoryProvider).sessions();
        if (mounted) {
          setState(() {
            _sessions = recent;
            _session =
                recent.where((s) => s.id == session.id).firstOrNull ?? session;
          });
        }
      } catch (_) {
        // A successful reply remains visible if history refresh fails.
      }
    } on ChatServiceException catch (error) {
      if (mounted) setState(() => _retryMessage = user.content);
      assistant = ChatMessage(
          id: assistant.id,
          role: assistant.role,
          content: error.message,
          sourceUsed: assistant.sourceUsed,
          createdAt: assistant.createdAt);
      _replaceMessage(assistantId, assistant);
    } catch (_) {
      if (mounted) setState(() => _retryMessage = user.content);
      assistant = ChatMessage(
          id: assistant.id,
          role: assistant.role,
          content: 'assistant.send_error'.tr(),
          sourceUsed: assistant.sourceUsed,
          createdAt: assistant.createdAt);
      _replaceMessage(assistantId, assistant);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _replaceMessage(String id, ChatMessage updated) {
    if (!mounted) return;
    setState(() {
      final index = _messages.indexWhere((m) => m.id == id);
      if (index >= 0) _messages[index] = updated;
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
      }
    });
  }

  void _snack(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: ScreenAppBar(
        title: Text('assistant.title'.tr()),
        actions: [
          AppBarLocaleActions(speechText: 'assistant.title'.tr()),
          IconButton(
              tooltip: 'assistant.history'.tr(),
              onPressed: _sending ? null : _openHistory,
              icon: const Icon(Icons.history)),
          IconButton(
              tooltip: 'assistant.new_chat'.tr(),
              onPressed: _sending ? null : _newConversation,
              icon: const Icon(Icons.add_comment_outlined)),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _loadFailed
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('assistant.load_error'.tr(),
                                  textAlign: TextAlign.center),
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                onPressed: _boot,
                                icon: const Icon(Icons.refresh),
                                label: Text('assistant.retry'.tr()),
                              ),
                            ],
                          ),
                        ),
                      )
                    : Column(
                        children: [
                          Expanded(
                            child: _messages.isEmpty
                                ? _welcome()
                                : ListView.builder(
                                    controller: _scroll,
                                    padding: const EdgeInsets.fromLTRB(
                                        16, 12, 16, 16),
                                    itemCount: _messages.length,
                                    itemBuilder: (context, index) {
                                      if (index == _messages.length - 1 &&
                                          _sending &&
                                          _messages[index].content.isEmpty) {
                                        return const _TypingIndicator();
                                      }
                                      return _MessageBubble(
                                          message: _messages[index],
                                          onRead: _readAloud);
                                    },
                                  ),
                          ),
                          if (_messages.isEmpty) _quickReplies(),
                          if (_retryMessage != null && !_sending)
                            TextButton.icon(
                              onPressed: () => _send(_retryMessage),
                              icon: const Icon(Icons.refresh),
                              label: Text('assistant.retry'.tr()),
                            ),
                          _composer(),
                        ],
                      ),
          ),
        ),
      ),
    );
  }

  Widget _welcome() => Center(
      child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                    color: const Color(0xFFE4F1E8),
                    borderRadius: BorderRadius.circular(24)),
                child: const Icon(Icons.forum_rounded,
                    size: 38, color: AppTheme.forest)),
            const SizedBox(height: 16),
            Text('assistant.welcome'.tr(),
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text('assistant.grounding_note'.tr(),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall)
          ])));

  Widget _quickReplies() => Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      child: Wrap(
          spacing: 8,
          runSpacing: 4,
          alignment: WrapAlignment.center,
          children: [
            for (final key in ['spray_today', 'water_wheat', 'cotton_price'])
              ActionChip(
                  avatar: const Icon(Icons.bolt, size: 16),
                  label: Text('assistant.quick_$key'.tr()),
                  onPressed: _sending
                      ? null
                      : () => _send('assistant.quick_$key'.tr()))
          ]));

  Widget _composer() => Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        IconButton.filledTonal(
            tooltip: _listening
                ? 'assistant.stop_voice'.tr()
                : 'assistant.voice'.tr(),
            onPressed: _sending ? null : _toggleMic,
            icon: Icon(_listening ? Icons.mic : Icons.mic_none,
                color: _listening ? Colors.red : null)),
        Expanded(
            child: TextField(
                controller: _input,
                maxLength: 500,
                minLines: 1,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                    hintText: 'assistant.type_message'.tr(),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 13)),
                onSubmitted: (_) => _send())),
        const SizedBox(width: 8),
        IconButton.filled(
            tooltip: 'assistant.send'.tr(),
            onPressed: _sending ? null : () => _send(),
            icon: const Icon(Icons.send_rounded))
      ]));
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message, required this.onRead});
  final ChatMessage message;
  final ValueChanged<String> onRead;
  @override
  Widget build(BuildContext context) {
    final user = message.role == 'user';
    return Align(
        alignment: user
            ? AlignmentDirectional.centerEnd
            : AlignmentDirectional.centerStart,
        child: ConstrainedBox(
            constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * .82),
            child: Card(
                color: user ? AppTheme.forest : Colors.white,
                child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              message.content.isEmpty
                                  ? 'assistant.thinking'.tr()
                                  : message.content,
                              style: TextStyle(
                                  color: user ? Colors.white : AppTheme.ink,
                                  height: 1.4)),
                          if (!user && message.sourceUsed)
                            Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Chip(
                                    avatar: const Icon(Icons.menu_book_outlined,
                                        size: 16),
                                    label: Text('assistant.kb_source'.tr(),
                                        style: const TextStyle(fontSize: 11)))),
                          if (!user &&
                              (message.content.contains(
                                      'I am not sure, please ask your local agriculture officer') ||
                                  message.content
                                      .contains('مقامی محکمہ زراعت کے ماہر')))
                            TextButton.icon(
                              icon: const Icon(Icons.support_agent),
                              label: Text('assistant.ask_expert'.tr()),
                              onPressed: () => showDialog<void>(
                                context: context,
                                builder: (dialog) => AlertDialog(
                                  title: Text('assistant.ask_expert'.tr()),
                                  content: Text('assistant.expert_help'.tr()),
                                  actions: [
                                    TextButton(
                                        onPressed: () => Navigator.pop(dialog),
                                        child: Text('common.back'.tr())),
                                    FilledButton(
                                      onPressed: () {
                                        Navigator.pop(dialog);
                                        context.go('/crop-doctor');
                                      },
                                      child: Text(
                                          'assistant.open_crop_doctor'.tr()),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (!user && message.content.isNotEmpty)
                            Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: 'assistant.read_aloud'.tr(),
                                    onPressed: () => onRead(message.content),
                                    icon: const Icon(Icons.volume_up_outlined,
                                        size: 20)))
                        ])))));
  }
}

class _TypingIndicator extends StatelessWidget {
  const _TypingIndicator();
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.all(14),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2)),
        const SizedBox(width: 10),
        Text('assistant.thinking'.tr())
      ]));
}

extension _IterableFirstOrNull<T> on Iterable<T> {
  T? get firstOrNull {
    final iterator = this.iterator;
    return iterator.moveNext() ? iterator.current : null;
  }
}
