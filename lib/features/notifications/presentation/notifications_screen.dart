import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_bar_locale_actions.dart';
import '../data/notification_repository.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});
  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  List<AppNotification> _items = [];
  bool _loading = true;
  bool _failed = false;
  @override
  void initState() {
    super.initState();
    final repo = ref.read(notificationRepositoryProvider);
    _channel = repo.subscribe(_onInsert);
    _load();
  }

  late final dynamic _channel;

  Future<void> _load() async {
    try {
      final items = await ref.read(notificationRepositoryProvider).list();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  void _onInsert(Map<String, dynamic> json) {
    final item = AppNotification.fromJson(json);
    if (!mounted || _items.any((existing) => existing.id == item.id)) return;
    setState(() => _items = [item, ..._items]);
  }

  @override
  void dispose() {
    ref.read(notificationRepositoryProvider).unsubscribe(_channel);
    super.dispose();
  }

  Future<void> _markAll() async {
    try {
      await ref.read(notificationRepositoryProvider).markAllRead();
      if (mounted) {
        setState(() => _items = _items
            .map((item) => AppNotification(
                  id: item.id,
                  title: item.title,
                  body: item.body,
                  read: true,
                  createdAt: item.createdAt,
                ))
            .toList());
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('notifications.update_error'.tr())));
        _load();
      }
    }
  }

  Future<void> _markOne(AppNotification item) async {
    if (item.read) return;
    setState(() => _items = _items
        .map((value) => value.id == item.id
            ? AppNotification(
                id: value.id,
                title: value.title,
                body: value.body,
                read: true,
                createdAt: value.createdAt)
            : value)
        .toList());
    try {
      await ref.read(notificationRepositoryProvider).markRead(item.id);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('notifications.update_error'.tr())));
        _load();
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: ScreenAppBar(
          title: Text('notifications.title'.tr()),
          actions: [
            AppBarLocaleActions(speechText: 'read_aloud.notifications'.tr()),
            IconButton(
              tooltip: 'notifications.mark_all'.tr(),
              onPressed: _items.any((item) => !item.read) ? _markAll : null,
              icon: const Icon(Icons.done_all),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _failed
                ? Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text('notifications.load_error'.tr()),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () {
                          setState(() {
                            _loading = true;
                          });
                          _load();
                        },
                        icon: const Icon(Icons.refresh),
                        label: Text('common.retry'.tr()),
                      ),
                    ]),
                  )
                : _items.isEmpty
                    ? Center(
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.notifications_none,
                              size: 52, color: AppTheme.forest),
                          const SizedBox(height: 12),
                          Text('notifications.empty'.tr()),
                        ]),
                      )
                    : Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 820),
                          child: ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: _items.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 6),
                            itemBuilder: (context, index) {
                              final item = _items[index];
                              return Card(
                                color:
                                    item.read ? null : const Color(0xFFEAF3EC),
                                child: ListTile(
                                  leading: Icon(
                                      item.read
                                          ? Icons.notifications_none
                                          : Icons.notifications_active_outlined,
                                      color: AppTheme.forest),
                                  title: Text(item.title,
                                      style: TextStyle(
                                          fontWeight: item.read
                                              ? FontWeight.w500
                                              : FontWeight.w800)),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 5),
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(item.body),
                                          const SizedBox(height: 5),
                                          Text(
                                              DateFormat.yMMMd(context
                                                      .locale.languageCode)
                                                  .add_jm()
                                                  .format(item.createdAt),
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .labelSmall),
                                        ]),
                                  ),
                                  onTap: () => _markOne(item),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
      );
}
