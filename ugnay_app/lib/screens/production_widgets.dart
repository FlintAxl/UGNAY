import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../production_api.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String kindLabel(String kind) =>
    kind == 'HALF_NATIVE' ? 'Half Native' : 'Native';

String formatDisplayDate(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return raw;
  final d = DateTime.tryParse(trimmed);
  if (d == null) return raw;
  return '${_months[d.month - 1]} ${d.day}, ${d.year}';
}

Color statusColor(String status) {
  switch (status) {
    case 'OPEN':
      return FinColors.blue;
    case 'AWARDED':
    case 'ACCEPTED':
      return FinColors.success;
    case 'REJECTED':
      return FinColors.danger;
    case 'SUBMITTED':
      return const Color(0xFFB45309);
    case 'CANCELLED':
    default:
      return FinColors.neutral;
  }
}

InputDecoration finInputDecoration({
  String? label,
  String? hint,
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
    hintStyle: FinText.meta,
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

class StatusChip extends StatelessWidget {
  final String status;

  const StatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    return switch (status) {
      'OPEN' => const StatusPill('Open', tone: StatusTone.info),
      'AWARDED' => const StatusPill('Awarded', tone: StatusTone.success),
      'ACCEPTED' => const StatusPill('Accepted', tone: StatusTone.success),
      'REJECTED' => const StatusPill('Rejected', tone: StatusTone.danger),
      'CANCELLED' => const StatusPill('Cancelled', tone: StatusTone.neutral),
      'SUBMITTED' => const _PendingStatusPill(),
      _ => StatusPill(status, tone: StatusTone.neutral),
    };
  }
}

class _PendingStatusPill extends StatelessWidget {
  const _PendingStatusPill();

  @override
  Widget build(BuildContext context) {
    const bg = Color(0xFFFEF3C7);
    const fg = Color(0xFFB45309);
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
            decoration: const BoxDecoration(color: fg, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          const Text(
            'Pending',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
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

Future<void> showMessageDialog(
  BuildContext context,
  String title,
  String message,
) {
  return showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text(title, style: FinText.title),
      content: Text(message, style: FinText.body),
      actions: [
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: FinColors.blue,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(FinRadius.row),
            ),
          ),
          onPressed: () => Navigator.pop(ctx),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text(title, style: FinText.title),
      content: Text(message, style: FinText.body),
      actions: [
        TextButton(
          style: TextButton.styleFrom(foregroundColor: FinColors.muted),
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: destructive ? FinColors.danger : FinColors.blue,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(FinRadius.row),
            ),
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

class ErrorRetry extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const ErrorRetry({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(FinSpace.x24),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 360),
          padding: const EdgeInsets.all(FinSpace.x20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(FinRadius.group),
            border: Border.all(color: FinColors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: FinColors.dangerSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.cloud_off_outlined,
                  color: FinColors.danger,
                ),
              ),
              const SizedBox(height: FinSpace.x12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: FinText.body.copyWith(color: FinColors.muted),
              ),
              const SizedBox(height: FinSpace.x16),
              FilledButton.icon(
                onPressed: onRetry,
                style: FilledButton.styleFrom(
                  backgroundColor: FinColors.blue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(FinRadius.row),
                  ),
                ),
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void showPhotoZoom(BuildContext context, String url) {
  showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.9),
    builder: (ctx) => Dialog.fullscreen(
      backgroundColor: Colors.transparent,
      child: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.0,
              child: Center(
                child: Image.network(
                  url,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.broken_image_outlined,
                    color: Colors.white54,
                    size: 48,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 12,
            right: 12,
            child: SafeArea(
              child: Material(
                color: Colors.black54,
                shape: const CircleBorder(
                  side: BorderSide(color: Colors.white24),
                ),
                clipBehavior: Clip.antiAlias,
                child: IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Asks camera or gallery, then returns the picked photos as bytes (compressed to
/// 1600 px so they stay under the server's 5 MB limit). Returns [] if cancelled.
Future<List<Uint8List>> pickPhotos(
  BuildContext context, {
  required int maxCount,
}) async {
  if (maxCount <= 0) return [];
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          FinSpace.x12,
          FinSpace.x12,
          FinSpace.x12,
          FinSpace.x16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: FinColors.border,
                borderRadius: BorderRadius.circular(FinRadius.pill),
              ),
            ),
            const SizedBox(height: FinSpace.x12),
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(FinRadius.row),
              ),
              leading: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: FinColors.blueSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.photo_camera, color: FinColors.blue, size: 20),
              ),
              title: const Text('Take a photo', style: FinText.rowTitle),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            const SizedBox(height: FinSpace.x4),
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(FinRadius.row),
              ),
              leading: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: FinColors.blueSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.photo_library, color: FinColors.blue, size: 20),
              ),
              title: const Text('Choose from gallery', style: FinText.rowTitle),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    ),
  );
  if (source == null) return [];

  final picker = ImagePicker();
  if (source == ImageSource.camera) {
    final f = await picker.pickImage(
      source: ImageSource.camera,
      maxWidth: 1600,
      imageQuality: 85,
    );
    return f == null ? [] : [await f.readAsBytes()];
  }
  final files = await picker.pickMultiImage(maxWidth: 1600, imageQuality: 85);
  final out = <Uint8List>[];
  for (final f in files.take(maxCount)) {
    out.add(await f.readAsBytes());
  }
  return out;
}

/// Create or edit a supplier. Returns a map with name, phone, address, notes, is_active.
class SupplierDialog extends StatefulWidget {
  final Supplier? supplier;

  const SupplierDialog({super.key, this.supplier});

  @override
  State<SupplierDialog> createState() => _SupplierDialogState();
}

class _SupplierDialogState extends State<SupplierDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name = TextEditingController(
    text: widget.supplier?.name ?? '',
  );
  late final TextEditingController _phone = TextEditingController(
    text: widget.supplier?.phone ?? '',
  );
  late final TextEditingController _address = TextEditingController(
    text: widget.supplier?.address ?? '',
  );
  late final TextEditingController _notes = TextEditingController(
    text: widget.supplier?.notes ?? '',
  );
  late bool _active = widget.supplier?.isActive ?? true;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.supplier != null;
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text(editing ? 'Edit supplier' : 'New supplier', style: FinText.title),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                style: FinText.body,
                decoration: finInputDecoration(
                  label: 'Name *',
                  icon: Icons.person_outline,
                ),
                validator: (v) => (v == null || v.trim().length < 2)
                    ? 'Min 2 characters'
                    : null,
              ),
              const SizedBox(height: FinSpace.x12),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                style: FinText.body,
                decoration: finInputDecoration(
                  label: 'Phone (optional)',
                  icon: Icons.phone_outlined,
                ),
              ),
              const SizedBox(height: FinSpace.x12),
              TextFormField(
                controller: _address,
                style: FinText.body,
                decoration: finInputDecoration(
                  label: 'Address (optional)',
                  icon: Icons.location_on_outlined,
                ),
              ),
              const SizedBox(height: FinSpace.x12),
              TextFormField(
                controller: _notes,
                maxLines: 2,
                style: FinText.body,
                decoration: finInputDecoration(
                  label: 'Notes (optional)',
                  icon: Icons.notes_outlined,
                ),
              ),
              if (editing) ...[
                const SizedBox(height: FinSpace.x8),
                SwitchListTile(
                  title: const Text('Active', style: FinText.rowTitle),
                  subtitle: const Text(
                    'Inactive suppliers are hidden when adding entries',
                    style: FinText.meta,
                  ),
                  value: _active,
                  onChanged: (v) => setState(() => _active = v),
                  contentPadding: EdgeInsets.zero,
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(foregroundColor: FinColors.muted),
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: FinColors.blue,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(FinRadius.row),
            ),
          ),
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.pop(context, {
                'name': _name.text.trim(),
                'phone': _phone.text.trim(),
                'address': _address.text.trim(),
                'notes': _notes.text.trim(),
                'is_active': _active,
              });
            }
          },
          child: Text(editing ? 'Save' : 'Create'),
        ),
      ],
    );
  }
}
