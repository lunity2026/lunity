import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

// =====================================================================
// Buttons and inputs
// =====================================================================
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.label, required this.onPressed, this.loading = false, this.icon});
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: loading ? null : onPressed,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: loading
              ? SizedBox(
                  key: const ValueKey('loading'),
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.4, color: context.cs.onPrimary),
                )
              : Row(
                  key: const ValueKey('label'),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 8)],
                    Flexible(child: Text(label, textAlign: TextAlign.center)),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Text field with a persistent label above it (design rule: never placeholder-only).
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.helper,
    this.obscure = false,
    this.keyboardType,
    this.validator,
    this.suffix,
    this.textInputAction,
    this.onChanged,
    this.maxLength,
    this.maxLines = 1,
    this.autofillHints,
    this.enabled = true,
    this.inputFormatters,
    this.helperStyle,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint, helper;
  final List<TextInputFormatter>? inputFormatters;
  final TextStyle? helperStyle;
  final bool obscure;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final Widget? suffix;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final int? maxLength;
  final int maxLines;
  final Iterable<String>? autofillHints;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.tt.labelMedium),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          obscureText: obscure,
          keyboardType: keyboardType,
          validator: validator,
          textInputAction: textInputAction,
          onChanged: onChanged,
          maxLength: maxLength,
          maxLines: obscure ? 1 : maxLines,
          autofillHints: autofillHints,
          enabled: enabled,
          inputFormatters: inputFormatters,
          decoration: InputDecoration(
            hintText: hint,
            helperText: helper,
            helperStyle: helperStyle,
            helperMaxLines: 2,
            suffixIcon: suffix,
            counterText: '',
          ),
        ),
      ],
    );
  }
}

/// White pill search box with a soft shadow, used at the top of list screens.
class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.hint,
    this.onChanged,
    this.controller,
    this.onSubmitted,
    this.autofocus = false,
    this.onTap,
    this.onFilter,
  });
  final String hint;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextEditingController? controller;
  final bool autofocus;

  /// When set, the field is read-only and opens something else (e.g. the search page).
  final VoidCallback? onTap;

  /// Shows a filter button at the right end.
  final VoidCallback? onFilter;

  @override
  Widget build(BuildContext context) {
    final none = OutlineInputBorder(
      borderRadius: BorderRadius.circular(100),
      borderSide: BorderSide.none,
    );
    return Container(
      decoration: BoxDecoration(
        color: context.cs.surface,
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: context.line),
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        autofocus: autofocus,
        readOnly: onTap != null,
        onTap: onTap,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: hint,
          filled: true,
          fillColor: context.cs.surface,
          border: none,
          enabledBorder: none,
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(100),
            borderSide: BorderSide(color: context.cs.primary, width: 1.4),
          ),
          prefixIcon: Icon(LucideIcons.search, size: 18, color: context.muted),
          suffixIcon: onFilter == null
              ? null
              : IconButton(
                  tooltip: 'Filters',
                  onPressed: onFilter,
                  icon: Icon(LucideIcons.slidersHorizontal, size: 18, color: context.cs.primary),
                ),
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
        ),
      ),
    );
  }
}

// =====================================================================
// Avatars, chips, cards
// =====================================================================
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({super.key, required this.name, this.size = 40, this.imageUrl, this.online = false, this.square = false});
  final String name;
  final double size;
  final String? imageUrl;
  final bool online;

  /// Rounded square instead of a circle (profile header, home greeting).
  final bool square;

  // Teal-family tones so every person gets a consistent, on-brand colour.
  static const _tones = [
    [Color(0xFF0F4F46), Color(0xFF2A8C7D)],
    [Color(0xFF176F63), Color(0xFF3FA796)],
    [Color(0xFF1C5F70), Color(0xFF3C93A6)],
    [Color(0xFF2B6B4F), Color(0xFF52A37C)],
    [Color(0xFF125B5B), Color(0xFF34A0A0)],
  ];

  @override
  Widget build(BuildContext context) {
    final tone = _tones[name.codeUnits.fold<int>(0, (a, b) => a + b) % _tones.length];
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: square ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: square ? BorderRadius.circular(size * 0.3) : null,
        gradient: LinearGradient(colors: tone, begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      child: Text(
        initials(name),
        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: size * 0.36, letterSpacing: 0.3),
      ),
    );
    final hasImage = imageUrl != null && imageUrl!.isNotEmpty;
    final image = hasImage
        ? Image.network(
            imageUrl!,
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => fallback,
          )
        : null;
    final avatar = image == null
        ? fallback
        : square
            ? ClipRRect(borderRadius: BorderRadius.circular(size * 0.3), child: image)
            : ClipOval(child: image);
    if (!online) return avatar;
    final dot = size * 0.28;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        avatar,
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            width: dot,
            height: dot,
            decoration: BoxDecoration(
              color: AppColors.success,
              shape: BoxShape.circle,
              border: Border.all(color: context.cs.surface, width: 2),
            ),
          ),
        ),
      ],
    );
  }
}

