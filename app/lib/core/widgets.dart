import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/gen/app_localizations.dart';
import 'config.dart';
import 'errors.dart';
import 'session.dart';
import 'storage.dart';
import 'theme.dart';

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
            const Icon(Icons.cloud_off, size: 40, color: Kvin.textMuted),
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
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Kvin.surface,
                border: Border.all(color: Kvin.hairline),
              ),
              child: Icon(icon, size: 30, color: Kvin.gold),
            ),
            const SizedBox(height: 16),
            Text(text,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: secondaryText(context))),
          ]),
        ),
      );
}

/// Status pill: tinted fill, coloured dot, label in the status tone.
/// Colour means "look here" — use it for one state per row, not decoration.
class StatusChip extends StatelessWidget {
  const StatusChip(this.label, this.color, {super.key, this.dot = true});
  final String label;
  final Color color;
  final bool dot;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsetsDirectional.fromSTEB(8, 4, 10, 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(Kvin.radiusS),
          border: Border.all(color: color.withValues(alpha: 0.28)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (dot) ...[
            Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: color, fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.2, height: 1.2)),
          ),
        ]),
      );
}

/// Quiet key–value fact for cards (rate, deposit, plan): no colour, number first.
class Fact extends StatelessWidget {
  const Fact(this.label, this.value, {super.key});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Text.rich(
        TextSpan(children: [
          TextSpan(text: '$label ', style: TextStyle(color: secondaryText(context))),
          TextSpan(
            text: value,
            style: const TextStyle(color: Kvin.text, fontWeight: FontWeight.w700, fontFeatures: Kvin.tabular),
          ),
        ]),
        style: Theme.of(context).textTheme.bodyMedium,
      );
}

/// Vehicle plate rendered like a plate: silver frame, wide tracking, tabular.
class PlateBadge extends StatelessWidget {
  const PlateBadge(this.plate, {super.key});
  final String plate;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: Kvin.surfaceHighest,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Kvin.silver.withValues(alpha: 0.35)),
        ),
        child: Text(
          plate.toUpperCase(),
          textDirection: TextDirection.ltr,
          style: const TextStyle(
            color: Kvin.silver,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
            fontFeatures: Kvin.tabular,
          ),
        ),
      );
}

/// Delivery progress of an order: delivered (green) · moving (blue, G-1: someone is on it) · rest.
class DeliveryBar extends StatelessWidget {
  const DeliveryBar({super.key, required this.closed, required this.moving, required this.total});
  final int closed;
  final int moving;
  final int total;

  @override
  Widget build(BuildContext context) {
    if (total <= 0) return const SizedBox.shrink();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: SizedBox(
        height: 6,
        child: LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth;
          final dc = w * closed.clamp(0, total) / total;
          final dm = w * moving.clamp(0, total - closed.clamp(0, total)) / total;
          Widget seg(double width, Color color) => AnimatedContainer(
                duration: reduce ? Duration.zero : Kvin.medium,
                curve: Kvin.easeOut,
                width: width,
                color: color,
              );
          return Container(
            color: Kvin.surfaceHighest,
            child: Row(children: [seg(dc, Kvin.success), seg(dm, Kvin.info)]),
          );
        }),
      ),
    );
  }
}

/// The round KVIN badge.
class KvinLogo extends StatelessWidget {
  const KvinLogo({super.key, this.size = 40});
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
        size > 120 ? 'assets/brand/kvin_logo.png' : 'assets/brand/kvin_logo_256.png',
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
        semanticLabel: 'KVIN',
      );
}

/// Press feedback for custom tappable surfaces (emil-design-eng: scale 0.97 on
/// press, 160 ms strong ease-out; responds on pointer-down, not on release).
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.scale = 0.97});
  final Widget child;
  final VoidCallback? onTap;
  final double scale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (widget.onTap != null && v != _down) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down && !reduce ? widget.scale : 1,
        duration: Kvin.fast,
        curve: Kvin.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Section title above a group, in sentence case ("Груз", "Хронология"), G-7: capitals and wide
/// tracking read as shouting and are hard to scan in Cyrillic and impossible in Persian.
class Overline extends StatelessWidget {
  const Overline(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: Theme.of(context)
            .textTheme
            .titleSmall
            ?.copyWith(color: secondaryText(context), fontWeight: FontWeight.w600, letterSpacing: 0, height: 1.25),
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
            width: 140,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: Text(label, style: TextStyle(color: secondaryText(context))),
            ),
          ),
          Expanded(
            child: child == null
                ? SelectableText(value, style: const TextStyle(fontWeight: FontWeight.w600, fontFeatures: Kvin.tabular))
                : Align(alignment: AlignmentDirectional.centerStart, child: child),
          ),
          ?trailing,
        ]),
      );
}

