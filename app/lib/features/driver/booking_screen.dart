import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/cargo.dart';
import '../../core/format.dart';
import '../../core/labels.dart';
import '../../core/session.dart';
import '../../core/storage.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';
import 'driver_data.dart';

/// D-6..D-8: hold timer, payment details, receipt upload, queue/reserve position, manager contact, cancel.
class DriverBookingScreen extends ConsumerWidget {
  const DriverBookingScreen({super.key, required this.bookingId});
  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    ref.listen(myBookingsChangesProvider, (_, _) => ref.invalidate(myBookingsProvider));
    final bookings = ref.watch(myBookingsProvider);
    final number = bookings.value?.where((x) => x['id'] == bookingId).firstOrNull?['order_number'];
    return Scaffold(
      appBar: AppBar(title: Text(l.bookingTitle('${number ?? ''}'))),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(myBookingsProvider.future),
        child: AsyncBody(
          value: bookings,
          onRetry: () => ref.invalidate(myBookingsProvider),
          data: (list) {
            final b = list.where((x) => x['id'] == bookingId).firstOrNull;
            if (b == null) return EmptyState(l.errNotFound);
            return _BookingBody(b: b);
          },
        ),
      ),
    );
  }
}

class _BookingBody extends ConsumerWidget {
  const _BookingBody({required this.b});
  final Json b;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final lang = context.lang;
    final status = b['status'] as String;
    final settings = ref.watch(settingsProvider).value ?? const {};
    final payment = locName(settings['payment_details'], lang);
    final amount = fmtMoney(asNum(b['deposit_amount']), lang);
    final needsReceipt = status == 'hold' || status == 'reserve_offered';
    final deadline = parseTs(b['free_cancel_deadline']);
    final firstCome = b['first_come'] == true;

