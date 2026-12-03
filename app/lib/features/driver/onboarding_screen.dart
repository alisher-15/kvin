import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/cargo.dart';
import '../../core/format.dart';
import '../../core/labels.dart';
import '../../core/session.dart';
import '../../core/storage.dart';
import '../../core/supa.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'driver_data.dart';

/// D-1..D-4: profile, truck and the configurable list of documents (BR-1..BR-3).
class DriverOnboardingScreen extends ConsumerWidget {
  const DriverOnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final state = ref.watch(driverStateProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l.onboardingTitle), actions: const [LanguageButton()]),
      body: AsyncBody(
        value: state,
        onRetry: () => ref.invalidate(driverStateProvider),
        data: (s) => ListView(padding: const EdgeInsets.only(top: 8, bottom: 32), children: [
          _OnboardingHeader(state: s),
          _ProfileForm(state: s),
          _TruckForm(state: s),
          SectionCard(
            title: l.stepDocuments,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(l.documentsHint),
              const SizedBox(height: 8),
              // documents of the chosen body type (+ optional ones such as ADR)
              for (final t in s.types.where((t) => docAppliesTo(t, s.truck?['body_type_id'] as String?)))
                _DocTile(type: t, doc: s.docFor(t['id'] as String)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _ProfileForm extends ConsumerStatefulWidget {
  const _ProfileForm({required this.state});
  final DriverState state;

  @override
  ConsumerState<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<_ProfileForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: ref.read(profileProvider).value?.fullName ?? '');
  late final _citizenship = TextEditingController(text: widget.state.profile['citizenship'] as String? ?? '');
  late final _contact = TextEditingController(text: widget.state.profile['extra_contact'] as String? ?? '');
  late bool _terms = widget.state.termsAccepted;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return SectionCard(
      title: l.stepProfile,
      child: Form(
        key: _form,
        child: Column(children: [
          TextFormField(
            controller: _name,
            decoration: InputDecoration(labelText: l.fullName),
            validator: (v) => (v ?? '').trim().isEmpty ? l.required : null,
          ),
          const SizedBox(height: 10),
          TextFormField(controller: _citizenship, decoration: InputDecoration(labelText: l.citizenship)),
          const SizedBox(height: 10),
          TextFormField(controller: _contact, decoration: InputDecoration(labelText: l.extraContact)),
          if (!widget.state.termsAccepted)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _terms,
              onChanged: (v) => setState(() => _terms = v ?? false),
              title: Text(l.acceptTerms, style: Theme.of(context).textTheme.bodySmall),
            ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton(
              onPressed: () async {
                if (!_form.currentState!.validate()) return;
                if (!_terms) {
                  showSnack(context, l.errTermsRequired, error: true);
                  return;
                }
                final ok = await runAction(context, () async {
                  await rpc('driver_save_profile', {
                    'p_full_name': _name.text,
                    'p_citizenship': _citizenship.text,
                    'p_extra_contact': _contact.text,
                    'p_accept_terms': _terms,
                  });
                }, success: l.saved);
                if (ok) {
                  ref.invalidate(driverStateProvider);
                  ref.invalidate(profileProvider);
                }
              },
              child: Text(l.save),
            ),
          ),
        ]),
      ),
    );
  }
}

class _TruckForm extends ConsumerStatefulWidget {
  const _TruckForm({required this.state});
  final DriverState state;

  @override
  ConsumerState<_TruckForm> createState() => _TruckFormState();
}

class _TruckFormState extends ConsumerState<_TruckForm> {
  final _form = GlobalKey<FormState>();
  late final _tractor = TextEditingController(text: widget.state.truck?['tractor_plate'] as String? ?? '');
  late final _trailer = TextEditingController(text: widget.state.truck?['trailer_plate'] as String? ?? '');
  late final _model = TextEditingController(text: widget.state.truck?['model'] as String? ?? '');
  late int _capacity = (widget.state.truck?['capacity_cars'] as num?)?.toInt() ?? 8;
  late String? _body = widget.state.truck?['body_type_id'] as String?;
  late final _payload = TextEditingController(text: _n(widget.state.truck?['payload_t']));
  late final _volume = TextEditingController(text: _n(widget.state.truck?['volume_m3']));
  late final _pallets = TextEditingController(text: _n(widget.state.truck?['pallets']));
  late int _containerFt = (widget.state.truck?['container_ft'] as num?)?.toInt() ?? 40;

  static String _n(dynamic v) => v == null ? '' : fmtNum(asNum(v), 'en').replaceAll(',', '');
  static num? _parse(String v) => num.tryParse(v.replaceAll(' ', '').replaceAll(',', '.'));

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final bodies = (ref.watch(bodyTypesProvider).value ?? const <Json>[]).where((b) => b['active'] == true).toList();
    final body = bodies.where((b) => b['id'] == _body).firstOrNull;
    final units = ((body?['units'] as List?) ?? const []).cast<String>();
    String? req(String? v) => (_parse(v ?? '') ?? 0) <= 0 ? l.required : null;
    Widget numField(TextEditingController c, String label) => Padding(
          padding: const EdgeInsets.only(top: 10),
          child: TextFormField(
            controller: c,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: label),
            validator: req,
          ),
        );
    return SectionCard(
      title: l.stepTruck,
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // 1) body type first: it decides the capacity fields and the documents (BR-38)
          Text(l.bodyFirstHint, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: _body,
            decoration: InputDecoration(labelText: l.bodyType),
            items: [
              for (final b in bodies)
                DropdownMenuItem(value: b['id'] as String, child: Text(locName(b['name'], context.lang))),
            ],
            onChanged: (v) => setState(() => _body = v),
            validator: (v) => v == null ? l.required : null,
          ),
          if (units.contains('car')) ...[
            const SizedBox(height: 10),
            DropdownButtonFormField<int>(
              initialValue: _capacity,
              decoration: InputDecoration(labelText: l.capacity),
              items: [for (var i = 1; i <= 12; i++) DropdownMenuItem(value: i, child: Text('$i'))],
              onChanged: (v) => setState(() => _capacity = v ?? 8),
            ),
          ],
          if (units.contains('t')) numField(_payload, l.payloadT),
          if (units.contains('m3')) numField(_volume, l.volumeM3),
          if (units.contains('pallet')) numField(_pallets, l.palletsCount),
          if (body?['code'] == 'container') ...[
            const SizedBox(height: 10),
            DropdownButtonFormField<int>(
              initialValue: _containerFt,
              decoration: InputDecoration(labelText: l.containerFt),
              items: const [DropdownMenuItem(value: 20, child: Text("20'")), DropdownMenuItem(value: 40, child: Text("40'"))],
              onChanged: (v) => setState(() => _containerFt = v ?? 40),
            ),
          ],
          const SizedBox(height: 10),
          TextFormField(
            controller: _tractor,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(labelText: l.tractorPlate),
            validator: (v) => (v ?? '').trim().isEmpty ? l.required : null,
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _trailer,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(labelText: l.trailerPlate),
            validator: (v) => (v ?? '').trim().isEmpty ? l.required : null,
          ),
          const SizedBox(height: 10),
          TextFormField(controller: _model, decoration: InputDecoration(labelText: l.truckModel)),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton(
              onPressed: () async {
                if (!_form.currentState!.validate()) return;
                final ok = await runAction(context, () async {
                  await rpc('driver_save_truck', {
                    'p_tractor_plate': _tractor.text,
                    'p_trailer_plate': _trailer.text,
                    'p_model': _model.text,
                    'p_capacity': units.contains('car') ? _capacity : null,
                    'p_body_type': _body,
                    'p_payload_t': units.contains('t') ? _parse(_payload.text) : null,
                    'p_volume_m3': units.contains('m3') ? _parse(_volume.text) : null,
                    'p_pallets': units.contains('pallet') ? _parse(_pallets.text)?.toInt() : null,
                    'p_container_ft': body?['code'] == 'container' ? _containerFt : null,
                  });
                }, success: l.saved);
                if (ok) ref.invalidate(driverStateProvider);
              },
              child: Text(l.save),
            ),
          ),
        ]),
      ),
    );
  }
}

