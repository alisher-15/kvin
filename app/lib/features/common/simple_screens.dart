import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/session.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';
import '../driver/sync_service.dart';

/// A driver's phone may be shared: before signing out, send the offline queue of the active trip
/// and stop GPS tracking, so another account never inherits (and drops) the previous driver's data.
Future<void> signOutDriverSafe({required bool isDriver}) async {
  if (isDriver && !kIsWeb) {
    try {
      await TripSync.instance.flush().timeout(const Duration(seconds: 10));
    } catch (_) {}
    await TripSync.instance.stopTracking();
  }
  await sb.auth.signOut();
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class BlockedScreen extends ConsumerWidget {
  const BlockedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final profile = ref.watch(profileProvider).value;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.block, size: 64, color: Colors.red),
            const SizedBox(height: 16),
            Text(l.blockedTitle, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
                const {'deletion_requested', 'deleted'}.contains(profile?.json['blocked_reason'])
                    ? l.deletionRequestedText
                    : l.blockedText,
                textAlign: TextAlign.center),
            if (profile?.json['blocked_reason'] != null &&
                !const {'deletion_requested', 'deleted'}.contains(profile?.json['blocked_reason'])) ...[
              const SizedBox(height: 8),
              Text(l.rejectReasonText(profile!.json['blocked_reason'] as String)),
            ],
            const SizedBox(height: 24),
            OutlinedButton(onPressed: () => sb.auth.signOut(), child: Text(l.logout)),
          ]),
        ),
      ),
    );
  }
}

/// Profile summary + language + logout (used by driver and client).
class AccountCard extends ConsumerWidget {
  const AccountCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final p = ref.watch(profileProvider).value;
    return SectionCard(
      title: l.profile,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InfoRow(l.fullName, p?.fullName ?? '—'),
        if (p?.phone != null) InfoRow(l.phone, fmtPhone(p?.phone)),
        if (p?.email != null) InfoRow(l.emailLabel, p!.email!),
        const SizedBox(height: 8),
        Row(children: [
          const LanguageButton(),
          const Spacer(),
          OutlinedButton.icon(
            onPressed: () => signOutDriverSafe(isDriver: p?.role == 'driver'),
            icon: const Icon(Icons.logout),
            label: Text(l.logout),
          ),
        ]),
        // R-5 (App Store 5.1.1(v)): account deletion on request
        if (p?.role == 'driver' || p?.role == 'client')
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
              icon: const Icon(Icons.person_remove_outlined),
              label: Text(l.deleteAccount),
              onPressed: () async {
                if (!await confirmDialog(context, l.deleteAccount,
                    text: l.deleteAccountConfirm, okLabel: l.deleteAccount, danger: true)) {
                  return;
                }
                if (!context.mounted) return;
                final ok = await runAction(context, () async => rpc('request_account_deletion'),
                    success: l.deleteAccountDone);
                if (ok) await signOutDriverSafe(isDriver: p?.role == 'driver');
              },
            ),
          ),
      ]),
    );
  }
}