    return ListView(padding: const EdgeInsets.only(bottom: 32), children: [
      SectionCard(
        title: '${locName(b['origin_name'], lang)} ${context.arrow} ${locName(b['destination_name'], lang)}',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          InfoRow(l.loadingAt, fmtDateTime(parseTs(b['loading_at']), lang)),
          InfoRow(l.status, '', child: StatusChip(bookingStatusLabel(l, status), toneColor(bookingTone('driver', status)))),
          if (b['deposit_status'] != null)
            InfoRow(l.deposit, '$amount · ${depositStatusLabel(l, b['deposit_status'] as String?)}'),
          if (b['reject_reason'] != null) InfoRow(l.reason, b['reject_reason'] as String),
          if (b['queue_no'] != null) ...[
            const SizedBox(height: 8),
            Text(l.queueNo('${b['queue_no']}'), style: Theme.of(context).textTheme.headlineSmall),
          ],
          if (b['reserve_no'] != null) ...[
            const SizedBox(height: 8),
            Text(l.reserveNo('${b['reserve_no']}'), style: Theme.of(context).textTheme.headlineSmall),
          ],
          if (deadline != null && activeBookingStatuses.contains(status) && status != 'reserve')
            Text(l.freeCancelUntil(fmtDateTime(deadline, lang))),
        ]),
      ),
      if (status == 'hold')
        _TimerCard(
          until: parseTs(b['hold_expires_at'])!,
          text: (left) => l.holdTimer(fmtDuration(left)),
          onDone: () => ref.invalidate(myBookingsProvider),
        ),
      if (status == 'reserve_offered') ...[
        SectionCard(
          title: l.reserveOfferTitle,
          child: Text(l.payDeposit(amount)),
        ),
        _TimerCard(
          until: parseTs(b['offer_expires_at'])!,
          text: (left) => l.offerTimer(fmtDuration(left)),
          onDone: () => ref.invalidate(myBookingsProvider),
        ),
      ],
      if (needsReceipt || status == 'on_review')
        SectionCard(
          title: l.paymentDetails,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (needsReceipt) Text(l.payDeposit(amount), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            SelectableText(payment),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                icon: const Icon(Icons.copy),
                label: Text(l.copy),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: payment));
                  showSnack(context, l.copied);
                },
              ),
            ),
            if (status == 'on_review') Text(l.receiptOnReview),
            const SizedBox(height: 8),
            FilledButton.icon(
              icon: const Icon(Icons.receipt_long),
              label: Padding(
                padding: const EdgeInsets.all(10),
                child: Text(status == 'on_review' ? l.replaceReceipt : l.uploadReceipt),
              ),
              onPressed: () => _uploadReceipt(context, ref),
            ),
          ]),
        ),
      if (b['manager_phone'] != null)
        SectionCard(
          title: l.managerTitle,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (b['manager_name'] != null) Text(b['manager_name'] as String, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(l.managerHint),
            const SizedBox(height: 8),
            FilledButton.icon(
              icon: const Icon(Icons.call),
              label: Padding(padding: const EdgeInsets.all(10), child: Text(l.callManager)),
              onPressed: () => callPhone(b['manager_phone'] as String),
            ),
          ]),
        )
      else if (firstCome && (status == 'hold' || status == 'on_review'))
        SectionCard(
          child: Row(children: [
            const Icon(Icons.support_agent),
            const SizedBox(width: 12),
            Expanded(child: Text(l.managerAfterDeposit)),
          ]),
        ),
      if (b['trip_id'] != null && b['trip_status'] != 'cancelled')
        Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton.icon(
            icon: const Icon(Icons.local_shipping),
            label: Padding(padding: const EdgeInsets.all(10), child: Text(l.tripTitle('${b['order_number']}'))),
            onPressed: () => context.push('/driver/trip/${b['trip_id']}'),
          ),
        ),
      if (b['rate'] != null || b['payout_status'] != null)
        SectionCard(
          title: l.finance,
          child: Column(children: [
            if (b['rate'] != null) InfoRow(l.rate, fmtMoney(asNum(b['rate']), lang)),
            if (isGeneral(b))
              InfoRow(l.plan, fmtQty(l, asNum(b['loaded_qty']) ?? asNum(b['planned_qty']), b['unit'] as String?, lang))
            else
              InfoRow(l.cars, '${b['cars_count'] ?? 0}'),
            if (b['payout_deduction'] != null)
              InfoRow(l.deduction,
                  '−${fmtMoney(asNum(b['payout_deduction']), lang)} · ${b['payout_deduction_reason'] ?? ''}'),
            if (b['payout_total'] != null && b['rate'] != null && b['payout_settled_at'] == null)
              InfoRow(l.toPay,
                  '${fmtMoney(asNum(b['payout_total']), lang)} · ${payoutStatusLabel(l, b['payout_status'] as String?)}')
            else if (b['payout_status'] != null)
              InfoRow(l.payouts, b['payout_status'] == 'paid' ? l.payoutSettled : l.payoutToPay),
          ]),
        ),
      if (activeBookingStatuses.contains(status) && b['trip_status'] != 'in_transit')
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
            icon: const Icon(Icons.cancel_outlined),
            label: Text(status == 'reserve' || status == 'reserve_offered'
                ? l.leaveReserve
                : (firstCome ? l.refuseOrder : l.cancelBooking)),
            onPressed: () => _cancel(context, ref),
          ),
        ),
    ]);
  }

  Future<void> _uploadReceipt(BuildContext context, WidgetRef ref) async {
    LocalFile? file;
    if (!kIsWeb) {
      final source = await showModalBottomSheet<ImageSource?>(
        context: context,
        builder: (c) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: Text(c.l.fromGallery),
              onTap: () => Navigator.pop(c, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: Text(c.l.takePhoto),
              onTap: () => Navigator.pop(c, ImageSource.camera),
            ),
          ]),
        ),
      );
      if (source == null) return;
      final x = await ImagePicker().pickImage(source: source, imageQuality: 80, maxWidth: 2000);
      if (x != null) file = LocalFile(x.name, await x.readAsBytes());
    } else {
      final picked = await pickFiles(multiple: false);
      if (picked.isNotEmpty) file = picked.first;
    }
    if (file == null || !context.mounted) return;
    final uid = sb.auth.currentUser!.id;
    await runAction(context, () async {
      final path = await uploadBytes('receipts', '$uid/${b['id']}/${newId()}.${extOf(file!.name)}', file.bytes);
      await rpc('driver_submit_receipt', {'p_booking': b['id'], 'p_path': path});
    }, success: context.l.receiptOnReview);
    ref.invalidate(myBookingsProvider);
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final l = context.l;
    final lang = context.lang;
    Map<String, dynamic> preview;
    try {
      preview = (await rpc('driver_cancel_preview', {'p_booking': b['id']}) as Map).cast<String, dynamic>();
    } catch (_) {
      preview = const {};
    }
    if (!context.mounted) return;
    final deadline = fmtDateTime(parseTs(preview['deadline']), lang);
    final firstCome = preview['first_come'] == true || b['first_come'] == true;
    final text = firstCome
        ? (preview['has_deposit'] != true
            ? l.cancelBeforeDeposit
            : (preview['refundable'] == true ? l.cancelRefundGranted : l.cancelForfeit))
        : preview['has_deposit'] != true
            ? l.cancelNoDeposit
            : (preview['refundable'] == true ? l.cancelRefundYes(deadline) : l.cancelRefundNo(deadline));
    final ok = await confirmDialog(context, l.cancelConfirmTitle,
        text: text, okLabel: firstCome ? l.refuseOrder : l.cancelBooking, danger: true);
    if (!ok || !context.mounted) return;
    await runAction(context, () async => rpc('driver_cancel_booking', {'p_booking': b['id']}));
    ref.invalidate(myBookingsProvider);
    ref.invalidate(feedProvider);
  }
}

class _TimerCard extends StatelessWidget {
  const _TimerCard({required this.until, required this.text, this.onDone});
  final DateTime until;
  final String Function(Duration) text;
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) => Card(
        color: Theme.of(context).colorScheme.tertiaryContainer,
        margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            const Icon(Icons.timer_outlined),
            const SizedBox(width: 12),
            Expanded(
              child: Countdown(
                until: until,
                onDone: onDone,
                builder: (c, left) => Text(text(left), style: Theme.of(c).textTheme.titleMedium),
              ),
            ),
          ]),
        ),
      );
}
