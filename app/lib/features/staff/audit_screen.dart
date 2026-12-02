import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';
import 'staff_shell.dart';

final auditProvider = FutureProvider.autoDispose<List<Json>>((ref) async {
  final logs = rows(await sb.from('audit_log').select().order('at', ascending: false).limit(300));
  final actorIds = logs.map((e) => e['actor_id']).whereType<String>().toSet().toList();
  final names = actorIds.isEmpty
      ? <Json>[]
      : rows(await sb.from('profiles').select('id, full_name, phone').inFilter('id', actorIds));
  final byId = {for (final n in names) n['id']: n['full_name'] ?? n['phone']};
  return [for (final e in logs) {...e, 'actor_name': byId[e['actor_id']] ?? '—'}];
});

/// S-5: who changed what and when.
class StaffAuditScreen extends ConsumerWidget {
  const StaffAuditScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    return StaffPage(
      child: RefreshIndicator(
        onRefresh: () => ref.refresh(auditProvider.future),
        child: AsyncBody(
          value: ref.watch(auditProvider),
          onRetry: () => ref.invalidate(auditProvider),
          data: (list) => list.isEmpty
              ? ListView(children: [EmptyState(l.noData)])
              : ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (c, i) {
                    final e = list[i];
                    final details = e['details'];
                    final short = details is Map && details.isNotEmpty && details.length <= 3 && !details.containsKey('old')
                        ? jsonEncode(details)
                        : '';
                    return ListTile(
                      dense: true,
                      leading: const Icon(Icons.history),
                      title: Text('${e['entity']} · ${e['action']}${short.isEmpty ? '' : ' · $short'}'),
                      subtitle: Text('${e['actor_name']} · ${fmtDateTime(parseTs(e['at']), context.lang)}'),
                      onTap: () => showDialog(
                        context: context,
                        builder: (_) => AlertDialog(
                          title: Text('${e['entity']} · ${e['action']}'),
                          content: SingleChildScrollView(
                            child: SelectableText(const JsonEncoder.withIndent('  ').convert(details)),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