class _DocTile extends ConsumerWidget {
  const _DocTile({required this.type, required this.doc});
  final Json type;
  final Json? doc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final status = doc?['status'] as String?;
    final color = statusColor(status ?? 'missing');
    return Container(
      margin: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        color: Kvin.surfaceHigh,
        borderRadius: BorderRadius.circular(Kvin.radius),
        border: Border.all(color: status == 'rejected' ? Kvin.danger.withValues(alpha: 0.5) : Kvin.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: RowTile(
        leading: Monogram('',
            color: color,
            icon: switch (status) {
              'approved' => Icons.verified_outlined,
              'pending' => Icons.hourglass_top,
              'rejected' => Icons.error_outline,
              _ => Icons.upload_file,
            }),
        title: Text(locName(type['name'], context.lang)),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (type['required'] != true) Text(l.optionalDoc),
          const SizedBox(height: 6),
          StatusChip(docStatusLabel(l, status), color),
          if (doc?['expires_at'] != null) Text('${l.expiresAt}: ${fmtDate(parseTs(doc!['expires_at']), context.lang)}'),
          if (status == 'rejected' && doc?['reject_reason'] != null)
            Text(l.rejectReasonText(doc!['reject_reason'] as String),
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ]),
        trailing: Icon(status == null || status == 'rejected' ? Icons.chevron_right : Icons.edit_outlined,
            color: Kvin.textMuted),
        onTap: () async {
          final saved = await showModalBottomSheet<bool>(
            context: context,
            isScrollControlled: true,
            builder: (_) => _DocUploadSheet(type: type, doc: doc),
          );
          if (saved == true) ref.invalidate(driverStateProvider);
        },
      ),
    );
  }
}

class _DocUploadSheet extends StatefulWidget {
  const _DocUploadSheet({required this.type, this.doc});
  final Json type;
  final Json? doc;

  @override
  State<_DocUploadSheet> createState() => _DocUploadSheetState();
}

class _DocUploadSheetState extends State<_DocUploadSheet> {
  final _files = <LocalFile>[];
  DateTime? _expires;
  bool _busy = false;

