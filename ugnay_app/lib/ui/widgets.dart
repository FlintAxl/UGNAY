import 'package:flutter/material.dart';

import 'tokens.dart';

/// Left-aligned top bar with a circular back button and optional filter slot.
/// Replaces the default Material [AppBar] on the public screens.
class FinAppBar extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget? bottom;
  final VoidCallback? onBack;

  const FinAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.bottom,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(FinSpace.x16, FinSpace.x8, FinSpace.x16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _BackButton(onTap: onBack ?? () => Navigator.maybePop(context)),
                const SizedBox(width: FinSpace.x12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: FinText.title),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(subtitle!, style: FinText.meta),
                      ],
                    ],
                  ),
                ),
                ...actions,
              ],
            ),
            if (bottom != null) ...[
              const SizedBox(height: FinSpace.x12),
              bottom!,
            ],
          ],
        ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  final VoidCallback onTap;

  const _BackButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(side: BorderSide(color: FinColors.border)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: const SizedBox(
          width: 40,
          height: 40,
          child: Center(
            child: Icon(Icons.arrow_back, size: 18, color: FinColors.ink),
          ),
        ),
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  final String text;

  const SectionLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(FinSpace.x4, FinSpace.x20, FinSpace.x4, FinSpace.x8),
      child: Text(text.toUpperCase(), style: FinText.label),
    );
  }
}

class Hairline extends StatelessWidget {
  const Hairline({super.key});

  @override
  Widget build(BuildContext context) {
    return const Divider(height: 1, thickness: 1, color: FinColors.border);
  }
}

/// Rounded container that groups rows with hairline separators.
class ListGroup extends StatelessWidget {
  final List<Widget> children;

  const ListGroup({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) rows.add(const Hairline());
      rows.add(children[i]);
    }
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(FinRadius.group),
        border: Border.all(color: FinColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: rows),
    );
  }
}

class ListRow extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  const ListRow({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(
      horizontal: FinSpace.x16,
      vertical: FinSpace.x16,
    ),
  });

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: padding,
      child: DefaultTextStyle.merge(
        style: FinText.body,
        child: child,
      ),
    );
    if (onTap == null) return content;
    return InkWell(onTap: onTap, child: content);
  }
}

enum StatusTone { success, danger, info, neutral }

/// Small dot + label pill; subdued tints instead of saturated chips.
class StatusPill extends StatelessWidget {
  final String label;
  final StatusTone tone;

  const StatusPill(this.label, {super.key, this.tone = StatusTone.neutral});

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      StatusTone.success => (FinColors.successSoft, FinColors.success),
      StatusTone.danger => (FinColors.dangerSoft, FinColors.danger),
      StatusTone.info => (FinColors.blueSoft, FinColors.blue),
      StatusTone.neutral => (FinColors.neutralSoft, FinColors.neutral),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(FinRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg),
          ),
        ],
      ),
    );
  }
}

/// Text with tabular figures so amounts line up in a column.
class Money extends StatelessWidget {
  final String text;
  final TextStyle? style;

  const Money(this.text, {super.key, this.style});

  @override
  Widget build(BuildContext context) {
    return Text(text, style: style ?? FinText.money);
  }
}

/// Compact, left-aligned empty/error state.
class EmptyRow extends StatelessWidget {
  final IconData? icon;
  final String title;
  final String? subtitle;
  final Widget? action;

  const EmptyRow({
    super.key,
    this.icon,
    required this.title,
    this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(FinSpace.x16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(FinRadius.group),
        border: Border.all(color: FinColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: FinColors.faint),
            const SizedBox(width: FinSpace.x12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: FinText.body.copyWith(fontWeight: FontWeight.w600),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: FinText.meta),
                ],
                if (action != null) ...[
                  const SizedBox(height: FinSpace.x12),
                  action!,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Underlined, scrollable filter bar (All / Equipment / ...).
class FinFilterBar extends StatelessWidget {
  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelected;

  const FinFilterBar({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (_, _) => const SizedBox(width: FinSpace.x20),
        itemBuilder: (context, index) {
          final option = options[index];
          final isSelected = option == selected;
          return InkWell(
            onTap: () => onSelected(option),
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: isSelected ? FinColors.ink : Colors.transparent,
                    width: 2,
                  ),
                ),
              ),
              child: Text(
                option,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected ? FinColors.ink : FinColors.muted,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Placeholder rows for loading states.
class SkeletonList extends StatelessWidget {
  final int rows;

  const SkeletonList({super.key, this.rows = 6});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        FinSpace.x16,
        FinSpace.x16,
        FinSpace.x16,
        FinSpace.x24,
      ),
      itemCount: rows,
      separatorBuilder: (_, _) => const SizedBox(height: FinSpace.x12),
      itemBuilder: (_, _) => const _SkeletonRow(),
    );
  }
}

class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      padding: const EdgeInsets.all(FinSpace.x12),
      decoration: BoxDecoration(
        color: FinColors.skeleton,
        borderRadius: BorderRadius.circular(FinRadius.row),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _bar(width: 168, height: 12),
          const SizedBox(height: 8),
          _bar(width: 96, height: 10),
        ],
      ),
    );
  }

