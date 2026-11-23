import 'package:flutter/material.dart';

import '../api_client.dart';
import '../production_api.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import 'add_entry_screen.dart';
import 'production_widgets.dart';

const _maxPhotos = 6;

class BiddingRoundDetailScreen extends StatefulWidget {
  final String id;

  const BiddingRoundDetailScreen({super.key, required this.id});

  @override
  State<BiddingRoundDetailScreen> createState() =>
      _BiddingRoundDetailScreenState();
}

class _BiddingRoundDetailScreenState extends State<BiddingRoundDetailScreen> {
  BiddingRound? _round;
  Object? _error;
  bool _loading = true;
  final Set<String> _selected = {};
  String _sort = 'price'; // price | good | entered
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final r = await getRound(widget.id);
      if (!mounted) return;
      setState(() {
        _round = r;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (_round == null) {
        setState(() {
          _error = e;
          _loading = false;
        });
      } else {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  /// Runs an API action with the busy bar, shows errors, then reloads.
  Future<void> _run(
    Future<void> Function() action, {
    String errorTitle = 'Action failed',
  }) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) await _load(silent: true);
    } on ApiException catch (e) {
      if (mounted) await showMessageDialog(context, errorTitle, e.message);
      if (mounted) await _load(silent: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ------------------------------------------------------------ actions

  Future<void> _retryFacebook(BiddingRound r) async {
    await _run(() async {
      final updated = await retryFacebookPost(r.id);
      final post = updated.facebookPost;
      final message = switch (post?.status) {
        'POSTED' => 'Round posted to Facebook.',
        'FAILED' => 'Facebook post failed: ${post?.error ?? 'Unknown error'}',
        _ => 'Facebook posting is not configured.',
      };
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
    }, errorTitle: 'Could not post to Facebook');
  }

  Future<void> _addEntry(BiddingRound r) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AddEntryScreen(roundId: r.id, roundNo: r.roundNo),
      ),
    );
    if (saved == true && mounted) await _load(silent: true);
  }

  Future<void> _withdraw(BiddingRound r, BidEntry e) async {
    final ok = await confirmDialog(
      context,
      title: 'Withdraw entry',
      message:
          'Withdraw ${e.supplierName}\'s ${kindLabel(e.gingerKind)} entry?\n\n'
          'Weights are locked, so to correct them you withdraw this entry and add it again.',
      confirmLabel: 'Withdraw',
      destructive: true,
    );
    if (!ok) return;
    _selected.remove(e.bidId);
    await _run(() async {
      await withdrawBid(r.id, e.bidId);
    }, errorTitle: 'Could not withdraw');
  }

