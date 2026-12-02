import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/gen/app_localizations.dart';
import 'config.dart';
import 'errors.dart';
import 'session.dart';
import 'storage.dart';

extension L10nX on BuildContext {
  L get l => L.of(this);
  String get lang => Localizations.localeOf(this).languageCode;

  /// Route arrow that points the right way in RTL (Persian) layouts.
  String get arrow => Directionality.of(this) == TextDirection.rtl ? '←' : '→';
}

void showSnack(BuildContext context, String text, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(text),
    backgroundColor: error ? Theme.of(context).colorScheme.error : null,
  ));
}

/// Runs an action with error handling and an optional success message.
Future<bool> runAction(BuildContext context, Future<void> Function() action, {String? success}) async {
  try {
    await action();
    if (success != null && context.mounted) showSnack(context, success);
    return true;
  } catch (e) {
    if (context.mounted) showSnack(context, errorText(context.l, e), error: true);
    return false;
  }
}

Future<bool> confirmDialog(BuildContext context, String title, {String? text, String? okLabel, bool danger = false}) async {
  final l = context.l;
  final res = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: text == null ? null : Text(text),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: Theme.of(c).colorScheme.error) : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(okLabel ?? l.confirm),
        ),
      ],
    ),
  );
  return res ?? false;
}

/// Asks for a line of text (reason, comment...). Returns null if cancelled.
Future<String?> promptText(BuildContext context, String title,
    {String? hint, String? initial, bool required = true, int maxLines = 3, TextInputType? keyboard}) async {
  final l = context.l;
  final ctrl = TextEditingController(text: initial);
  final formKey = GlobalKey<FormState>();
  final res = await showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Form(
        key: formKey,
        child: TextFormField(
          controller: ctrl,
          autofocus: true,
          maxLines: maxLines,
          minLines: 1,
          keyboardType: keyboard,
          decoration: InputDecoration(hintText: hint),
          validator: (v) => required && (v == null || v.trim().isEmpty) ? l.required : null,
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: Text(l.cancel)),
        FilledButton(
          onPressed: () {
            if (formKey.currentState!.validate()) Navigator.pop(c, ctrl.text.trim());
          },
          child: Text(l.confirm),
        ),
      ],
    ),
  );
  return res;
}

class AsyncBody<T> extends StatelessWidget {
  const AsyncBody({super.key, required this.value, required this.data, this.onRetry});
  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    if (value.hasValue) return data(value.value as T);
    if (value.hasError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off, size: 48),
            const SizedBox(height: 12),
            Text(errorText(context.l, value.error!), textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              OutlinedButton(onPressed: onRetry, child: Text(context.l.retry)),
            ],
          ]),
        ),
      );
    }
    return const Center(child: CircularProgressIndicator());
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.text, {super.key, this.icon = Icons.inbox_outlined});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 48, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
          ]),
        ),
      );
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.label, this.color, {super.key});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        child: Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
      );
}

class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key, this.trailing, this.child});
  final String label;
  final String value;
  final Widget? trailing;

  /// Shown instead of [value] (e.g. a status chip).
  final Widget? child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 150,
            child: Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
          Expanded(
            child: child == null
                ? SelectableText(value)
                : Align(alignment: AlignmentDirectional.centerStart, child: child),
          ),
          ?trailing,
        ]),
      );
}

class SectionCard extends StatelessWidget {
  const SectionCard({super.key, this.title, required this.child, this.actions});
  final String? title;
  final Widget child;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (title != null || actions != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(children: [
                  if (title != null) Expanded(child: Text(title!, style: Theme.of(context).textTheme.titleMedium)),
                  ...?actions,
                ]),
              ),
            child,
          ]),
        ),
      );
}

/// Live countdown text ("12:34") until [until].
class Countdown extends StatefulWidget {
  const Countdown({super.key, required this.until, required this.builder, this.onDone});
  final DateTime until;
  final Widget Function(BuildContext, Duration left) builder;
  final VoidCallback? onDone;

  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      if (widget.until.isBefore(DateTime.now())) {
        _t?.cancel();
        widget.onDone?.call();
      }
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, widget.until.difference(DateTime.now()));
}

Future<void> openUrl(String url) async {
  await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
}

Future<void> callPhone(String digits) async {
  await launchUrl(Uri.parse('tel:+${digits.replaceAll(RegExp(r'\D'), '')}'));
}

/// Opens a private file (signed URL) in the browser / system viewer.
Future<void> openStorageFile(BuildContext context, String bucket, String path) async {
  await runAction(context, () async => openUrl(await signedUrl(bucket, path)));
}

/// Thumbnail of a private image; falls back to a file icon for PDFs.
class StorageThumb extends StatelessWidget {
  const StorageThumb(this.bucket, this.path, {super.key, this.size = 96});
  final String bucket;
  final String path;
  final double size;

  @override
  Widget build(BuildContext context) {
    final isImage = ['jpg', 'jpeg', 'png', 'webp'].contains(extOf(path));
    return InkWell(
      onTap: () => openStorageFile(context, bucket, path),
      child: SizedBox(
        width: size,
        height: size,
        child: isImage
            ? FutureBuilder<String>(
                future: signedUrl(bucket, path),
                builder: (c, s) => s.hasData
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(s.data!, fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const Icon(Icons.broken_image)),
                      )
                    : const Center(child: CircularProgressIndicator(strokeWidth: 2)),
              )
            : Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.picture_as_pdf, size: 40),
              ),
      ),
    );
  }
}

class LanguageButton extends ConsumerWidget {
  const LanguageButton({super.key});

  static const names = {'ru': 'Русский', 'kk': 'Қазақша', 'en': 'English', 'fa': 'فارسی'};

  @override
  Widget build(BuildContext context, WidgetRef ref) => PopupMenuButton<String>(
        tooltip: context.l.language,
        icon: const Icon(Icons.translate),
        onSelected: (v) => ref.read(localeProvider.notifier).set(v),
        itemBuilder: (_) => [
          for (final code in Config.languages) PopupMenuItem(value: code, child: Text(names[code]!)),
        ],
      );
}

class NotificationsButton extends ConsumerWidget {
  const NotificationsButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadCountProvider);
    return IconButton(
      tooltip: context.l.notifications,
      onPressed: () => context.push('/notifications'),
      icon: Badge(isLabelVisible: unread > 0, label: Text('$unread'), child: const Icon(Icons.notifications_outlined)),
    );
  }
}

/// Standard app bar actions for every role.
List<Widget> commonActions() => const [NotificationsButton(), LanguageButton()];
