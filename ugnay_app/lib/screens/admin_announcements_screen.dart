import 'package:flutter/material.dart';

import '../announcement_api.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';

class AdminAnnouncementsScreen extends StatefulWidget {
  const AdminAnnouncementsScreen({super.key});

  @override
  State<AdminAnnouncementsScreen> createState() =>
      _AdminAnnouncementsScreenState();
}

class _AdminAnnouncementsScreenState extends State<AdminAnnouncementsScreen> {
  static const _pad = EdgeInsets.fromLTRB(
    FinSpace.x16,
    FinSpace.x12,
    FinSpace.x16,
    FinSpace.x24,
  );

  List<Announcement>? _items;
  Object? _error;
  bool _loading = true;
  String _filter = 'All';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await listAdminAnnouncements();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _refresh() async {
    try {
      final items = await listAdminAnnouncements();
      if (!mounted) return;
      setState(() {
        _items = items;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  List<Announcement> get _filteredItems {
    final items = _items ?? const <Announcement>[];
    return switch (_filter) {
      'Active' => items.where((a) => !a.isExpired).toList(),
      'Expired' => items.where((a) => a.isExpired).toList(),
      _ => items,
    };
  }

  Future<void> _openForm([Announcement? existing]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _AnnouncementFormSheet(existing: existing),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null ? 'Announcement posted.' : 'Announcement updated.',
          ),
        ),
      );
      await _refresh();
    }
  }

