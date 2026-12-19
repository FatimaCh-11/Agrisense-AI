import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/notification_repository.dart';

class NotificationBell extends ConsumerStatefulWidget {
  const NotificationBell({super.key});
  @override
  ConsumerState<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends ConsumerState<NotificationBell> {
  int _unread = 0;
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    final client = Supabase.instance.client;
    if (client.auth.currentUser != null) {
      final repo = ref.read(notificationRepositoryProvider);
      _channel = repo.subscribe((_) => _refreshCount());
      _refreshCount();
    }
  }

  Future<void> _refreshCount() async {
    try {
      final count =
          await ref.read(notificationRepositoryProvider).unreadCount();
      if (mounted) setState(() => _unread = count);
    } catch (_) {}
  }

  @override
  void dispose() {
    final channel = _channel;
    if (channel != null) {
      ref.read(notificationRepositoryProvider).unsubscribe(channel);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'notifications.title'.tr(),
        onPressed: () async {
          await context.push('/notifications');
          _refreshCount();
        },
        icon: Badge(
          isLabelVisible: _unread > 0,
          label: Text(_unread > 99 ? '99+' : '$_unread'),
          child: const Icon(Icons.notifications_none_rounded),
        ),
      );
}
