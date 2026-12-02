import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/notification_text.dart';
import '../../core/router.dart';
import '../../core/session.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final role = ref.watch(profileProvider).value?.role ?? 'driver';
    final list = ref.watch(notificationsStreamProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.notifications),
        actions: [
          TextButton(
            onPressed: () => runAction(context, () async => rpc('mark_notifications_read')),
            child: Text(l.markAllRead),
          ),
        ],
      ),
      body: AsyncBody(
        value: list,
        data: (items) => items.isEmpty
            ? EmptyState(l.noData, icon: Icons.notifications_none)
            : ListView.separated(
                itemCount: items.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (c, i) {
                  final n = items[i];
                  final params = (n['params'] as Map?)?.cast<String, dynamic>() ?? {};
                  final (title, body) = NotificationTexts.render(n['type'] as String, params, context.lang);
                  final unread = n['read_at'] == null;
                  return ListTile(
                    leading: Icon(unread ? Icons.circle : Icons.circle_outlined,
                        size: 12, color: unread ? Theme.of(c).colorScheme.primary : null),
                    title: Text(title, style: TextStyle(fontWeight: unread ? FontWeight.bold : null)),
                    subtitle: Text('$body\n${fmtDateTime(parseTs(n['created_at']), context.lang)}'),
                    isThreeLine: true,
                    onTap: () {
                      if (unread) {
                        rpc('mark_notifications_read', {'p_ids': [n['id']]});
                      }
                      final target = notificationTarget(role, params);
                      if (target != null) context.push(target);
                    },
                  );
                },
              ),
      ),
    );
  }
}