class SectionCard extends StatelessWidget {
  const SectionCard({super.key, this.title, required this.child, this.actions, this.highlight = false});
  final String? title;
  final Widget child;
  final List<Widget>? actions;

  /// Gold hairline for the card that holds the next thing the user must do.
  final bool highlight;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
        decoration: BoxDecoration(
          color: Kvin.surface,
          borderRadius: BorderRadius.circular(Kvin.radiusL),
          border: Border.all(color: highlight ? Kvin.gold.withValues(alpha: 0.55) : Kvin.hairline),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (title != null || actions != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(children: [
                  if (title != null) Expanded(child: Overline(title!)),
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

/// KVIN list row for staff tables: hairline rows, hover lifts the row and
/// shows a gold edge (desktop affordance), press nudges it. Drop-in for the
/// subset of ListTile we use.
class RowTile extends StatefulWidget {
  const RowTile({super.key, this.leading, this.title, this.subtitle, this.trailing, this.onTap, this.onLongPress, this.dense = false});
  final Widget? leading, title, subtitle, trailing;
  final VoidCallback? onTap, onLongPress;
  final bool dense;

  @override
  State<RowTile> createState() => _RowTileState();
}

class _RowTileState extends State<RowTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final active = _hover && widget.onTap != null;
    final row = AnimatedContainer(
      duration: Kvin.fast,
      curve: Kvin.easeOut,
      color: active ? Kvin.surfaceHigh : Colors.transparent,
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AnimatedContainer(duration: Kvin.fast, curve: Kvin.easeOut, width: 2, color: active ? Kvin.gold : Colors.transparent),
          Expanded(
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(14, widget.dense ? 8 : 12, 16, widget.dense ? 8 : 12),
              child: Row(children: [
                if (widget.leading != null) ...[widget.leading!, const SizedBox(width: 14)],
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    if (widget.title != null)
                      DefaultTextStyle.merge(
                          style: t.titleSmall?.copyWith(color: Kvin.text, fontWeight: FontWeight.w700), child: widget.title!),
                    if (widget.subtitle != null) ...[
                      const SizedBox(height: 3),
                      DefaultTextStyle.merge(
                          style: t.bodySmall?.copyWith(color: secondaryText(context), fontFeatures: Kvin.tabular, height: 1.35),
                          child: widget.subtitle!),
                    ],
                  ]),
                ),
                if (widget.trailing != null) ...[const SizedBox(width: 12), widget.trailing!],
              ]),
            ),
          ),
        ]),
      ),
    );
    if (widget.onTap == null) return row;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Pressable(onTap: widget.onTap, scale: 0.99, child: GestureDetector(
          behavior: HitTestBehavior.opaque, onTap: widget.onTap, onLongPress: widget.onLongPress, child: row)),
    );
  }
}

/// Rounded-square initials/number mark used as a list leading (instead of stock CircleAvatar).
class Monogram extends StatelessWidget {
  const Monogram(this.text, {super.key, this.color = Kvin.silver, this.icon});
  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Kvin.surfaceHighest,
          borderRadius: BorderRadius.circular(Kvin.radius),
          border: Border.all(color: Kvin.hairlineStrong),
        ),
        child: icon != null
            ? Icon(icon, size: 20, color: color)
            : Text(text,
                maxLines: 1,
                style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 13, fontFeatures: Kvin.tabular)),
      );
}

/// "ТОО «Демо Импорт»" → "ДИ", "Ким Виктор" → "КВ".
String initials(String? name) {
  final words = (name ?? '')
      .replaceAll(RegExp(r'^(ТОО|ИП|АО|LLP|LLC)\s+', caseSensitive: false), '')
      .replaceAll(RegExp(r'[«»"()]'), ' ')
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  if (words.isEmpty) return '?';
  return words.take(2).map((w) => w.characters.first.toUpperCase()).join();
}

/// Sticky primary action at the bottom of a screen (thumb zone), one per screen.
class BottomActionBar extends StatelessWidget {
  const BottomActionBar(
      {super.key,
      required this.label,
      required this.onPressed,
      this.busy = false,
      this.icon = Icons.arrow_forward_rounded,
      this.tonal = false,
      this.caption});
  final String label;
  final bool busy, tonal;
  final IconData icon;
  final VoidCallback? onPressed;

