import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/labels.dart';
import '../../core/supa.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../l10n/gen/app_localizations.dart';
import 'staff_shell.dart';

final deletionRequestsProvider = FutureProvider.autoDispose<List<Json>>((ref) async {
  return rows(await rpc('staff_deletion_requests'));
});

String _blockerText(L l, String code) => switch (code) {
      'ACTIVE_BOOKING' => l.blockerActiveBooking,
      'ACTIVE_TRIP' => l.blockerActiveTrip,
      'DEPOSIT_OPEN' => l.blockerDepositOpen,
      'PAYOUT_OPEN' => l.blockerPayoutOpen,
      _ => code,
    };

/// R-5 / BR-34: account deletion requests. Login is already blocked; once trips and settlements are
/// closed the dispatcher anonymises the account (Edge Function "delete-account" also removes the files).
class StaffDeletionsScreen extends ConsumerWidget {
  const StaffDeletionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final lang = context.lang;
    return StaffPage(
      child: RefreshIndicator(
        onRefresh: () => ref.refresh(deletionRequestsProvider.future),
        child: AsyncBody(
          value: ref.watch(deletionRequestsProvider),
          onRetry: () => ref.invalidate(deletionRequestsProvider),
          data: (list) => list.isEmpty
              ? ListView(children: [EmptyState(l.noData, icon: Icons.person_remove_outlined)])
              : ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const Divider(height: 1, indent: 16, endIndent: 16),
                  itemBuilder: (c, i) {
                    final r = list[i];
                    final blockers = ((r['blockers'] as List?) ?? const []).cast<String>();
                    final deleted = r['deleted_at'] != null;
                    return RowTile(
                      leading: Monogram(initials(r['full_name'] as String?),
                          color: deleted ? Kvin.textSecondary : (blockers.isEmpty ? Kvin.gold : Kvin.silver),
                          icon: deleted ? Icons.person_off_outlined : null),
                      title: Text([
                        r['full_name'] ?? '—',
                        if (r['phone'] != null) fmtPhone(r['phone'] as String?),
                        if (r['email'] != null) r['email'],
                        if (r['client_name'] != null) r['client_name'],
                      ].join(' · ')),
                      subtitle: Text([
                        roleLabel(l, r['role'] as String?),
                        fmtDateTime(parseTs(r['requested_at']), lang),
                        if (deleted)
                          '${l.anonymized} ${fmtDateTime(parseTs(r['deleted_at']), lang)}'
                        else if (blockers.isEmpty)
                          l.deletionReady
                        else
                          blockers.map((b) => _blockerText(l, b)).join(', '),
                      ].join(' · ')),
                      trailing: deleted
                          ? StatusChip(l.anonymized, statusColor('closed'))
                          : FilledButton.tonal(
                              onPressed: blockers.isNotEmpty
                                  ? null
                                  : () async {
                                      if (!await confirmDialog(context, l.anonymize,
                                          text: l.anonymizeConfirm, okLabel: l.anonymize, danger: true)) {
                                        return;
                                      }
                                      if (!context.mounted) return;
                                      await runAction(
                                          context,
                                          () async => sb.functions
                                              .invoke('delete-account', body: {'user_id': r['id']}),
                                          success: l.saved);
                                      ref.invalidate(deletionRequestsProvider);
                                    },
                              child: Text(l.anonymize),
                            ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