class TagChip extends StatelessWidget {
  const TagChip(this.label, {super.key, this.selected = false, this.onTap, this.icon});
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    // Selected chips are dark ink (teal in dark mode), like the new design.
    final ink = context.isDark ? cs.primary : AppColors.text;
    final onInk = context.isDark ? cs.onPrimary : Colors.white;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(100),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? ink : cs.surface,
            borderRadius: BorderRadius.circular(100),
            border: Border.all(color: selected ? ink : cs.outline),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: selected ? onInk : cs.onSurface),
              const SizedBox(width: 5),
            ],
            Text(label,
                style: context.tt.labelLarge?.copyWith(
                    fontSize: 13.5,
                    color: selected ? onInk : cs.onSurface,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
          ]),
        ),
      ),
    );
  }
}

/// Horizontal row of filter chips that scrolls when it does not fit.
class ChipBar extends StatelessWidget {
  const ChipBar({super.key, required this.labels, required this.selected, required this.onSelected});
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: labels.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) => Center(
          child: TagChip(labels[i], selected: i == selected, onTap: () => onSelected(i)),
        ),
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.label, {super.key, this.color});
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.cs.primary;
    // Soft pastel tag: tinted background, darker text of the same colour.
    final text = context.isDark ? c : Color.lerp(c, Colors.black, 0.25)!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: c.withValues(alpha: context.isDark ? 0.2 : 0.13),
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(label, style: context.tt.labelMedium?.copyWith(color: text, fontSize: 11.5, fontWeight: FontWeight.w600)),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.actionLabel, this.onAction});
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 10),
      child: Row(
        children: [
          Expanded(child: Text(title, style: context.tt.titleLarge)),
          if (actionLabel != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                minimumSize: const Size(0, 32),
                textStyle: context.tt.labelMedium,
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(actionLabel!),
                const SizedBox(width: 2),
                const Icon(LucideIcons.chevronRight, size: 15),
              ]),
            ),
        ],
      ),
    );
  }
}

class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(16), this.color});
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: softCardDecoration(context, color: color),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
  }
}

/// White rounded surface with a hairline and a soft shadow (cards, search, tiles).
BoxDecoration softCardDecoration(BuildContext context, {Color? color, double radius = AppTheme.radiusLg}) => BoxDecoration(
      color: color ?? context.cs.surface,
      borderRadius: BorderRadius.circular(radius),
      border: context.isDark ? Border.all(color: context.line) : null,
      boxShadow: context.isDark ? null : AppColors.cardShadow,
    );

class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.size = 44});
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: context.cs.primaryContainer,
          borderRadius: BorderRadius.circular(size * 0.32),
        ),
        child: Icon(icon, color: context.cs.primary, size: size * 0.48),
      );
}

/// Card row: icon tile, title, subtitle, chevron.
class ResourceTile extends StatelessWidget {
  const ResourceTile({super.key, required this.icon, required this.title, this.subtitle, this.onTap, this.trailing, this.footer});
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          IconTile(icon),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: context.tt.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: context.tt.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
            ]),
          ),
          trailing ??
              (onTap == null
                  ? const SizedBox.shrink()
                  : Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(color: context.cs.primaryContainer.withValues(alpha: 0.6), shape: BoxShape.circle),
                      child: Icon(LucideIcons.chevronRight, size: 16, color: context.cs.primary),
                    )),
        ]),
        if (footer != null) ...[const SizedBox(height: 12), footer!],
      ]),
    );
  }
}

class UnreadBadge extends StatelessWidget {
  const UnreadBadge(this.count, {super.key});
  final int count;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    return Container(
      constraints: const BoxConstraints(minWidth: 20),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: context.cs.primary, borderRadius: BorderRadius.circular(100)),
      child: Text(
        count > 99 ? '99+' : '$count',
        textAlign: TextAlign.center,
        style: context.tt.labelSmall?.copyWith(color: context.cs.onPrimary, fontWeight: FontWeight.w700),
      ),
    );
  }
}

