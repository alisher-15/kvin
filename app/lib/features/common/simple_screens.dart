import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/session.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';
import '../driver/sync_service.dart';
import '../../core/theme.dart';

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
            const Icon(Icons.block, size: 64, color: Kvin.danger),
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
    final t = Theme.of(context).textTheme;
    return SectionCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: Kvin.metalGradient,
              border: Border.all(color: Kvin.gold, width: 1.5),
            ),
            child: Text(initials(p?.fullName),
                style: const TextStyle(color: Kvin.onGold, fontWeight: FontWeight.w700, fontSize: 20)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p?.fullName ?? '—', style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text([if (p?.phone != null) fmtPhone(p?.phone), if (p?.email != null) p!.email!].join(' · '),
                  style: t.bodyMedium?.copyWith(color: Kvin.textSecondary, fontFeatures: Kvin.tabular)),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        const Divider(),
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
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton.icon(
            onPressed: () => context.push('/password'),
            icon: const Icon(Icons.password),
            label: Text(l.changePassword),
          ),
        ),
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

/// Branded 404 for unknown deep links (instead of the raw GoException page).
class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Opacity(opacity: 0.5, child: KvinLogo(size: 96)),
              const SizedBox(height: 24),
              Text('404', style: t.displaySmall?.copyWith(color: Kvin.goldLight, fontWeight: FontWeight.w700, letterSpacing: 4)),
              const SizedBox(height: 8),
              Text(l.pageNotFound, textAlign: TextAlign.center, style: t.titleMedium?.copyWith(color: Kvin.textSecondary)),
              const SizedBox(height: 24),
              FilledButton(onPressed: () => GoRouter.of(context).go('/'), child: Text(l.goHome)),
            ]),
          ),
        ),
      ),
    );
  }
}