  Future<void> _confirmDelete(Announcement item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Delete announcement', style: FinText.title),
        content: Text(
          'Delete "${item.title}"? It will no longer appear on the landing screen.',
          style: FinText.body,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: TextButton.styleFrom(foregroundColor: FinColors.muted),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: FinColors.danger,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await deleteAnnouncement(item.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Announcement deleted.')),
      );
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredItems;
    final subtitle = _loading
        ? 'Loading\u2026'
        : _error != null
            ? 'Could not load'
            : '${filtered.length} ${filtered.length == 1 ? 'announcement' : 'announcements'}';

    return Scaffold(
      backgroundColor: FinColors.page,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            FinAppBar(
              title: 'Announcements',
              subtitle: subtitle,
              actions: [
                FilledButton.icon(
                  onPressed: () => _openForm(),
                  style: FilledButton.styleFrom(
                    backgroundColor: FinColors.blue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    shape: const StadiumBorder(),
                  ),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('New'),
                ),
              ],
              bottom: FinFilterBar(
                options: const ['All', 'Active', 'Expired'],
                selected: _filter,
                onSelected: (v) => setState(() => _filter = v),
              ),
            ),
            Expanded(child: _body(filtered)),
          ],
        ),
      ),
    );
  }

  Widget _body(List<Announcement> items) {
    if (_loading) return const SkeletonList();

    if (_error != null) {
      return RefreshIndicator(
        onRefresh: _refresh,
        color: FinColors.blue,
        child: ListView(
          padding: _pad,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            EmptyRow(
              icon: Icons.error_outline,
              title: 'Could not load announcements',
              subtitle: _error.toString(),
              action: TextButton(onPressed: _load, child: const Text('Retry')),
            ),
          ],
        ),
      );
    }

    if (items.isEmpty) {
      final (title, subtitle) = switch (_filter) {
        'Active' => (
            'No active announcements',
            'Create an announcement to publish it to the landing screen.',
          ),
        'Expired' => (
            'No expired announcements',
            'Announcements past their expiration date will appear here.',
          ),
        _ => (
            'No announcements yet',
            'Create your first announcement for members and guests.',
          ),
      };
      return RefreshIndicator(
        onRefresh: _refresh,
        color: FinColors.blue,
        child: ListView(
          padding: _pad,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            EmptyRow(
              icon: Icons.campaign_outlined,
              title: title,
              subtitle: subtitle,
              action: _filter == 'Expired'
                  ? null
                  : FilledButton.icon(
                      onPressed: () => _openForm(),
                      style: FilledButton.styleFrom(
                        backgroundColor: FinColors.blue,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('New announcement'),
                    ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      color: FinColors.blue,
      child: ListView(
        padding: _pad,
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          ListGroup(children: [for (final a in items) _row(a)]),
        ],
      ),
    );
  }

  Widget _row(Announcement a) {
    final expiresAt = a.expiresAt;
    final hasExpiry = expiresAt != null && expiresAt.isNotEmpty;
    final meta = hasExpiry
        ? 'Posted ${formatDisplayDate(a.createdAt)} \u00b7 Expires ${formatDisplayDate(expiresAt)}'
        : 'Posted ${formatDisplayDate(a.createdAt)}';

    return ListRow(
      onTap: () => _openForm(a),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  a.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: FinText.rowTitle,
                ),
              ),
              const SizedBox(width: FinSpace.x8),
              StatusPill(
                a.isExpired ? 'Expired' : 'Active',
                tone: a.isExpired ? StatusTone.neutral : StatusTone.success,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            a.body,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: FinText.meta,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FinText.meta,
                ),
              ),
              IconButton(
                onPressed: () => _openForm(a),
                icon: const Icon(Icons.edit_outlined, size: 18),
                color: FinColors.muted,
                tooltip: 'Edit',
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                onPressed: () => _confirmDelete(a),
                icon: const Icon(Icons.delete_outline, size: 18),
                color: FinColors.danger,
                tooltip: 'Delete',
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AnnouncementFormSheet extends StatefulWidget {
  final Announcement? existing;

  const _AnnouncementFormSheet({this.existing});

  @override
  State<_AnnouncementFormSheet> createState() => _AnnouncementFormSheetState();
}

class _AnnouncementFormSheetState extends State<_AnnouncementFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _bodyController;
  String? _expiresAt;
  bool _saving = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _titleController =
        TextEditingController(text: widget.existing?.title ?? '');
    _bodyController = TextEditingController(text: widget.existing?.body ?? '');
    final rawExpiry = widget.existing?.expiresAt;
    _expiresAt = (rawExpiry != null && rawExpiry.isNotEmpty) ? rawExpiry : null;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final parsed = _expiresAt != null ? DateTime.tryParse(_expiresAt!) : null;
    final initial = (parsed != null && !parsed.isBefore(today))
        ? parsed
        : today;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: DateTime(now.year + 5, now.month, now.day),
      helpText: 'Optional expiration date',
    );
    if (picked == null || !mounted) return;

    final mm = picked.month.toString().padLeft(2, '0');
    final dd = picked.day.toString().padLeft(2, '0');
    setState(() => _expiresAt = '${picked.year}-$mm-$dd');
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _errorText = null;
    });
    try {
      final title = _titleController.text.trim();
      final body = _bodyController.text.trim();
      if (widget.existing == null) {
        await createAnnouncement(
          title: title,
          body: body,
          expiresAt: _expiresAt,
        );
      } else {
        await updateAnnouncement(
          widget.existing!.id,
          title: title,
          body: body,
          expiresAt: _expiresAt,
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _errorText = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final isEdit = widget.existing != null;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        FinSpace.x20,
        FinSpace.x16,
        FinSpace.x20,
        FinSpace.x24 + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isEdit ? 'Edit announcement' : 'New announcement',
                      style: FinText.title,
                    ),
                  ),
                  IconButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                    color: FinColors.muted,
                  ),
                ],
              ),
              const SizedBox(height: FinSpace.x12),
              if (_errorText != null) ...[
                Container(
                  padding: const EdgeInsets.all(FinSpace.x12),
                  decoration: BoxDecoration(
                    color: FinColors.dangerSoft,
                    borderRadius: BorderRadius.circular(FinRadius.row),
                  ),
                  child: Text(
                    _errorText!,
                    style: FinText.meta.copyWith(color: FinColors.danger),
                  ),
                ),
                const SizedBox(height: FinSpace.x12),
              ],
              TextFormField(
                controller: _titleController,
                enabled: !_saving,
                maxLength: 150,
                textInputAction: TextInputAction.next,
                decoration: finInputDecoration(
                  label: 'Title',
                  hint: 'e.g. General Assembly Schedule',
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Please enter a title';
                  }
                  return null;
                },
              ),
              const SizedBox(height: FinSpace.x12),
              TextFormField(
                controller: _bodyController,
                enabled: !_saving,
                maxLength: 5000,
                minLines: 4,
                maxLines: 6,
                decoration: finInputDecoration(
                  label: 'Message',
                  hint: 'Write the announcement details...',
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Please enter the announcement message';
                  }
                  return null;
                },
              ),
              const SizedBox(height: FinSpace.x12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: FinSpace.x12,
                  vertical: FinSpace.x8,
                ),
                decoration: BoxDecoration(
                  color: FinColors.skeleton,
                  borderRadius: BorderRadius.circular(FinRadius.row),
                  border: Border.all(color: FinColors.border),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.event_outlined,
                      size: 18,
                      color: FinColors.muted,
                    ),
                    const SizedBox(width: FinSpace.x12),
                    Expanded(
                      child: InkWell(
                        onTap: _saving ? null : _pickDate,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Expiration date (optional)',
                                style: FinText.meta,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _expiresAt == null
                                    ? 'No expiration — stays visible'
                                    : 'Auto-hides after ${formatDisplayDate(_expiresAt!)}',
                                style: FinText.body.copyWith(
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (_expiresAt != null)
                      IconButton(
                        onPressed: _saving
                            ? null
                            : () => setState(() => _expiresAt = null),
                        icon: const Icon(Icons.clear, size: 18),
                        color: FinColors.muted,
                        tooltip: 'Clear date',
                      )
                    else
                      TextButton(
                        onPressed: _saving ? null : _pickDate,
                        child: const Text('Set date'),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: FinSpace.x20),
              FilledButton(
                onPressed: _saving ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: FinColors.blue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(FinRadius.row),
                  ),
                ),
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(isEdit ? 'Save changes' : 'Publish announcement'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