// =====================================================================
// Loading, empty and error states (Feedback & overlays sheet)
// =====================================================================

/// Pulsing grey blocks that keep the shape of the content while it loads.
class SkeletonList extends StatefulWidget {
  const SkeletonList({super.key, this.count = 3, this.height = 88});
  final int count;
  final double height;

  @override
  State<SkeletonList> createState() => _SkeletonListState();
}

class _SkeletonListState extends State<SkeletonList> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = context.cs.surfaceContainerHighest;
    return Semantics(
      label: 'Loading',
      child: FadeTransition(
        opacity: Tween(begin: 0.45, end: 1.0).animate(_c),
        child: Column(children: [
          for (var i = 0; i < widget.count; i++)
            Container(
              height: widget.height,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(color: base, borderRadius: BorderRadius.circular(AppTheme.radiusLg)),
            ),
        ]),
      ),
    );
  }
}

class LoadingBlock extends StatelessWidget {
  const LoadingBlock({super.key});
  @override
  Widget build(BuildContext context) => const SkeletonList(count: 2);
}

class MessageBlock extends StatelessWidget {
  const MessageBlock(this.message, {super.key, this.icon, this.onRetry, this.title, this.action});
  final String message;
  final String? title;
  final IconData? icon;
  final VoidCallback? onRetry;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
        decoration: BoxDecoration(
          color: context.cs.surface,
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          border: Border.all(color: context.line),
        ),
        child: Column(
          children: [
            if (icon != null) ...[
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: context.cs.primaryContainer,
                  shape: BoxShape.circle,
                  border: Border.all(color: context.cs.primaryContainer.withValues(alpha: 0.5), width: 8, strokeAlign: BorderSide.strokeAlignOutside),
                ),
                child: Icon(icon, color: context.cs.primary, size: 26),
              ),
              const SizedBox(height: 18),
            ],
            if (title != null) ...[
              Text(title!, style: context.tt.titleMedium?.copyWith(fontSize: 16), textAlign: TextAlign.center),
              const SizedBox(height: 6),
            ],
            Text(message, textAlign: TextAlign.center, style: context.tt.bodySmall?.copyWith(fontSize: 13)),
            if (onRetry != null) TextButton(onPressed: onRetry, child: const Text('Try again')),
            if (action != null) ...[const SizedBox(height: 8), action!],
          ],
        ),
      );
}

/// One place that turns an AsyncValue into skeleton / error / content.
class AsyncSection<T> extends StatelessWidget {
  const AsyncSection({super.key, required this.value, required this.builder, this.onRetry, this.skeletons = 2});
  final AsyncValue<T> value;
  final Widget Function(T data) builder;
  final VoidCallback? onRetry;
  final int skeletons;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: value.when(
        skipLoadingOnRefresh: true,
        skipLoadingOnReload: true,
        loading: () => SkeletonList(key: const ValueKey('loading'), count: skeletons),
        error: (e, _) => MessageBlock(friendlyError(e),
            key: const ValueKey('error'),
            title: "Couldn't load this",
            icon: LucideIcons.wifiOff,
            onRetry: onRetry),
        data: (d) => KeyedSubtree(key: const ValueKey('data'), child: builder(d)),
      ),
    );
  }
}

/// Fades and slides a list item in, staggered by [index].
class FadeSlideIn extends StatelessWidget {
  const FadeSlideIn({super.key, required this.index, required this.child});
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ms = 260 + (index.clamp(0, 8) * 60);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: ms),
      curve: Curves.easeOutCubic,
      builder: (_, v, c) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, (1 - v) * 16), child: c),
      ),
      child: child,
    );
  }
}

/// Spaced, animated column of cards.
class CardList extends StatelessWidget {
  const CardList({super.key, required this.children, this.gap = 12});
  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) => Column(children: [
        for (var i = 0; i < children.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: gap),
            child: FadeSlideIn(index: i, child: children[i]),
          ),
      ]);
}

