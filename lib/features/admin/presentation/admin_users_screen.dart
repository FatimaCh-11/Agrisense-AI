import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../data/admin_repository.dart';
import '../domain/admin_models.dart';

class AdminUsersScreen extends ConsumerStatefulWidget {
  const AdminUsersScreen({super.key});
  @override
  ConsumerState<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends ConsumerState<AdminUsersScreen> {
  List<AdminUser> _users = [];
  String _search = '', _role = 'all';
  bool _loading = true, _failed = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final users = await ref.read(adminRepositoryProvider).users();
      if (mounted) {
        setState(() {
          _users = users;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  List<AdminUser> get _filtered => _users.where((user) {
        if (_role != 'all' && user.role != _role) {
          return false;
        }
        return '${user.fullName} ${user.phone ?? ''} ${user.district}'
            .toLowerCase()
            .contains(_search);
      }).toList(growable: false);

  Future<void> _changeRole(AdminUser user) async {
    final currentUserId = Supabase.instance.client.auth.currentUser?.id;
    if (user.id == currentUserId) return;
    final role = await showDialog<String>(
        context: context,
        builder: (dialog) => AlertDialog(
              title: Text('admin.change_role'.tr()),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                for (final value in ['farmer', 'expert', 'admin'])
                  ListTile(
                    leading: Icon(user.role == value
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off),
                    title: Text('demo.$value'.tr()),
                    onTap: () => Navigator.pop(dialog, value),
                  ),
              ]),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog),
                    child: Text('common.back'.tr()))
              ],
            ));
    if (!mounted || role == null || role == user.role) return;
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
              title: Text('admin.confirm_role'.tr()),
              content: Text('admin.confirm_role_body'
                  .tr(args: [user.fullName, 'demo.$role'.tr()])),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog, false),
                    child: Text('common.back'.tr())),
                FilledButton(
                    onPressed: () => Navigator.pop(dialog, true),
                    child: Text('admin.change_role'.tr())),
              ],
            ));
    if (!mounted || confirmed != true) return;
    try {
      await ref.read(adminRepositoryProvider).setUserRole(user.id, role);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('admin.role_updated'.tr())));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('admin.role_error'.tr())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_failed) {
      return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('admin.users_error'.tr()),
        const SizedBox(height: 12),
        FilledButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh),
            label: Text('common.retry'.tr()))
      ]));
    }
    return Column(children: [
      Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
              decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: 'admin.search_users'.tr(),
                  border: const OutlineInputBorder()),
              onChanged: (value) =>
                  setState(() => _search = value.trim().toLowerCase()))),
      Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: DropdownButtonFormField<String>(
            initialValue: _role,
            decoration: InputDecoration(
                labelText: 'admin.filter_role'.tr(),
                labelStyle: const TextStyle(
                    color: AppTheme.ink, fontWeight: FontWeight.w700),
                floatingLabelStyle: const TextStyle(
                    color: AppTheme.forest, fontWeight: FontWeight.w800),
                filled: true,
                fillColor: Colors.white,
                border: const OutlineInputBorder()),
            items: [
              DropdownMenuItem(
                  value: 'all', child: Text('admin.all_roles'.tr())),
              for (final role in ['farmer', 'expert', 'admin'])
                DropdownMenuItem(value: role, child: Text('demo.$role'.tr()))
            ],
            onChanged: (value) => setState(() => _role = value ?? 'all'),
          )),
      Expanded(
          child: _filtered.isEmpty
              ? Center(child: Text('admin.no_users'.tr()))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    itemCount: _filtered.length,
                    itemBuilder: (context, index) {
                      final user = _filtered[index];
                      final isSelf = user.id ==
                          Supabase.instance.client.auth.currentUser?.id;
                      return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Card(
                              child: ListTile(
                            leading: CircleAvatar(
                                backgroundColor: const Color(0xFFE4F1E8),
                                child: Icon(
                                    user.role == 'expert'
                                        ? Icons.health_and_safety_outlined
                                        : user.role == 'admin'
                                            ? Icons
                                                .admin_panel_settings_outlined
                                            : Icons.person_outline,
                                    color: AppTheme.forest)),
                            title: Text(
                                user.fullName.isEmpty
                                    ? 'admin.unnamed_user'.tr()
                                    : user.fullName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                            subtitle: Text(
                                '${'demo.${user.role}'.tr()} · ${user.district}${user.phone == null ? '' : ' · ${user.phone}'}\n${DateFormat.yMMMd(context.locale.languageCode).format(user.createdAt)}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis),
                            isThreeLine: true,
                            trailing: isSelf
                                ? Chip(label: Text('admin.you'.tr()))
                                : IconButton(
                                    tooltip: 'admin.change_role'.tr(),
                                    onPressed: () => _changeRole(user),
                                    icon: const Icon(
                                        Icons.manage_accounts_outlined)),
                            onTap: isSelf ? null : () => _changeRole(user),
                          )));
                    },
                  ))),
    ]);
  }
}
