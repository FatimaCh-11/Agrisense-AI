import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/auth_repository.dart';
import '../theme/app_theme.dart';
import '../tts/read_aloud_view_model.dart';
import '../tts/tts_service.dart';

/// Places page actions in the toolbar and reading controls below it.
class ScreenAppBar extends StatelessWidget implements PreferredSizeWidget {
  const ScreenAppBar({
    super.key,
    required this.title,
    this.actions = const [],
    this.bottom,
  });

  final Widget title;
  final List<Widget> actions;
  final PreferredSizeWidget? bottom;

  static const double controlsHeight = 48;

  @override
  Size get preferredSize => Size.fromHeight(kToolbarHeight +
      (actions.any((a) => a is AppBarLocaleActions) ? controlsHeight : 0) +
      (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    final controls = actions.whereType<AppBarLocaleActions>().toList();
    final otherActions =
        actions.where((a) => a is! AppBarLocaleActions).toList();
    return AppBar(
      title: title,
      actions: otherActions,
      bottom: PreferredSize(
        preferredSize: Size.fromHeight((controls.isEmpty ? 0 : controlsHeight) +
            (bottom?.preferredSize.height ?? 0)),
        child: Material(
            color: Colors.white,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (controls.isNotEmpty)
                SizedBox(
                  height: controlsHeight,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(children: [
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(children: controls),
                        ),
                      ),
                    ]),
                  ),
                ),
              if (bottom != null) bottom!,
            ])),
      ),
    );
  }
}

/// Compact, shared language and read-aloud controls for screen app bars.
/// Speaks the supplied [speechText] summary in the active language and stops.
class AppBarLocaleActions extends ConsumerStatefulWidget {
  const AppBarLocaleActions({
    super.key,
    required this.speechText,
    this.showLanguage = true,
    this.showListen = true,
    this.wallpaperStyle = false,
  });

  final String speechText;
  final bool showLanguage;
  final bool showListen;
  final bool wallpaperStyle;

  @override
  ConsumerState<AppBarLocaleActions> createState() =>
      _AppBarLocaleActionsState();
}

class _AppBarLocaleActionsState extends ConsumerState<AppBarLocaleActions> {
  late final String _ownerId;
  late final ReadAloudViewModel _readAloud;

  @override
  void initState() {
    super.initState();
    _ownerId = 'page:${identityHashCode(this)}';
    _readAloud = ref.read(readAloudViewModelProvider.notifier);
  }

  @override
  void dispose() {
    _readAloud.stop(ifOwnerId: _ownerId, deferState: true);
    super.dispose();
  }

  Future<void> _changeLanguage(String code) async {
    await _readAloud.stop();
    if (!mounted) return;
    await context.setLocale(Locale(code));
    await savePreferredLanguage(code);
  }

  Future<void> _toggleSpeech() async {
    final result = await _readAloud.toggle(
      ownerId: _ownerId,
      text: widget.speechText,
      languageCode: context.locale.languageCode,
    );
    if (!mounted) return;
    if (result == TtsStartResult.urduVoiceUnavailable) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('common.urdu_voice_unavailable'.tr())),
        );
    } else if (result == TtsStartResult.unavailable) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('common.listen_error'.tr())),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isUrdu = context.locale.languageCode == 'ur';
    final speaking = ref.watch(readAloudViewModelProvider
        .select((state) => state.isSpeaking(_ownerId)));
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (widget.showLanguage)
        PopupMenuButton<String>(
          tooltip: 'common.language'.tr(),
          onSelected: _changeLanguage,
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'en', child: Text('English')),
            PopupMenuItem(value: 'ur', child: Text('اردو')),
          ],
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: widget.wallpaperStyle
                ? BoxDecoration(
                    color: AppTheme.darkForest,
                    borderRadius: BorderRadius.circular(20),
                  )
                : null,
            child: Text(isUrdu ? 'اردو' : 'EN',
                style: TextStyle(
                    color:
                        widget.wallpaperStyle ? Colors.white : AppTheme.forest,
                    fontWeight: FontWeight.w800)),
          ),
        ),
      if (widget.showListen)
        TextButton.icon(
          onPressed: _toggleSpeech,
          icon: Icon(
              speaking ? Icons.stop_circle_outlined : Icons.volume_up_rounded,
              size: 18),
          label: Text(
              speaking ? 'common.stop_listening'.tr() : 'common.listen'.tr(),
              maxLines: 1),
          style: TextButton.styleFrom(
            foregroundColor:
                widget.wallpaperStyle ? Colors.white : AppTheme.forest,
            backgroundColor: widget.wallpaperStyle
                ? AppTheme.darkForest
                : const Color(0xFFE2F0E7),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            minimumSize: const Size(0, 40),
            visualDensity: VisualDensity.compact,
          ),
        ),
    ]);
  }
}