// =====================================================================
// Snackbars and dialogs
// =====================================================================
String friendlyError(Object e) {
  final s = e.toString();
  try {
    final dynamic d = e;
    final m = d.message;
    if (m is String && m.isNotEmpty) return m;
  } catch (_) {}
  if (s.contains('SocketException') || s.contains('Failed host lookup') || s.contains('ClientException')) {
    return 'No internet connection. Check your network and try again.';
  }
  return s.replaceFirst('Exception: ', '');
}

void showError(BuildContext context, Object e) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(friendlyError(e)),
      backgroundColor: Theme.of(context).colorScheme.error,
    ));
}

void showSuccess(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Confirmation dialog (e.g. "Block Ethan?"). Returns true when confirmed.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error)
              : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return ok ?? false;
}

// =====================================================================
// Brand pieces: logo mark, branded auth layout, gradient hero header
// =====================================================================

/// The LUnity logo mark: a rounded tile with the graduation cap.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 44, this.onDark = false});
  final double size;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: onDark ? Colors.white : null,
        gradient: onDark ? null : AppColors.brandGradient,
        borderRadius: BorderRadius.circular(size * 0.3),
        boxShadow: [
          BoxShadow(
            color: (onDark ? Colors.black : AppColors.primary).withValues(alpha: 0.18),
            blurRadius: size * 0.35,
            offset: Offset(0, size * 0.12),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      // The real app logo (same image as the phone icon); the white version stays an icon.
      child: onDark
          ? Icon(LucideIcons.graduationCap, size: size * 0.52, color: AppColors.primary)
          : Image.asset(
              'assets/icon/app_icon.png',
              width: size,
              height: size,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
              errorBuilder: (_, __, ___) => Icon(LucideIcons.graduationCap, size: size * 0.52, color: Colors.white),
            ),
    );
  }
}

/// Logo mark plus the "LUnity / Leading University" wordmark.
class BrandLockup extends StatelessWidget {
  const BrandLockup({super.key, this.onDark = false, this.size = 40});
  final bool onDark;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fg = onDark ? Colors.white : context.cs.onSurface;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      BrandMark(size: size, onDark: onDark),
      const SizedBox(width: 12),
      Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text('LUnity',
            style: context.tt.titleLarge?.copyWith(color: fg, fontWeight: FontWeight.w800, letterSpacing: -0.4, height: 1.1)),
        Text('LEADING UNIVERSITY',
            style: context.tt.labelSmall?.copyWith(
              color: onDark ? Colors.white.withValues(alpha: 0.75) : context.muted,
              letterSpacing: 1.4,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            )),
      ]),
    ]);
  }
}

/// Soft decorative circles drawn on top of the brand gradient.
class _HeroDecor extends StatelessWidget {
  const _HeroDecor();

  @override
  Widget build(BuildContext context) {
    Widget ring(double s, double a) => Container(
          width: s,
          height: s,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withValues(alpha: a), width: 1.2),
          ),
        );
    return IgnorePointer(
      child: Stack(clipBehavior: Clip.hardEdge, children: [
        Positioned(right: -60, top: -50, child: ring(220, 0.10)),
        Positioned(right: -20, top: -10, child: ring(140, 0.12)),
        Positioned(left: -40, bottom: -70, child: ring(180, 0.07)),
        Positioned(
          right: 40,
          bottom: 30,
          child: Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
          ),
        ),
      ]),
    );
  }
}

/// Gradient brand header with rings, used at the top of hero screens.
class BrandHero extends StatelessWidget {
  const BrandHero({super.key, required this.child, this.padding, this.bottomRadius = 0});
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double bottomRadius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(bottomRadius)),
      child: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.brandGradient),
        child: Stack(children: [
          const Positioned.fill(child: _HeroDecor()),
          Padding(padding: padding ?? const EdgeInsets.all(AppTheme.pagePadding), child: child),
        ]),
      ),
    );
  }
}

/// Thin segmented progress used on the sign-up steps.
class StepBar extends StatelessWidget {
  const StepBar({super.key, required this.step, required this.total, this.onDark = false});
  final int step;
  final int total;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final on = onDark ? Colors.white : context.cs.primary;
    final off = onDark ? Colors.white.withValues(alpha: 0.25) : context.cs.primaryContainer;
    return Row(children: [
      for (var i = 1; i <= total; i++) ...[
        Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            height: 4,
            decoration: BoxDecoration(color: i <= step ? on : off, borderRadius: BorderRadius.circular(4)),
          ),
        ),
        if (i < total) const SizedBox(width: 6),
      ],
    ]);
  }
}