  /// One line above the button: what comes after this step (V-2).
  final String? caption;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          color: Kvin.black,
          border: Border(top: BorderSide(color: Kvin.hairline)),
        ),
        child: SafeArea(
          minimum: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (caption != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(children: [
                  Icon(Icons.flag_outlined, size: 18, color: secondaryText(context)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(caption!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: secondaryText(context))),
                  ),
                ]),
              ),
            Pressable(
            onTap: busy ? null : onPressed,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: tonal ? Kvin.surfaceHighest : null,
                foregroundColor: tonal ? Kvin.goldLight : null,
                minimumSize: const Size.fromHeight(58),
                textStyle: Theme.of(context).textTheme.titleMedium,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Kvin.radiusL)),
              ),
              onPressed: busy ? null : onPressed,
              child: AnimatedSwitcher(
                duration: Kvin.fast,
                child: busy
                    ? const SizedBox(
                        key: ValueKey('busy'),
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: Kvin.textSecondary),
                      )
                    : Row(key: ValueKey(label), mainAxisSize: MainAxisSize.min, children: [
                        Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
                        const SizedBox(width: 10),
                        Icon(icon, size: 22),
                      ]),
              ),
            ),
          ),
          ]),
        ),
      );
}

/// Big tabular money figure with a muted label; gold when it is the driver's income.
class MoneyFact extends StatelessWidget {
  const MoneyFact({super.key, required this.label, required this.value, this.accent = false});
  final String label;
  final String value;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: t.labelMedium?.copyWith(color: mutedText(context))),
      const SizedBox(height: 2),
      Text(value,
          style: t.titleLarge?.copyWith(
            color: accent ? Kvin.goldLight : Kvin.text,
            fontFeatures: Kvin.tabular,
          )),
    ]);
  }
}

/// Press-and-hold confirmation (V-3) instead of an "Are you sure?" dialog: the fill grows from
/// the start edge while the finger is down (linear: the user is deciding) and snaps back fast on
/// release (ease-out: the system responds). A short tap only shows [hint]. Screen readers get a
/// long-press action with the same label.
class HoldToConfirmButton extends StatefulWidget {
  const HoldToConfirmButton({
    super.key,
    required this.label,
    required this.hint,
    required this.onConfirmed,
    this.icon = Icons.touch_app_outlined,
    this.duration = const Duration(milliseconds: 1000),
  });
  final String label, hint;
  final IconData icon;
  final Duration duration;
  final Future<void> Function() onConfirmed;

  @override
  State<HoldToConfirmButton> createState() => _HoldToConfirmButtonState();
}

class _HoldToConfirmButtonState extends State<HoldToConfirmButton> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: widget.duration, reverseDuration: Kvin.medium)
    ..addStatusListener(_onStatus);
  DateTime? _downAt;
  bool _busy = false;
  bool _showHint = false;
  Timer? _hintTimer;

  void _onStatus(AnimationStatus s) {
    if (s == AnimationStatus.completed && !_busy) _confirm();
  }

  Future<void> _confirm() async {
    HapticFeedback.heavyImpact();
    setState(() => _busy = true);
    try {
      await widget.onConfirmed();
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _c.value = 0;
      }
    }
  }

  void _down() {
    if (_busy) return;
    _downAt = DateTime.now();
    HapticFeedback.selectionClick();
    _c.forward();
  }

  void _up() {
    if (_busy || _c.isCompleted) return;
    final short = _downAt != null && DateTime.now().difference(_downAt!) < const Duration(milliseconds: 350);
    _c.reverse();
    if (short) {
      _hintTimer?.cancel();
      setState(() => _showHint = true);
      _hintTimer = Timer(const Duration(seconds: 2), () {
        if (mounted) setState(() => _showHint = false);
      });
    }
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      label: widget.label,
      hint: widget.hint,
      onLongPress: _busy ? null : _confirm,
      excludeSemantics: true,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AnimatedSize(
          duration: Kvin.fast,
          curve: Kvin.easeOut,
          child: _showHint
              ? Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(widget.hint,
                      textAlign: TextAlign.center, style: t.bodyMedium?.copyWith(color: Kvin.goldLight)),
                )
              : const SizedBox(width: double.infinity),
        ),
        Listener(
          onPointerDown: (_) => _down(),
          onPointerUp: (_) => _up(),
          onPointerCancel: (_) => _up(),
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => Transform.scale(
              scale: _c.value > 0 && !_c.isCompleted ? 0.98 : 1,
              child: Container(
                height: 58,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Kvin.goldDeep,
                  borderRadius: BorderRadius.circular(Kvin.radiusL),
                ),
                child: Stack(fit: StackFit.expand, children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FractionallySizedBox(widthFactor: _busy ? 1 : _c.value, child: const ColoredBox(color: Kvin.gold)),
                  ),
                  Center(
                    child: _busy
                        ? const SizedBox(
                            width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Kvin.onGold))
                        : Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(widget.icon, size: 22, color: Kvin.onGold),
                            const SizedBox(width: 10),
                            Flexible(
                              child: Text(widget.label,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.titleMedium?.copyWith(color: Kvin.onGold)),
                            ),
                          ]),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Keeps a column of cards readable on wide screens (K-6): centred, at most [maxWidth] wide.
class MaxWidth extends StatelessWidget {
  const MaxWidth({super.key, required this.child, this.maxWidth = 760});
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child),
      );
}
