import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../data/auth_repository.dart';
import '../theme/app_theme.dart';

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
class AppBarLocaleActions extends StatefulWidget {
  const AppBarLocaleActions({
    super.key,
    required this.speechText,
    this.showLanguage = true,
    this.showListen = true,
  });

  final String speechText;
  final bool showLanguage;
  final bool showListen;

  @override
  State<AppBarLocaleActions> createState() => _AppBarLocaleActionsState();
}

/// Collects rendered page text while excluding controls and editable fields.
String pageReadAloudText(BuildContext context, String fallback) {
  final scaffold = context.findAncestorStateOfType<ScaffoldState>();
  if (scaffold == null) return fallback;
  final parts = <String>[];
  final seen = <String>{};
  void visit(Element element) {
    final widget = element.widget;
    if (widget is AppBar ||
        widget is TextField ||
        widget is TextFormField ||
        widget is EditableText ||
        widget is ButtonStyleButton ||
        widget is PopupMenuButton ||
        widget is DropdownButton ||
        widget is DropdownButtonFormField ||
        widget is Offstage && widget.offstage ||
        widget is Visibility && !widget.visible) {
      return;
    }
    if (widget is Text) {
      final text = (widget.data ?? widget.textSpan?.toPlainText() ?? '').trim();
      if (text.isNotEmpty && seen.add(text)) parts.add(text);
      return;
    }
    element.visitChildElements(visit);
  }

  scaffold.context.visitChildElements(visit);
  return parts.isEmpty ? fallback : parts.join('. ');
}

class _AppBarLocaleActionsState extends State<AppBarLocaleActions> {
  final _tts = FlutterTts();
  bool _speaking = false;

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  Future<void> _changeLanguage(String code) async {
    await context.setLocale(Locale(code));
    await savePreferredLanguage(code);
  }

  Future<void> _toggleSpeech() async {
    if (_speaking) {
      await _tts.stop();
      if (mounted) setState(() => _speaking = false);
      return;
    }
    try {
      await _tts
          .setLanguage(context.locale.languageCode == 'ur' ? 'ur-PK' : 'en-US');
      await _tts.setSpeechRate(.46);
      _tts.setCompletionHandler(() {
        if (mounted) setState(() => _speaking = false);
      });
      _tts.setCancelHandler(() {
        if (mounted) setState(() => _speaking = false);
      });
      setState(() => _speaking = true);
      if (!mounted) return;
      await _tts.speak(pageReadAloudText(context, widget.speechText));
    } catch (_) {
      if (mounted) {
        setState(() => _speaking = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('common.listen_error'.tr())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isUrdu = context.locale.languageCode == 'ur';
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (widget.showLanguage)
        PopupMenuButton<String>(
          tooltip: 'common.language'.tr(),
          onSelected: _changeLanguage,
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'en', child: Text('English')),
            PopupMenuItem(value: 'ur', child: Text('اردو')),
          ],
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            child: Text(isUrdu ? 'اردو' : 'EN',
                style: const TextStyle(
                    color: AppTheme.forest, fontWeight: FontWeight.w700)),
          ),
        ),
      if (widget.showListen)
        TextButton.icon(
          onPressed: _toggleSpeech,
          icon: Icon(
              _speaking ? Icons.stop_circle_outlined : Icons.volume_up_rounded,
              size: 18),
          label: Text(
              _speaking ? 'common.stop_listening'.tr() : 'common.listen'.tr(),
              maxLines: 1),
          style: TextButton.styleFrom(
            foregroundColor: AppTheme.forest,
            backgroundColor: const Color(0xFFE2F0E7),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            minimumSize: const Size(0, 40),
            visualDensity: VisualDensity.compact,
          ),
        ),
    ]);
  }
}