/// Layout for login, sign-up, role and verify: teal band with the logo at the top,
/// and the heading and form in a white card that overlaps the band.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.children,
    this.eyebrow,
    this.subtitle,
    this.step,
    this.totalSteps = 3,
    this.onBack,
  });

  final String title;
  final String? eyebrow;
  final String? subtitle;
  final int? step;
  final int totalSteps;
  final VoidCallback? onBack;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = context.tt;
    final cs = context.cs;
    final teal = context.isDark ? AppColors.primaryDark : AppColors.primary;
    return PageTone(
      teal: true,
      child: Scaffold(
        body: SingleChildScrollView(
          child: Stack(children: [
            // Teal band with soft circles.
            Container(
              height: 300 + MediaQuery.paddingOf(context).top,
              color: teal,
              child: Stack(children: [
                Positioned(
                  right: -60,
                  top: -70,
                  child: Container(
                    width: 220,
                    height: 220,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.primaryLight),
                  ),
                ),
                Positioned(
                  left: -50,
                  bottom: -90,
                  child: Container(
                    width: 180,
                    height: 180,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.primaryDark),
                  ),
                ),
              ]),
            ),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      SizedBox(
                        height: 48,
                        child: Row(children: [
                          if (onBack != null)
                            RoundIconButton(icon: LucideIcons.chevronLeft, tooltip: 'Back', onTeal: true, size: 44, onTap: onBack),
                          const Spacer(),
                          if (step != null) OnTealPill('Step $step of $totalSteps'),
                        ]),
                      ),
                      const SizedBox(height: 4),
                      Center(
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: const BrandMark(size: 64),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text('LUnity',
                          textAlign: TextAlign.center,
                          style: t.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
                      Text('LEADING UNIVERSITY',
                          textAlign: TextAlign.center,
                          style: t.labelSmall?.copyWith(
                              color: Colors.white.withValues(alpha: 0.8),
                              letterSpacing: 1.6,
                              fontSize: 10,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                        decoration: BoxDecoration(
                          color: cs.surface,
                          borderRadius: BorderRadius.circular(AppTheme.radiusXl),
                          boxShadow: context.isDark
                              ? null
                              : const [BoxShadow(color: Color(0x1F0F3D36), blurRadius: 30, offset: Offset(0, 12))],
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          if (eyebrow != null) ...[
                            Text(eyebrow!.toUpperCase(),
                                style: t.labelSmall?.copyWith(color: cs.primary, letterSpacing: 1.3, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 6),
                          ],
                          Text(title, style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                          if (subtitle != null) ...[
                            const SizedBox(height: 6),
                            Text(subtitle!, style: t.bodyMedium?.copyWith(color: context.muted)),
                          ],
                          if (step != null) ...[
                            const SizedBox(height: 16),
                            StepBar(step: step!, total: totalSteps),
                          ],
                          const SizedBox(height: 20),
                          ...children,
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Small labelled number used in hero headers and profiles.
class StatBlock extends StatelessWidget {
  const StatBlock({super.key, required this.value, required this.label, this.onDark = false, this.boxed = false});
  final String value;
  final String label;
  final bool onDark;

  /// Mint rounded box around the number (profile stats row).
  final bool boxed;

  @override
  Widget build(BuildContext context) {
    if (boxed) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: context.cs.primaryContainer.withValues(alpha: context.isDark ? 1 : 0.6),
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(value, style: context.tt.titleLarge?.copyWith(color: context.cs.primary, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(label, style: context.tt.labelSmall, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis),
        ]),
      );
    }
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text(value,
          style: context.tt.titleLarge?.copyWith(
              color: onDark ? Colors.white : context.cs.onSurface, fontWeight: FontWeight.w800)),
      const SizedBox(height: 2),
      Text(label,
          style: context.tt.labelSmall?.copyWith(color: onDark ? Colors.white.withValues(alpha: 0.78) : context.muted)),
    ]);
  }
}


/// Plain top bar used on inner screens: title, optional subtitle, back arrow and actions.
class BrandAppBar extends StatelessWidget implements PreferredSizeWidget {
  const BrandAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.actions,
    this.leading,
    this.automaticallyImplyLeading = true,
    this.large = false,
  });

  /// Big page title (tab pages such as "Help feed" or "Classrooms").
  final bool large;

  final Widget title;
  final String? subtitle;
  final List<Widget>? actions;
  final Widget? leading;
  final bool automaticallyImplyLeading;

  double get _height => large ? 80 : (subtitle == null ? 60 : 68);

  @override
  Size get preferredSize => Size.fromHeight(_height);

  @override
  Widget build(BuildContext context) {
    // Plain, light top bar: page background, dark title, no gradient.
    final t = context.tt;
    final showBack = leading == null && automaticallyImplyLeading && Navigator.of(context).canPop();
    return AppBar(
      toolbarHeight: _height,
      leadingWidth: showBack ? 70 : null,
      leading: showBack
          ? Padding(
              padding: const EdgeInsets.only(left: AppTheme.pagePadding - 4),
              child: Center(
                child: RoundIconButton(
                  icon: LucideIcons.chevronLeft,
                  tooltip: 'Back',
                  size: 42,
                  onTap: () => Navigator.of(context).maybePop(),
                ),
              ),
            )
          : leading,
      automaticallyImplyLeading: automaticallyImplyLeading,
      titleTextStyle: large ? t.displaySmall?.copyWith(fontSize: 30) : null,
      titleSpacing: large && leading == null && !(automaticallyImplyLeading && Navigator.of(context).canPop())
          ? AppTheme.pagePadding
          : null,
      title: subtitle == null
          ? title
          : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              title,
              const SizedBox(height: 2),
              Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall),
            ]),
      actions: actions == null
          ? null
          : [
              for (final a in actions!)
                a is IconButton
                    ? _roundAction(context, a)
                    : a is RoundIconButton
                        ? Padding(padding: const EdgeInsets.only(left: 8), child: Center(child: a))
                        : a,
              SizedBox(width: AppTheme.pagePadding - 4),
            ],
    );
  }
}

/// Puts a plain top-bar IconButton in a white circle with a hairline, like [RoundIconButton].
Widget _roundAction(BuildContext context, IconButton b) => Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Material(
        color: context.cs.surface,
        shape: CircleBorder(side: BorderSide(color: context.line)),
        clipBehavior: Clip.antiAlias,
        child: SizedBox.square(
          dimension: 42,
          child: IconButton(
            onPressed: b.onPressed,
            tooltip: b.tooltip,
            icon: b.icon,
            iconSize: 20,
            padding: EdgeInsets.zero,
            style: IconButton.styleFrom(shape: const CircleBorder()),
          ),
        ),
      ),
    );

