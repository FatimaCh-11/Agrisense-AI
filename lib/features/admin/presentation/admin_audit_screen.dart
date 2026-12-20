import 'dart:convert';

import 'package:csv/csv.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/downloads/csv_download.dart';
import '../data/admin_repository.dart';
import '../domain/admin_models.dart';

class AdminAuditScreen extends ConsumerStatefulWidget {
  const AdminAuditScreen({super.key});
  @override
  ConsumerState<AdminAuditScreen> createState() => _AdminAuditScreenState();
}

class _AdminAuditScreenState extends ConsumerState<AdminAuditScreen> {
  late DateTime _from, _to;
  List<AdminAuditEntry> _entries = [];
  String _search = '';
  bool _loading = true, _failed = false, _exporting = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _to = DateTime(now.year, now.month, now.day);
    _from = _to.subtract(const Duration(days: 29));
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final rows = await ref
          .read(adminRepositoryProvider)
          .auditLogs(from: _from, to: _to);
      if (mounted) {
        setState(() {
          _entries = rows;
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

  Future<void> _pickDate({required bool start}) async {
    final date = await showDatePicker(
      context: context,
      initialDate: start ? _from : _to,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (!mounted || date == null) return;
    if (start && date.isAfter(_to)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('admin.invalid_range'.tr())));
      return;
    }
    if (!start && date.isBefore(_from)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('admin.invalid_range'.tr())));
      return;
    }
    setState(() {
      if (start) {
        _from = date;
      } else {
        _to = date;
      }
    });
    _load();
  }

  List<AdminAuditEntry> get _filtered => _entries.where((entry) {
        if (_search.isEmpty) return true;
        final text =
            '${entry.actorName} ${entry.actorId} ${entry.action} ${entry.entity} ${entry.entityId} ${jsonEncode(entry.metadata)}'
                .toLowerCase();
        return text.contains(_search);
      }).toList(growable: false);

  String _safeCell(String value) {
    final clean = value.replaceAll('\r', ' ').replaceAll('\n', ' ');
    if (RegExp(r'^[\s]*[=+\-@]').hasMatch(clean)) return "'$clean";
    return clean;
  }

  Future<void> _export() async {
    setState(() => _exporting = true);
    try {
      final rows = <List<dynamic>>[
        [
          'created_at',
          'actor_name',
          'actor_id',
          'action',
          'entity',
          'entity_id',
          'metadata'
        ],
        for (final entry in _filtered)
          [
            entry.createdAt.toIso8601String(),
            entry.actorName ?? '',
            entry.actorId ?? '',
            entry.action,
            entry.entity,
            entry.entityId ?? '',
            jsonEncode(entry.metadata),
          ],
      ];
      final csv = const ListToCsvConverter().convert(rows
          .map((row) => row.map((cell) => _safeCell('$cell')).toList())
          .toList());
      final name =
          'agrisense-audit-${_from.toIso8601String().substring(0, 10)}-${_to.toIso8601String().substring(0, 10)}.csv';
      final bytes = Uint8List.fromList(utf8.encode('\uFEFF$csv'));
      if (kIsWeb) {
        downloadCsv(bytes, name);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content:
                  Text('admin.exported'.tr(args: ['${_filtered.length}']))));
        }
        return;
      }
      final saved = await FilePicker.platform.saveFile(
        dialogTitle: 'admin.export_audit'.tr(),
        fileName: name,
        type: FileType.custom,
        allowedExtensions: const ['csv'],
        bytes: bytes,
      );
      if (saved != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('admin.exported'.tr(args: ['${_filtered.length}']))));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('admin.export_error'.tr())));
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(children: [
            Row(children: [
              Expanded(
                  child: OutlinedButton.icon(
                      onPressed: () => _pickDate(start: true),
                      icon: const Icon(Icons.calendar_today_outlined),
                      label: Text(DateFormat.yMMMd(context.locale.languageCode)
                          .format(_from)))),
              const SizedBox(width: 8),
              Expanded(
                  child: OutlinedButton.icon(
                      onPressed: () => _pickDate(start: false),
                      icon: const Icon(Icons.event_outlined),
                      label: Text(DateFormat.yMMMd(context.locale.languageCode)
                          .format(_to)))),
            ]),
            const SizedBox(height: 8),
            TextField(
                decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: 'admin.search_audit'.tr(),
                    border: const OutlineInputBorder()),
                onChanged: (value) =>
                    setState(() => _search = value.trim().toLowerCase())),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FilledButton.icon(
                onPressed: _exporting || _filtered.isEmpty ? null : _export,
                icon: _exporting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.download_outlined),
                label: Text('admin.export_audit'.tr()),
              ),
            ),
          ]),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _failed
                  ? Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text('admin.audit_error'.tr()),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                          onPressed: _load,
                          icon: const Icon(Icons.refresh),
                          label: Text('common.retry'.tr()))
                    ]))
                  : _filtered.isEmpty
                      ? Center(child: Text('admin.audit_empty'.tr()))
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            itemCount: _filtered.length,
                            itemBuilder: (context, index) {
                              final entry = _filtered[index];
                              return Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Card(
                                    child: ExpansionTile(
                                      leading: const Icon(Icons.history,
                                          color: Color(0xFF256548)),
                                      title: Text(entry.action,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700)),
                                      subtitle: Text(
                                          '${entry.actorName?.isNotEmpty == true ? entry.actorName : 'admin.system_actor'.tr()} · ${entry.entity} · ${DateFormat.yMMMd(context.locale.languageCode).add_jm().format(entry.createdAt)}',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis),
                                      childrenPadding:
                                          const EdgeInsets.fromLTRB(
                                              16, 0, 16, 14),
                                      children: [
                                        if (entry.entityId != null)
                                          SelectableText(
                                              '${'admin.entity_id'.tr()}: ${entry.entityId}'),
                                        SelectableText(
                                            '${'admin.actor_id'.tr()}: ${entry.actorId ?? '—'}'),
                                        SelectableText(
                                            const JsonEncoder.withIndent('  ')
                                                .convert(entry.metadata)),
                                      ],
                                    ),
                                  ));
                            },
                          )),
        ),
      ]);
}