  int get _pages => (widget.type['pages'] as num?)?.toInt() ?? 1;
  bool get _hasExpiry => widget.type['has_expiry'] == true;

  Future<void> _camera() async {
    final x = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 75, maxWidth: 2200);
    if (x != null) {
      final bytes = await x.readAsBytes();
      setState(() => _files.add(LocalFile(x.name, bytes)));
    }
  }

  Future<void> _gallery() async {
    final picked = await pickFiles();
    setState(() => _files.addAll(picked.take(10 - _files.length)));
  }

  Future<void> _submit() async {
    final l = context.l;
    if (_files.isEmpty || (_hasExpiry && _expires == null)) {
      showSnack(context, l.errValidation, error: true);
      return;
    }
    setState(() => _busy = true);
    final uid = sb.auth.currentUser!.id;
    final ok = await runAction(context, () async {
      final paths = <String>[];
      for (final f in _files) {
        paths.add(await uploadBytes('driver-docs', '$uid/${widget.type['id']}/${newId()}.${extOf(f.name)}', f.bytes));
      }
      await rpc('driver_submit_document', {
        'p_type_id': widget.type['id'],
        'p_files': paths,
        'p_expires_at': _expires?.toIso8601String().substring(0, 10),
      });
    });
    if (mounted) {
      setState(() => _busy = false);
      if (ok) Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(locName(widget.type['name'], context.lang), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(l.docPages('$_pages')),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (var i = 0; i < _files.length; i++)
            Stack(children: [
              Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(border: Border.all(), borderRadius: BorderRadius.circular(8)),
                child: extOf(_files[i].name) == 'pdf'
                    ? const Icon(Icons.picture_as_pdf, size: 40)
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.memory(_files[i].bytes, fit: BoxFit.cover)),
              ),
              PositionedDirectional(
                end: 0,
                top: 0,
                child: IconButton.filledTonal(
                  iconSize: 16,
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _files.removeAt(i)),
                ),
              ),
            ]),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          if (!kIsWeb)
            Expanded(
              child: OutlinedButton.icon(onPressed: _camera, icon: const Icon(Icons.photo_camera), label: Text(l.takePhoto)),
            ),
          if (!kIsWeb) const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(onPressed: _gallery, icon: const Icon(Icons.photo_library), label: Text(l.fromGallery)),
          ),
        ]),
        if (_hasExpiry) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.event),
            label: Text('${l.expiresAt}: ${_expires == null ? '—' : fmtDate(_expires, context.lang)}'),
            onPressed: () async {
              final d = await showDatePicker(
                context: context,
                firstDate: DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 365 * 20)),
                initialDate: DateTime.now().add(const Duration(days: 365)),
              );
              if (d != null) setState(() => _expires = d);
            },
          ),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(l.submit),
        ),
      ]),
    );
  }
}


/// Where the driver is in registration: three steps + verification status.
class _OnboardingHeader extends StatelessWidget {
  const _OnboardingHeader({required this.state});
  final DriverState state;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final s = state;
    final docTypes = s.types
        .where((t) => t['required'] == true && docAppliesTo(t, s.truck?['body_type_id'] as String?))
        .toList();
    final uploaded = docTypes.where((t) {
      final st = s.docFor(t['id'] as String)?['status'];
      return st == 'pending' || st == 'approved';
    }).length;
    final steps = [
      (l.stepProfile, s.termsAccepted),
      (l.stepTruck, s.truck != null),
      (l.stepDocuments, docTypes.isNotEmpty && uploaded == docTypes.length),
    ];
    return SectionCard(
      highlight: s.verification != 'verified',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Overline(l.verificationStatus)),
          StatusChip(verificationLabel(l, s.verification), statusColor(s.verification)),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          for (var i = 0; i < steps.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: _Step(no: i + 1, label: steps[i].$1, done: steps[i].$2)),
          ],
        ]),
        if (docTypes.isNotEmpty) ...[
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: uploaded / docTypes.length),
              duration: Kvin.medium,
              curve: Kvin.easeOut,
              builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: 4, backgroundColor: Kvin.hairline),
            ),
          ),
          const SizedBox(height: 6),
          Text('${l.stepDocuments}: $uploaded / ${docTypes.length}',
              style: const TextStyle(color: Kvin.textMuted, fontSize: 12, fontFeatures: Kvin.tabular)),
        ],
      ]),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.no, required this.label, required this.done});
  final int no;
  final String label;
  final bool done;

  @override
  Widget build(BuildContext context) => Column(children: [
        AnimatedContainer(
          duration: Kvin.medium,
          curve: Kvin.easeOut,
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: done ? Kvin.gold : Colors.transparent,
            border: Border.all(color: done ? Kvin.gold : Kvin.hairlineStrong, width: 1.5),
          ),
          child: done
              ? const Icon(Icons.check, size: 16, color: Kvin.onGold)
              : Text('$no', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Kvin.textMuted)),
        ),
        const SizedBox(height: 6),
        Text(label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: done ? Kvin.text : Kvin.textMuted, fontWeight: FontWeight.w700)),
      ]);
}