  Future<void> _editEntry(BiddingRound r, BidEntry e) async {
    final data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _EditEntryDialog(entry: e),
    );
    if (data == null) return;
    await _run(() async {
      await updateBid(
        r.id,
        e.bidId,
        pricePerKgGood: data['price'] as double,
        remarks: data['remarks'] as String,
      );
    }, errorTitle: 'Could not update entry');
  }

  Future<void> _addPhotos(BiddingRound r, BidEntry e) async {
    final remaining = _maxPhotos - e.photos.length;
    if (remaining <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This entry already has the maximum of 6 photos.'),
        ),
      );
      return;
    }
    final photos = await pickPhotos(context, maxCount: remaining);
    if (photos.isEmpty || !mounted) return;
    await _run(() async {
      await uploadBidPhotos(r.id, e.bidId, photos);
    }, errorTitle: 'Could not upload photos');
  }

  Future<void> _deletePhoto(BiddingRound r, BidEntry e, EntryPhoto p) async {
    final ok = await confirmDialog(
      context,
      title: 'Remove photo',
      message: 'Remove this photo from ${e.supplierName}\'s entry?',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!ok) return;
    await _run(() async {
      await deleteBidPhoto(r.id, e.bidId, p.photoId);
    }, errorTitle: 'Could not remove photo');
  }

  Future<void> _award(BiddingRound r) async {
    final picked = r.bids.where((b) => _selected.contains(b.bidId)).toList();
    final remarks = await showDialog<String>(
      context: context,
      builder: (_) => _AwardDialog(entries: picked),
    );
    if (remarks == null) return;
    await _run(() async {
      await awardRound(
        r.id,
        acceptedBidIds: picked.map((b) => b.bidId).toList(),
        remarks: remarks,
      );
      _selected.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Round ${r.roundNo} awarded')),
        );
      }
    }, errorTitle: 'Could not award round');
  }

  Future<void> _cancelRound(BiddingRound r) async {
    final ok = await confirmDialog(
      context,
      title: 'Cancel round',
      message:
          'Cancel ${r.roundNo}? No entry will be accepted and the round will be closed.',
      confirmLabel: 'Cancel round',
      destructive: true,
    );
    if (!ok) return;
    await _run(() async {
      await cancelRound(r.id);
    }, errorTitle: 'Could not cancel');
  }

  // ------------------------------------------------------------ helpers

  List<BidEntry> _sortedActive(List<BidEntry> bids) {
    final list = bids.where((b) => b.status != 'WITHDRAWN').toList();
    if (_sort == 'price') {
      list.sort((a, b) => a.priceNum.compareTo(b.priceNum));
    } else if (_sort == 'good') {
      list.sort((a, b) => b.goodKgNum.compareTo(a.goodKgNum));
    }
    return list;
  }

  double? _lowestPriceOf(List<BidEntry> active) {
    double? lowest;
    for (final b in active) {
      if (b.priceNum <= 0) continue;
      if (lowest == null || b.priceNum < lowest) lowest = b.priceNum;
    }
    return lowest;
  }

  Widget _facebookStatus(BiddingRound r) {
    final post = r.facebookPost;
    if (post == null && r.status != 'OPEN') return const SizedBox.shrink();
    final canRetry =
        r.status == 'OPEN' && (post == null || post.status != 'POSTED');

    final (
      Color bg,
      Color fg,
      Color border,
      IconData icon,
      String text,
    ) = switch (post?.status) {
      'POSTED' => (
        FinColors.successSoft,
        FinColors.success,
        FinColors.success.withValues(alpha: 0.35),
        Icons.check_circle_outline,
        'Posted to Facebook${post?.postId != null ? ' · ${post!.postId}' : ''}',
      ),
      'FAILED' => (
        FinColors.dangerSoft,
        FinColors.danger,
        FinColors.danger.withValues(alpha: 0.35),
        Icons.error_outline,
        'Facebook post failed: ${post?.error ?? 'Unknown error'}',
      ),
      'SKIPPED' => (
        FinColors.neutralSoft,
        FinColors.muted,
        FinColors.border,
        Icons.facebook,
        'Facebook posting is not configured.',
      ),
      _ => (
        FinColors.blueSoft,
        FinColors.blue,
        FinColors.blue.withValues(alpha: 0.35),
        Icons.facebook,
        'This round has not been posted to Facebook yet.',
      ),
    };

    return Container(
      margin: const EdgeInsets.only(top: FinSpace.x12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(FinRadius.row),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: FinSpace.x8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: fg,
              ),
            ),
          ),
          if (canRetry)
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: fg,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: _busy ? null : () => _retryFacebook(r),
              child: Text(
                post == null ? 'Post' : 'Retry',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
        ],
      ),
    );
  }

  Widget _statCell(
    String label,
    String value, {
    Color? valueColor,
    bool bold = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: FinText.meta.copyWith(fontSize: 11)),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
            color: valueColor ?? FinColors.ink,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _thumb(BiddingRound r, BidEntry e, EntryPhoto p, bool editable) {
    return Padding(
      padding: const EdgeInsets.only(right: FinSpace.x8),
      child: Stack(
        children: [
          Material(
            color: FinColors.neutralSoft,
            borderRadius: BorderRadius.circular(10),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => showPhotoZoom(context, p.url),
              child: Image.network(
                p.url,
                width: 68,
                height: 68,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, progress) => progress == null
                    ? child
                    : const SizedBox(
                        width: 68,
                        height: 68,
                        child: Center(
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      ),
                errorBuilder: (context, error, stack) => Container(
                  width: 68,
                  height: 68,
                  color: FinColors.neutralSoft,
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.broken_image_outlined,
                    size: 20,
                    color: FinColors.faint,
                  ),
                ),
              ),
            ),
          ),
          if (editable)
            Positioned(
              top: 3,
              right: 3,
              child: InkWell(
                onTap: _busy ? null : () => _deletePhoto(r, e, p),
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(3),
                  child: const Icon(Icons.close, size: 12, color: Colors.white),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _addPhotoTile(BiddingRound r, BidEntry e) {
    return Material(
      color: FinColors.blueSoft,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: FinColors.blue.withValues(alpha: 0.35)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _busy ? null : () => _addPhotos(r, e),
        child: const SizedBox(
          width: 68,
          height: 68,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.add_a_photo_outlined,
                size: 18,
                color: FinColors.blue,
              ),
              SizedBox(height: 3),
              Text(
                'Add',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: FinColors.blue,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _entryCard(
    BiddingRound r,
    BidEntry e, {
    required bool isLowest,
  }) {
    final open = r.status == 'OPEN';
    final editable = open && e.status == 'SUBMITTED';
    final hasPhotos = e.photos.isNotEmpty;
    final accepted = e.status == 'ACCEPTED';
    final rejected = e.status == 'REJECTED';
    final selected = editable && _selected.contains(e.bidId);

    final Color bgColor;
    final Color borderColor;
    final double borderWidth;
    if (selected) {
      bgColor = FinColors.blueSoft.withValues(alpha: 0.45);
      borderColor = FinColors.blue;
      borderWidth = 1.5;
    } else if (accepted) {
      bgColor = Colors.white;
      borderColor = FinColors.success.withValues(alpha: 0.55);
      borderWidth = 1.5;
    } else {
      bgColor = Colors.white;
      borderColor = FinColors.border;
      borderWidth = 1.0;
    }

    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(FinRadius.group),
        border: Border.all(color: borderColor, width: borderWidth),
      ),
      child: Opacity(
        opacity: rejected ? 0.65 : 1,
        child: Padding(
          padding: const EdgeInsets.all(FinSpace.x16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (editable)
                    Padding(
                      padding: const EdgeInsets.only(right: FinSpace.x8),
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: Checkbox(
                          value: selected,
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          onChanged: (hasPhotos && !_busy)
                              ? (v) => setState(() {
                                  if (v == true) {
                                    _selected.add(e.bidId);
                                  } else {
                                    _selected.remove(e.bidId);
                                  }
                                })
                              : null,
                        ),
                      ),
                    ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(e.supplierName, style: FinText.rowTitle),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: FinColors.blueSoft,
                                borderRadius: BorderRadius.circular(
                                  FinRadius.pill,
                                ),
                              ),
                              child: Text(
                                kindLabel(e.gingerKind),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: FinColors.blue,
                                ),
                              ),
                            ),
                            if (isLowest)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: FinColors.blueSoft,
                                  borderRadius: BorderRadius.circular(
                                    FinRadius.pill,
                                  ),
                                  border: Border.all(
                                    color: FinColors.blue.withValues(
                                      alpha: 0.35,
                                    ),
                                  ),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.trending_down,
                                      size: 12,
                                      color: FinColors.blue,
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      'Lowest price',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: FinColors.blue,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: FinSpace.x8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      StatusChip(e.status),
                      if (editable)
                        PopupMenuButton<String>(
                          tooltip: 'Entry actions',
                          color: Colors.white,
                          surfaceTintColor: Colors.transparent,
                          enabled: !_busy,
                          padding: EdgeInsets.zero,
                          icon: const Icon(
                            Icons.more_vert,
                            size: 20,
                            color: FinColors.muted,
                          ),
                          onSelected: (action) {
                            if (action == 'edit') {
                              _editEntry(r, e);
                            } else if (action == 'withdraw') {
                              _withdraw(r, e);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'edit',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.edit_outlined,
                                    size: 18,
                                    color: FinColors.ink,
                                  ),
                                  SizedBox(width: 10),
                                  Text('Edit price & remarks'),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'withdraw',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.undo,
                                    size: 18,
                                    color: FinColors.danger,
                                  ),
                                  SizedBox(width: 10),
                                  Text(
                                    'Withdraw entry',
                                    style: TextStyle(color: FinColors.danger),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: FinSpace.x12),
              Container(
                padding: const EdgeInsets.all(FinSpace.x12),
                decoration: BoxDecoration(
                  color: FinColors.skeleton,
                  borderRadius: BorderRadius.circular(FinRadius.row),
                  border: Border.all(color: FinColors.border),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _statCell('Weigh-in', '${e.weighInKg} kg'),
                        ),
                        Expanded(
                          child: _statCell(
                            'Good',
                            '${e.goodKg} kg',
                            valueColor: FinColors.success,
                            bold: true,
                          ),
                        ),
                        Expanded(
                          child: _statCell(
                            'Bad',
                            '${e.badKg} kg',
                            valueColor: FinColors.muted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: FinSpace.x8),
                    const Hairline(),
                    const SizedBox(height: FinSpace.x8),
                    Row(
                      children: [
                        Expanded(
                          child: _statCell(
                            'Price / kg (good)',
                            '₱${e.pricePerKgGood}',
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Total',
                                style: FinText.meta.copyWith(fontSize: 11),
                              ),
                              const SizedBox(height: 2),
                              Money(
                                '₱${e.totalPrice}',
                                style: FinText.money.copyWith(
                                  color: FinColors.navy,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (e.remarks != null && e.remarks!.trim().isNotEmpty) ...[
                const SizedBox(height: FinSpace.x8),
                Text('Remarks: ${e.remarks}', style: FinText.meta),
              ],
              const SizedBox(height: FinSpace.x12),
              if (hasPhotos || editable) ...[
                SizedBox(
                  height: 70,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final p in e.photos) _thumb(r, e, p, editable),
                      if (editable && e.photos.length < _maxPhotos)
                        _addPhotoTile(r, e),
                    ],
                  ),
                ),
                if (editable && !hasPhotos) ...[
                  const SizedBox(height: 6),
                  const Text(
                    'Add at least 1 photo to enable selection',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: FinColors.danger,
                    ),
                  ),
                ],
              ] else
                const Text('No photos.', style: FinText.meta),
            ],
          ),
        ),
      ),
    );
  }

  Widget _resultCard(BiddingRound r) {
    return Container(
      padding: const EdgeInsets.all(FinSpace.x20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: FinColors.gradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(FinRadius.group),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'FINAL RESULT',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.white70,
                  letterSpacing: 0.8,
                ),
              ),
              StatusPill('Awarded', tone: StatusTone.success),
            ],
          ),
          const SizedBox(height: FinSpace.x16),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Final kilos (good)',
                      style: TextStyle(fontSize: 12, color: Colors.white70),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${r.acceptedGoodKg} kg',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Total payout',
                      style: TextStyle(fontSize: 12, color: Colors.white70),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '₱${r.acceptedTotalPrice}',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(color: Colors.white24, height: 24),
          Text(
            '${r.acceptedCount} accepted entr${r.acceptedCount == 1 ? 'y' : 'ies'} · '
            '${r.acceptedBadKg} kg bad not bought',
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withValues(alpha: 0.9),
            ),
          ),
          if (r.awardRemarks != null && r.awardRemarks!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Reason: ${r.awardRemarks}',
              style: const TextStyle(fontSize: 13, color: Colors.white),
            ),
          ],
          if (r.awardedByName != null) ...[
            const SizedBox(height: 4),
            Text(
              'Awarded by ${r.awardedByName}',
              style: const TextStyle(fontSize: 12, color: Colors.white70),
            ),
          ],
        ],
      ),
    );
  }

  Widget _comparisonStrip(List<BidEntry> active, double? lowestPrice) {
    final totalGoodKg = active.fold<double>(0, (s, b) => s + b.goodKgNum);
    return Container(
      padding: const EdgeInsets.all(FinSpace.x12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(FinRadius.group),
        border: Border.all(color: FinColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _StripMetric(
              label: 'Entries',
              value: '${active.length}',
              valueColor: FinColors.ink,
            ),
          ),
          Container(width: 1, height: 30, color: FinColors.border),
          Expanded(
            child: _StripMetric(
              label: 'Lowest / kg',
              value: lowestPrice != null
                  ? '₱${lowestPrice.toStringAsFixed(2)}'
                  : '—',
              valueColor: FinColors.blue,
            ),
          ),
          Container(width: 1, height: 30, color: FinColors.border),
          Expanded(
            child: _StripMetric(
              label: 'Total good',
              value: '${totalGoodKg.toStringAsFixed(2)} kg',
              valueColor: FinColors.ink,
            ),
          ),
        ],
      ),
    );
  }

  Widget _selectionBar(BiddingRound r) {
    final picked = r.bids.where((b) => _selected.contains(b.bidId)).toList();
    final kg = picked.fold<double>(0, (s, b) => s + b.goodKgNum);
    final total = picked.fold<double>(0, (s, b) => s + b.totalPriceNum);
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: FinColors.border)),
        boxShadow: [
          BoxShadow(
            color: Color(0x0F111827),
            blurRadius: 12,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            FinSpace.x16,
            FinSpace.x12,
            FinSpace.x16,
            FinSpace.x12,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${picked.length} selected', style: FinText.rowTitle),
                    const SizedBox(height: 2),
                    Text(
                      '${kg.toStringAsFixed(2)} kg good · ₱${total.toStringAsFixed(2)}',
                      style: FinText.meta.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: FinColors.blue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(FinRadius.row),
                  ),
                ),
                onPressed: (_busy || picked.isEmpty) ? null : () => _award(r),
                icon: const Icon(Icons.check, size: 18),
                label: const Text(
                  'Accept selected',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final r = _round;
    final open = r?.status == 'OPEN';

    return Scaffold(
      backgroundColor: FinColors.page,
      body: Column(
        children: [
          FinAppBar(
            title: r?.roundNo ?? 'Bidding Round',
            subtitle: r != null
                ? formatDisplayDate(r.biddingDate)
                : (_loading ? 'Loading…' : null),
            actions: [
              IconButton(
                tooltip: 'Refresh',
                icon: const Icon(Icons.refresh, color: FinColors.ink),
                onPressed: _busy ? null : () => _load(silent: r != null),
              ),
              if (r != null && open)
                PopupMenuButton<String>(
                  tooltip: 'Round actions',
                  color: Colors.white,
                  surfaceTintColor: Colors.transparent,
                  enabled: !_busy,
                  icon: const Icon(Icons.more_vert, color: FinColors.ink),
                  onSelected: (value) {
                    if (value == 'cancel') _cancelRound(r);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'cancel',
                      child: Row(
                        children: [
                          Icon(
                            Icons.cancel_outlined,
                            size: 18,
                            color: FinColors.danger,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Cancel round',
                            style: TextStyle(color: FinColors.danger),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
          if (_busy)
            const LinearProgressIndicator(
              minHeight: 2,
              color: FinColors.blue,
              backgroundColor: FinColors.blueSoft,
            ),
          Expanded(
            child: _body(),
          ),
          if (r != null && open && _selected.isNotEmpty) _selectionBar(r),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading && _round == null) {
      return const SkeletonList(rows: 5);
    }
    if (_error != null && _round == null) {
      return ErrorRetry(
        message: _error.toString(),
        onRetry: () => _load(),
      );
    }

    final r = _round!;
    final open = r.status == 'OPEN';
    final active = _sortedActive(r.bids);
    final lowestPrice = _lowestPriceOf(active);
    final withdrawn = r.bids.where((b) => b.status == 'WITHDRAWN').toList();

    return RefreshIndicator(
      color: FinColors.blue,
      onRefresh: () => _load(silent: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          FinSpace.x16,
          FinSpace.x12,
          FinSpace.x16,
          FinSpace.x24,
        ),
        children: [
          // ---- Round Info Card
          Container(
            padding: const EdgeInsets.all(FinSpace.x16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(FinRadius.group),
              border: Border.all(color: FinColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        r.roundNo,
                        style: FinText.title.copyWith(color: FinColors.navy),
                      ),
                    ),
                    StatusChip(r.status),
                  ],
                ),
                if (r.title != null && r.title!.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(r.title!, style: FinText.rowTitle),
                ],
                const SizedBox(height: 6),
                Text(
                  'Bidding date: ${formatDisplayDate(r.biddingDate)}',
                  style: FinText.meta,
                ),
                if (r.createdByName != null)
                  Text('Opened by ${r.createdByName}', style: FinText.meta),
                if (r.notes != null && r.notes!.trim().isNotEmpty) ...[
                  const SizedBox(height: FinSpace.x8),
                  Text(r.notes!, style: FinText.body),
                ],
                if (r.imageUrl != null) ...[
                  const SizedBox(height: FinSpace.x12),
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          onTap: () => showPhotoZoom(context, r.imageUrl!),
                          child: Image.network(
                            r.imageUrl!,
                            width: double.infinity,
                            height: 168,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                const SizedBox.shrink(),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: IgnorePointer(
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.fullscreen,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                _facebookStatus(r),
              ],
            ),
          ),
          const SizedBox(height: FinSpace.x12),
          if (r.status == 'AWARDED') ...[
            _resultCard(r),
            const SizedBox(height: FinSpace.x12),
          ],
          if (r.status == 'CANCELLED') ...[
            const EmptyRow(
              icon: Icons.cancel_outlined,
              title: 'Round cancelled',
              subtitle: 'This round was cancelled. No entry was accepted.',
            ),
            const SizedBox(height: FinSpace.x12),
          ],
          if (open && active.isNotEmpty) ...[
            _comparisonStrip(active, lowestPrice),
            const SizedBox(height: FinSpace.x16),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Entries (${active.length})',
                style: FinText.title.copyWith(fontSize: 17),
              ),
              if (open)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: FinColors.blue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(FinRadius.row),
                    ),
                  ),
                  onPressed: _busy ? null : () => _addEntry(r),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text(
                    'Add entry',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
            ],
          ),
          if (active.length > 1) ...[
            const SizedBox(height: FinSpace.x12),
            FinSegmentedToggle<String>(
              compact: true,
              options: const [
                (value: 'price', label: 'Lowest price', icon: null),
                (value: 'good', label: 'Most good kg', icon: null),
                (value: 'entered', label: 'Entered', icon: null),
              ],
              selected: _sort,
              onSelected: (value) => setState(() => _sort = value),
            ),
          ],
          const SizedBox(height: FinSpace.x12),
          if (active.isEmpty)
            EmptyRow(
              icon: Icons.scale_outlined,
              title: 'No entries yet',
              subtitle: open
                  ? 'Tap "Add entry" to weigh and record each bidder.'
                  : 'No bids were recorded in this round.',
            )
          else
            for (final e in active) ...[
              _entryCard(
                r,
                e,
                isLowest: lowestPrice != null &&
                    active.length > 1 &&
                    e.priceNum == lowestPrice &&
                    e.priceNum > 0,
              ),
              const SizedBox(height: FinSpace.x12),
            ],
          if (withdrawn.isNotEmpty)
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(FinRadius.group),
                border: Border.all(color: FinColors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: ExpansionTile(
                shape: const Border(),
                collapsedShape: const Border(),
                iconColor: FinColors.muted,
                collapsedIconColor: FinColors.muted,
                title: Text(
                  'Withdrawn entries (${withdrawn.length})',
                  style: FinText.rowTitle.copyWith(fontSize: 14),
                ),
                children: [
                  const Hairline(),
                  for (var i = 0; i < withdrawn.length; i++) ...[
                    if (i > 0) const Hairline(),
                    ListTile(
                      dense: true,
                      title: Text(
                        '${withdrawn[i].supplierName} · ${kindLabel(withdrawn[i].gingerKind)}',
                        style: FinText.body,
                      ),
                      subtitle: Text(
                        '${withdrawn[i].goodKg} kg good @ ₱${withdrawn[i].pricePerKgGood}',
                        style: FinText.meta,
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _StripMetric extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;

  const _StripMetric({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: FinSpace.x8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: FinText.meta.copyWith(fontSize: 11)),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: FinText.money.copyWith(fontSize: 14, color: valueColor),
          ),
        ],
      ),
    );
  }
}

// ============================================================ dialogs

class _EditEntryDialog extends StatefulWidget {
  final BidEntry entry;

  const _EditEntryDialog({required this.entry});

  @override
  State<_EditEntryDialog> createState() => _EditEntryDialogState();
}

class _EditEntryDialogState extends State<_EditEntryDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _price = TextEditingController(
    text: widget.entry.pricePerKgGood,
  );
  late final TextEditingController _remarks = TextEditingController(
    text: widget.entry.remarks ?? '',
  );

  @override
  void dispose() {
    _price.dispose();
    _remarks.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.entry;
    final price = double.tryParse(_price.text) ?? 0;
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text('Edit ${e.supplierName}', style: FinText.title),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Weights are locked: ${e.goodKg} kg good, ${e.badKg} kg bad.',
                style: FinText.meta,
              ),
              const SizedBox(height: FinSpace.x12),
              TextFormField(
                controller: _price,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: FinText.body,
                decoration: finInputDecoration(
                  label: 'Price per kg (good) *',
                  prefixText: '₱ ',
                ),
                onChanged: (_) => setState(() {}),
                validator: (v) {
                  final p = double.tryParse(v ?? '');
                  return (p == null || p <= 0) ? 'Enter a valid price' : null;
                },
              ),
              const SizedBox(height: FinSpace.x8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('New total', style: FinText.meta),
                  Money(
                    '₱${(e.goodKgNum * price).toStringAsFixed(2)}',
                    style: FinText.money.copyWith(color: FinColors.blue),
                  ),
                ],
              ),
              const SizedBox(height: FinSpace.x12),
              TextFormField(
                controller: _remarks,
                maxLines: 2,
                style: FinText.body,
                decoration: finInputDecoration(label: 'Remarks (optional)'),
              ),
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
                'price': double.parse(_price.text),
                'remarks': _remarks.text.trim(),
              });
            }
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _AwardDialog extends StatefulWidget {
  final List<BidEntry> entries;

  const _AwardDialog({required this.entries});

  @override
  State<_AwardDialog> createState() => _AwardDialogState();
}

class _AwardDialogState extends State<_AwardDialog> {
  final _remarks = TextEditingController();

  @override
  void dispose() {
    _remarks.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final kg = widget.entries.fold<double>(0, (s, b) => s + b.goodKgNum);
    final total = widget.entries.fold<double>(0, (s, b) => s + b.totalPriceNum);
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: const Text('Accept selected entries', style: FinText.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final e in widget.entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '${e.supplierName} (${kindLabel(e.gingerKind)}) · ${e.goodKg} kg',
                        style: FinText.body.copyWith(fontSize: 13),
                      ),
                    ),
                    const SizedBox(width: FinSpace.x8),
                    Money(
                      '₱${e.totalPrice}',
                      style: FinText.money.copyWith(fontSize: 13),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: FinSpace.x12),
            const Hairline(),
            const SizedBox(height: FinSpace.x12),
            Container(
              padding: const EdgeInsets.all(FinSpace.x12),
              decoration: BoxDecoration(
                color: FinColors.blueSoft,
                borderRadius: BorderRadius.circular(FinRadius.row),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Final: ${kg.toStringAsFixed(2)} kg',
                    style: FinText.rowTitle.copyWith(
                      fontSize: 14,
                      color: FinColors.navy,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Money(
                    '₱${total.toStringAsFixed(2)}',
                    style: FinText.money.copyWith(color: FinColors.blue),
                  ),
                ],
              ),
            ),
            const SizedBox(height: FinSpace.x8),
            const Text(
              'All other pending entries will be rejected and the round will be closed. This cannot be undone.',
              style: FinText.meta,
            ),
            const SizedBox(height: FinSpace.x12),
            TextField(
              controller: _remarks,
              maxLines: 2,
              style: FinText.body,
              decoration: finInputDecoration(
                label: 'Reason for choosing (optional)',
                hint: 'e.g. best quality and price',
              ),
            ),
          ],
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
          onPressed: () => Navigator.pop(context, _remarks.text.trim()),
          child: const Text('Accept & close round'),
        ),
      ],
    );
  }
}