/// White elevated card used for the header block on detail pages.
BoxDecoration headerCardDecoration(BuildContext context) => softCardDecoration(context, radius: AppTheme.radiusLg + 2);


/// Makes the phone's status bar (time, battery) match the page under it:
/// teal pages get white icons on teal, light pages get dark icons on the page colour.
/// On the web it also updates the browser's theme colour, which some phones and
/// device frames paint behind the status bar.
class PageTone extends StatelessWidget {
  const PageTone({super.key, required this.child, this.teal = false});
  final Widget child;
  final bool teal;

  @override
  Widget build(BuildContext context) {
    final color = teal ? AppColors.primary : Theme.of(context).scaffoldBackgroundColor;
    final lightIcons = teal || context.isDark;
    // Only the page on top sets the colour; this rebuilds when it becomes the top page again.
    if (ModalRoute.of(context)?.isCurrent ?? true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        SystemChrome.setApplicationSwitcherDescription(
          ApplicationSwitcherDescription(label: 'LUnity', primaryColor: color.toARGB32()),
        );
      });
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: lightIcons ? Brightness.light : Brightness.dark, // Android
        statusBarBrightness: lightIcons ? Brightness.dark : Brightness.light, // iOS
      ),
      child: child,
    );
  }
}


/// Text where web links and email addresses are tappable (underlined, brand colour)
/// and everything else stays plain text.
class LinkText extends StatefulWidget {
  const LinkText(this.text, {super.key, this.style, this.maxLines, this.overflow, this.textAlign, this.linkColor});
  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign? textAlign;
  final Color? linkColor;

  @override
  State<LinkText> createState() => _LinkTextState();
}

class _LinkTextState extends State<LinkText> {
  static final _pattern = RegExp(
    // email | http(s)://… or www.… | bare domain like lunity.app/page
    r'([A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}|(?:https?:\/\/|www\.)[^\s<>"]+|\b[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)*\.(?:com|org|net|edu|io|app|dev|bd|co|info|gov)\b(?:\/[^\s<>"]*)?)',
    caseSensitive: false,
  );
  final _recognizers = <TapGestureRecognizer>[];

