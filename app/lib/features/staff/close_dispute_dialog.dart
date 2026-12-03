import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/supa.dart';
import '../../core/widgets.dart';

/// R-2: close a dispute with an optional deduction (amount + reason), never above rate + deposit.
/// Returns the RPC parameters or null when cancelled.
Future<Map<String, dynamic>?> closeDisputeDialog(BuildContext context, String tripId) async {
  final l = context.l;
  final lang = context.lang;
  final s = await rpc('staff_trip_settlement', {'p_trip': tripId}) as Map;
  final max = asNum(s['max_deduction']) ?? 0;
  if (!context.mounted) return null;
  final resolution = TextEditingController();
  final amount = TextEditingController();
  final reason = TextEditingController();
  final formKey = GlobalKey<FormState>();
  num? parse(String v) => num.tryParse(v.replaceAll(RegExp(r'[\s ]'), '').replaceAll(',', '.'));

  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(l.resolution),
      content: Form(
        key: formKey,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
              controller: resolution,
              autofocus: true,
              minLines: 1,
              maxLines: 3,
              decoration: InputDecoration(labelText: l.resolution),
              validator: (v) => (v ?? '').trim().isEmpty ? l.required : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: '${l.deduction} (${l.optionalField.toLowerCase()})',
                helperText: l.deductionMax(fmtMoney(max, lang)),
              ),
              validator: (v) {
                if ((v ?? '').trim().isEmpty) return null;
                final n = parse(v!);
                if (n == null || n < 0) return l.errValidation;
                if (n > max) return l.errDeductionTooLarge;
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: reason,
              minLines: 1,
              maxLines: 3,
              decoration: InputDecoration(labelText: l.deductionReason),
              validator: (v) =>
                  (parse(amount.text) ?? 0) > 0 && (v ?? '').trim().isEmpty ? l.required : null,
            ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: Text(l.cancel)),
        FilledButton(
          onPressed: () {
            if (!formKey.currentState!.validate()) return;
            final d = parse(amount.text) ?? 0;
            Navigator.pop(c, {
              'p_trip': tripId,
              'p_resolution': resolution.text.trim(),
              'p_deduction': d,
              'p_deduction_reason': d > 0 ? reason.text.trim() : null,
            });
          },
          child: Text(l.confirm),
        ),
      ],
    ),
  );
}