  Widget _bar({required double width, required double height}) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: FinColors.border,
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String formatDisplayDate(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return raw;
  final parsed = DateTime.tryParse(trimmed);
  if (parsed == null) return raw;
  final d = trimmed.contains('T') ? parsed.toLocal() : parsed;
  return '${_months[d.month - 1]} ${d.day}, ${d.year}';
}

String formatDisplayDateTime(String? iso) {
  if (iso == null || iso.trim().isEmpty) return '—';
  final parsed = DateTime.tryParse(iso.trim());
  if (parsed == null) return iso;
  final dt = parsed.toLocal();
  final hr = dt.hour.toString().padLeft(2, '0');
  final min = dt.minute.toString().padLeft(2, '0');
  return '${_months[dt.month - 1]} ${dt.day}, ${dt.year} · $hr:$min';
}

InputDecoration finInputDecoration({
  String? label,
  String? hint,
  String? helperText,
  IconData? icon,
  String? prefixText,
  String? suffixText,
  Color fillColor = FinColors.skeleton,
  bool isDense = false,
}) {
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(FinRadius.row),
    borderSide: const BorderSide(color: FinColors.border),
  );
  return InputDecoration(
    labelText: label,
    hintText: hint,
    helperText: helperText,
    hintStyle: FinText.meta,
    helperStyle: FinText.meta,
    labelStyle: FinText.meta.copyWith(fontSize: 13),
    prefixText: prefixText,
    suffixText: suffixText,
    prefixIcon: icon != null ? Icon(icon, size: 20, color: FinColors.muted) : null,
    isDense: isDense,
    filled: true,
    fillColor: fillColor,
    contentPadding: EdgeInsets.symmetric(
      horizontal: 14,
      vertical: isDense ? 10 : 14,
    ),
    border: border,
    enabledBorder: border,
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(FinRadius.row),
      borderSide: const BorderSide(color: FinColors.blue, width: 1.5),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(FinRadius.row),
      borderSide: const BorderSide(color: FinColors.danger),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(FinRadius.row),
      borderSide: const BorderSide(color: FinColors.danger, width: 1.5),
    ),
  );
}

/// Fintech-styled stadium filter chip replacing default Material ChoiceChip/FilterChip.
class FinFilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final bool showCheckmark;

  const FinFilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.showCheckmark = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected ? FinColors.blue : FinColors.muted;
    final borderColor = selected
        ? FinColors.blue.withValues(alpha: 0.35)
        : FinColors.border;

    return Material(
      color: selected ? FinColors.blueSoft : Colors.white,
      shape: StadiumBorder(side: BorderSide(color: borderColor)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showCheckmark && selected) ...[
                const Icon(Icons.check, size: 15, color: FinColors.blue),
                const SizedBox(width: 6),
              ] else if (icon != null) ...[
                Icon(icon, size: 15, color: fg),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Equal-width pill toggle matching the Fintech Airy Blue surface style.
class FinSegmentedToggle<T> extends StatelessWidget {
  final List<({T value, String label, IconData? icon})> options;
  final T? selected;
  final ValueChanged<T> onSelected;
  final bool compact;

  const FinSegmentedToggle({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final outerRadius = compact ? 14.0 : FinRadius.group;
    final innerRadius = compact ? 10.0 : 14.0;
    return Container(
      padding: const EdgeInsets.all(FinSpace.x4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(outerRadius),
        border: Border.all(color: FinColors.border),
      ),
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const SizedBox(width: FinSpace.x4),
            Expanded(
              child: _SegmentItem(
                label: options[i].label,
                icon: options[i].icon,
                selected: selected == options[i].value,
                compact: compact,
                radius: innerRadius,
                onTap: () => onSelected(options[i].value),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SegmentItem extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final bool compact;
  final double radius;
  final VoidCallback onTap;

  const _SegmentItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.compact,
    required this.radius,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected ? FinColors.blue : FinColors.muted;
    return Material(
      color: selected ? FinColors.blueSoft : Colors.transparent,
      borderRadius: BorderRadius.circular(radius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: FinSpace.x8,
            vertical: compact ? 8 : 10,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: compact ? 15 : 17, color: fg),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 12 : 13,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