  void _clear() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  Future<void> _open(String link) async {
    final Uri uri;
    if (link.contains('@') && !link.contains('/')) {
      uri = Uri(scheme: 'mailto', path: link);
    } else {
      uri = Uri.parse(link.startsWith(RegExp(r'https?://', caseSensitive: false)) ? link : 'https://$link');
    }
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) showError(context, 'Could not open $link');
  }

  @override
  Widget build(BuildContext context) {
    _clear();
    final base = widget.style ?? DefaultTextStyle.of(context).style;
    final linkStyle = base.copyWith(
      color: widget.linkColor ?? context.cs.primary,
      decoration: TextDecoration.underline,
      decorationColor: widget.linkColor ?? context.cs.primary,
      fontWeight: FontWeight.w600,
    );
    final spans = <InlineSpan>[];
    var last = 0;
    for (final m in _pattern.allMatches(widget.text)) {
      var link = m.group(0)!;
      // Leave trailing punctuation as text ("see lunity.app." -> link + ".").
      var end = m.end;
      while (link.isNotEmpty && '.,!?;:)]\''.contains(link[link.length - 1])) {
        link = link.substring(0, link.length - 1);
        end--;
      }
      if (link.isEmpty) continue;
      if (m.start > last) spans.add(TextSpan(text: widget.text.substring(last, m.start)));
      final r = TapGestureRecognizer()..onTap = () => _open(link);
      _recognizers.add(r);
      spans.add(TextSpan(text: link, style: linkStyle, recognizer: r));
      last = end;
    }
    if (last < widget.text.length) spans.add(TextSpan(text: widget.text.substring(last)));
    return Text.rich(
      TextSpan(style: base, children: spans),
      maxLines: widget.maxLines,
      overflow: widget.overflow,
      textAlign: widget.textAlign,
    );
  }
}


// =====================================================================
// New look: round icon buttons, big page headers, pill tabs
// =====================================================================

/// Round 46 px icon button: white with a hairline, or solid teal when [filled].
/// Shows a small amber dot or a count badge when [badge] is above zero.
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.filled = false,
    this.badge = 0,
    this.onTeal = false,
    this.size = 46,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool filled;
  final int badge;

  /// For use on a teal header: see-through white circle with a white icon.
  final bool onTeal;
  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final bg = onTeal ? Colors.white.withValues(alpha: 0.18) : (filled ? cs.primary : cs.surface);
    final fg = onTeal || filled ? Colors.white : cs.onSurface;
    Widget glyph = Icon(icon, size: 20, color: fg);
    if (badge > 0) {
      glyph = Badge(
        backgroundColor: AppColors.accent,
        textColor: AppColors.text,
        label: Text(badge > 99 ? '99+' : '$badge'),
        child: glyph,
      );
    }
    return Tooltip(
      message: tooltip,
      child: Material(
        color: bg,
        shape: CircleBorder(
          side: onTeal || filled ? BorderSide.none : BorderSide(color: context.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(width: size, height: size, child: Center(child: glyph)),
        ),
      ),
    );
  }
}

/// Big page title row used at the top of tab pages: title (and a small line above it)
/// on the left, round buttons on the right.
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.overline, this.actions = const [], this.leading, this.trailingTitle});
  final String title;
  final String? overline;
  final List<Widget> actions;
  final Widget? leading;

  /// Small widget right after the title (e.g. a "Teacher" tag).
  final Widget? trailingTitle;

  @override
  Widget build(BuildContext context) {
    final t = context.tt;
    return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      if (leading != null) ...[leading!, const SizedBox(width: 12)],
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          if (overline != null) Text(overline!, style: t.bodySmall),
          Row(children: [
            Flexible(
              child: Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.displaySmall?.copyWith(fontSize: leading == null ? 30 : 26)),
            ),
            if (trailingTitle != null) ...[const SizedBox(width: 10), trailingTitle!],
          ]),
        ]),
      ),
      for (var i = 0; i < actions.length; i++) ...[
        if (i > 0) const SizedBox(width: 10),
        actions[i],
      ],
    ]);
  }
}

/// White pill holding a [TabBar]; the selected tab is a dark pill (see the theme).
class PillTabBar extends StatelessWidget implements PreferredSizeWidget {
  const PillTabBar({super.key, required this.tabs, this.controller, this.margin = EdgeInsets.zero});
  final List<Widget> tabs;
  final TabController? controller;
  final EdgeInsetsGeometry margin;

  @override
  Size get preferredSize => const Size.fromHeight(50);

  @override
  Widget build(BuildContext context) => Padding(
        padding: margin,
        child: Container(
          height: 48,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: context.cs.surface,
            borderRadius: BorderRadius.circular(100),
            border: Border.all(color: context.line),
          ),
          child: TabBar(controller: controller, tabs: tabs),
        ),
      );
}

/// Solid teal feature card (next class, next event, review count…).
class TealCard extends StatelessWidget {
  const TealCard({super.key, required this.child, this.onTap, this.image});
  final Widget child;
  final VoidCallback? onTap;

  /// Optional photo behind the card (an asset path), under a teal tint so text stays readable.
  final String? image;

  @override
  Widget build(BuildContext context) {
    final teal = context.isDark ? AppColors.primaryDark : AppColors.primary;
    return Material(
      color: teal,
      borderRadius: BorderRadius.circular(AppTheme.radiusLg + 2),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: image == null
            ? null
            : BoxDecoration(
                image: DecorationImage(
                  image: AssetImage(image!),
                  fit: BoxFit.cover,
                  alignment: const Alignment(0, -0.2),
                ),
              ),
        child: Ink(
          decoration: image == null
              ? null
              : const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [Color(0xF00F4F46), Color(0xD1176F63), Color(0x73176F63)],
                    stops: [0, 0.55, 1],
                  ),
                ),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: DefaultTextStyle.merge(style: const TextStyle(color: Colors.white), child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// Campus photo used behind feature cards.
const kCampusPhoto = 'assets/images/campus.jpg';

/// Small see-through pill for text on a teal card ("Next up · Today").
class OnTealPill extends StatelessWidget {
  const OnTealPill(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(100)),
        child: Text(label, style: context.tt.labelMedium?.copyWith(color: Colors.white)),
      );
}

/// White pill button for use on a teal card.
class OnTealButton extends StatelessWidget {
  const OnTealButton({super.key, required this.label, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: AppColors.text,
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          shape: const StadiumBorder(),
          textStyle: context.tt.labelLarge?.copyWith(fontSize: 13),
        ),
        child: Text(label),
      );
}

/// Two or three options in a white pill; the chosen one is a dark pill.
class PillSwitch extends StatelessWidget {
  const PillSwitch({super.key, required this.labels, required this.selected, required this.onChanged});
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final ink = context.isDark ? context.cs.primary : AppColors.text;
    final onInk = context.isDark ? context.cs.onPrimary : Colors.white;
    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: context.cs.surface,
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: context.line),
      ),
      child: Row(children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: Semantics(
              button: true,
              selected: i == selected,
              child: InkWell(
                onTap: () => onChanged(i),
                borderRadius: BorderRadius.circular(100),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == selected ? ink : Colors.transparent,
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: Text(labels[i],
                      style: context.tt.labelLarge?.copyWith(
                          color: i == selected ? onInk : context.cs.onSurface,
                          fontWeight: i == selected ? FontWeight.w700 : FontWeight.w500)),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}


/// White header card with a teal banner across the top (club, group and update pages).
class SpaceHeaderCard extends StatelessWidget {
  const SpaceHeaderCard({super.key, required this.child, this.bannerIcon});
  final Widget child;

  /// Faint large icon drawn on the banner.
  final IconData? bannerIcon;

  @override
  Widget build(BuildContext context) {
    final teal = context.isDark ? AppColors.primaryDark : AppColors.primary;
    return Container(
      decoration: softCardDecoration(context, radius: AppTheme.radiusLg + 2),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          height: 84,
          child: ColoredBox(
            color: teal,
            child: Stack(children: [
              Positioned(
                right: -40,
                top: -50,
                child: Container(
                  width: 150,
                  height: 150,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.primaryLight),
                ),
              ),
              Positioned(
                left: -30,
                bottom: -70,
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.primaryDark),
                ),
              ),
              if (bannerIcon != null)
                Center(child: Icon(bannerIcon, size: 38, color: Colors.white.withValues(alpha: 0.85))),
            ]),
          ),
        ),
        Padding(padding: const EdgeInsets.all(16), child: child),
      ]),
    );
  }
}
