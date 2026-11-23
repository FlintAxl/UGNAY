import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api_client.dart';
import '../production_api.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import 'production_widgets.dart';

const _maxPhotos = 6;

/// Records one bidder's ginger: supplier, type, weigh-in, good/bad kilos, price, photos.
class AddEntryScreen extends StatefulWidget {
  final String roundId;
  final String roundNo;

  const AddEntryScreen({
    super.key,
    required this.roundId,
    required this.roundNo,
  });

  @override
  State<AddEntryScreen> createState() => _AddEntryScreenState();
}

class _AddEntryScreenState extends State<AddEntryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _supplierCtrl = TextEditingController();
  final _weigh = TextEditingController();
  final _good = TextEditingController();
  final _bad = TextEditingController(text: '0');
  final _price = TextEditingController();
  final _remarks = TextEditingController();

  List<Supplier> _suppliers = [];
  bool _loadingSuppliers = true;
  String? _suppliersError;

  Supplier? _supplier;
  String? _kind; // NATIVE | HALF_NATIVE
  String? _supplierError;
  String? _kindError;

  final List<Uint8List> _photos = [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // If the user edits the text after picking, the old selection no longer applies.
    _supplierCtrl.addListener(() {
      if (_supplier != null && _supplierCtrl.text != _supplier!.name) {
        _supplier = null;
      }
    });
    _loadSuppliers();
  }

  @override
  void dispose() {
    _supplierCtrl.dispose();
    _weigh.dispose();
    _good.dispose();
    _bad.dispose();
    _price.dispose();
    _remarks.dispose();
    super.dispose();
  }

  Future<void> _loadSuppliers() async {
    setState(() {
      _loadingSuppliers = true;
      _suppliersError = null;
    });
    try {
      final list = await listSuppliers(activeOnly: true);
      if (mounted) setState(() => _suppliers = list);
    } on ApiException catch (e) {
      if (mounted) setState(() => _suppliersError = e.message);
    } finally {
      if (mounted) setState(() => _loadingSuppliers = false);
    }
  }

  Future<void> _newSupplier() async {
    final data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const SupplierDialog(),
    );
    if (data == null) return;
    try {
      final s = await createSupplier(
        name: data['name'] as String,
        phone: data['phone'] as String,
        address: data['address'] as String,
        notes: data['notes'] as String,
      );
      if (!mounted) return;
      setState(() {
        _suppliers = [
          ..._suppliers,
          s,
        ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        _supplierCtrl.text = s.name;
        _supplier = s;
        _supplierError = null;
      });
    } on ApiException catch (e) {
      if (mounted) {
        await showMessageDialog(context, 'Could not add supplier', e.message);
      }
    }
  }

  Future<void> _addPhotos() async {
    final picked = await pickPhotos(
      context,
      maxCount: _maxPhotos - _photos.length,
    );
    if (picked.isNotEmpty && mounted) setState(() => _photos.addAll(picked));
  }

  double _d(TextEditingController c) => double.tryParse(c.text.trim()) ?? 0.0;

  String _fmtKg(double v) {
    final s = v.toStringAsFixed(2);
    if (s.endsWith('.00')) return s.substring(0, s.length - 3);
    if (s.endsWith('0')) return s.substring(0, s.length - 1);
    return s;
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _submit() async {
    final valid = _formKey.currentState?.validate() ?? false;
    setState(() {
      _supplierError = _supplier == null
          ? 'Choose a supplier from the list'
          : null;
      _kindError = _kind == null ? 'Choose Native or Half Native' : null;
    });
    if (!valid || _supplier == null || _kind == null) return;

    final weigh = _d(_weigh),
        good = _d(_good),
        bad = _d(_bad),
        price = _d(_price);
    if (good + bad <= 0) {
      _snack('Enter the good and/or bad quality kilos.');
      return;
    }
    if (good + bad > weigh + 0.0001) {
      _snack('Good + bad kilos cannot be more than the weigh-in weight.');
      return;
    }

    final ok = await confirmDialog(
      context,
      title: 'Save entry',
      message:
          '${_supplier!.name} · ${kindLabel(_kind!)}\n'
          'Good: ${good.toStringAsFixed(2)} kg × ₱${price.toStringAsFixed(2)} = ₱${(good * price).toStringAsFixed(2)}\n'
          'Bad: ${bad.toStringAsFixed(2)} kg (not bought)\n\n'
          'Weights are locked after saving. To correct them, withdraw the entry and add it again.',
      confirmLabel: 'Save entry',
    );
    if (!ok || !mounted) return;

    setState(() => _busy = true);
    try {
      final round = await addBid(
        widget.roundId,
        supplierId: _supplier!.id,
        gingerKind: _kind!,
        weighInKg: weigh,
        goodKg: good,
        badKg: bad,
        pricePerKgGood: price,
        remarks: _remarks.text,
      );

      if (_photos.isNotEmpty) {
        final bidId =
            round.bids.last.bidId; // the server appends new entries at the end
        try {
          await uploadBidPhotos(widget.roundId, bidId, _photos);
        } on ApiException catch (e) {
          if (mounted) {
            await showMessageDialog(
              context,
              'Entry saved, photos not uploaded',
              '${e.message}\n\nYou can add the photos from the entry on the round screen.',
            );
          }
        }
      }

      if (!mounted) return;
      _snack('Entry saved for ${_supplier!.name}');
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) {
        await showMessageDialog(context, 'Could not save entry', e.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _formCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(FinSpace.x16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(FinRadius.group),
        border: Border.all(color: FinColors.border),
      ),
      child: child,
    );
  }

  Widget _numField(
    TextEditingController c,
    String label, {
    String? suffix,
    String? prefix,
    required String? Function(String?) validator,
  }) {
    return TextFormField(
      controller: c,
      enabled: !_busy,
      style: FinText.body,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
      ],
      decoration: finInputDecoration(
        label: label,
        suffixText: suffix,
        prefixText: prefix,
      ),
      onChanged: (_) => setState(() {}),
      validator: validator,
    );
  }

  Widget _helperPill(String label, VoidCallback onTap) {
    return Material(
      color: FinColors.blueSoft,
      shape: StadiumBorder(
        side: BorderSide(color: FinColors.blue.withValues(alpha: 0.35)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _busy ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.auto_fix_high, size: 14, color: FinColors.blue),
              const SizedBox(width: 5),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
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

  Widget _photoSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Photos (${_photos.length}/$_maxPhotos)', style: FinText.rowTitle),
        const SizedBox(height: 2),
        const Text(
          'At least one photo is needed before this entry can be accepted.',
          style: FinText.meta,
        ),
        const SizedBox(height: FinSpace.x12),
        Wrap(
          spacing: FinSpace.x8,
          runSpacing: FinSpace.x8,
          children: [
            for (int i = 0; i < _photos.length; i++)
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.memory(
                      _photos[i],
                      width: 80,
                      height: 80,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 3,
                    right: 3,
                    child: InkWell(
                      onTap: _busy
                          ? null
                          : () => setState(() => _photos.removeAt(i)),
                      child: Container(
                        decoration: const BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        padding: const EdgeInsets.all(3),
                        child: const Icon(
                          Icons.close,
                          size: 13,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            if (_photos.length < _maxPhotos)
              Material(
                color: FinColors.blueSoft,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(
                    color: FinColors.blue.withValues(alpha: 0.35),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: _busy ? null : _addPhotos,
                  child: const SizedBox(
                    width: 80,
                    height: 80,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.add_a_photo_outlined,
                          color: FinColors.blue,
                          size: 22,
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Add',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: FinColors.blue,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final weigh = _d(_weigh),
        good = _d(_good),
        bad = _d(_bad),
        price = _d(_price);
    final total = good * price;
    final used = good + bad;
    final over = weigh > 0 && used > weigh + 0.0001;
    final gap = weigh - used;
    final remainingBad = weigh - good;

    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(FinRadius.row),
      borderSide: const BorderSide(color: FinColors.border),
    );

    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        backgroundColor: FinColors.page,
        body: Column(
          children: [
            FinAppBar(
              title: 'Add Entry',
              subtitle: widget.roundNo,
              onBack: _busy ? () {} : null,
            ),
            if (_busy)
              const LinearProgressIndicator(
                minHeight: 2,
                color: FinColors.blue,
                backgroundColor: FinColors.blueSoft,
              ),
            Expanded(
              child: SafeArea(
                top: false,
                child: Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      FinSpace.x16,
                      FinSpace.x12,
                      FinSpace.x16,
                      FinSpace.x24,
                    ),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(FinSpace.x12),
                        decoration: BoxDecoration(
                          color: FinColors.blueSoft,
                          borderRadius: BorderRadius.circular(FinRadius.row),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 18,
                              color: FinColors.blue,
                            ),
                            SizedBox(width: FinSpace.x8),
                            Expanded(
                              child: Text(
                                'Weigh and grade this bidder\'s ginger first. Kilos are final once saved. '
                                'Only the good kilos are bought and priced.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: FinColors.navy,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: FinSpace.x12),

                      // ---- Card 1: Bidder & Ginger Type
                      _formCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Bidder & Ginger Type',
                              style: FinText.rowTitle,
                            ),
                            const SizedBox(height: FinSpace.x12),
                            if (_loadingSuppliers)
                              const Center(
                                child: Padding(
                                  padding: EdgeInsets.all(FinSpace.x12),
                                  child: CircularProgressIndicator(),
                                ),
                              )
                            else if (_suppliersError != null)
                              ErrorRetry(
                                message: _suppliersError!,
                                onRetry: _loadSuppliers,
                              )
                            else
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: DropdownMenu<Supplier>(
                                      controller: _supplierCtrl,
                                      enabled: !_busy,
                                      expandedInsets: EdgeInsets.zero,
                                      enableFilter: true,
                                      requestFocusOnTap: true,
                                      label: const Text('Supplier *'),
                                      errorText: _supplierError,
                                      menuStyle: const MenuStyle(
                                        backgroundColor: WidgetStatePropertyAll(
                                          Colors.white,
                                        ),
                                        surfaceTintColor:
                                            WidgetStatePropertyAll(
                                          Colors.transparent,
                                        ),
                                      ),
                                      inputDecorationTheme:
                                          InputDecorationTheme(
                                        filled: true,
                                        fillColor: FinColors.skeleton,
                                        labelStyle: FinText.meta.copyWith(
                                          fontSize: 13,
                                        ),
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 14,
                                        ),
                                        border: fieldBorder,
                                        enabledBorder: fieldBorder,
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            FinRadius.row,
                                          ),
                                          borderSide: const BorderSide(
                                            color: FinColors.blue,
                                            width: 1.5,
                                          ),
                                        ),
                                        errorBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            FinRadius.row,
                                          ),
                                          borderSide: const BorderSide(
                                            color: FinColors.danger,
                                          ),
                                        ),
                                      ),
                                      dropdownMenuEntries: [
                                        for (final s in _suppliers)
                                          DropdownMenuEntry(
                                            value: s,
                                            label: s.name,
                                          ),
                                      ],
                                      onSelected: (s) => setState(() {
                                        _supplier = s;
                                        _supplierError = null;
                                      }),
                                    ),
                                  ),
                                  const SizedBox(width: FinSpace.x8),
                                  Material(
                                    color: FinColors.blueSoft,
                                    borderRadius: BorderRadius.circular(
                                      FinRadius.row,
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: IconButton(
                                      tooltip: 'New supplier',
                                      constraints: const BoxConstraints.tightFor(
                                        width: 48,
                                        height: 52,
                                      ),
                                      onPressed: _busy ? null : _newSupplier,
                                      icon: const Icon(
                                        Icons.person_add_alt_1,
                                        color: FinColors.blue,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            const SizedBox(height: FinSpace.x16),
                            Text('GINGER TYPE *', style: FinText.label),
                            const SizedBox(height: FinSpace.x8),
                            FinSegmentedToggle<String>(
                              compact: true,
                              options: const [
                                (
                                  value: 'NATIVE',
                                  label: 'Native',
                                  icon: null,
                                ),
                                (
                                  value: 'HALF_NATIVE',
                                  label: 'Half Native',
                                  icon: null,
                                ),
                              ],
                              selected: _kind,
                              onSelected: (value) {
                                if (_busy) return;
                                setState(() {
                                  _kind = value;
                                  _kindError = null;
                                });
                              },
                            ),
                            if (_kindError != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 6, left: 4),
                                child: Text(
                                  _kindError!,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: FinColors.danger,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: FinSpace.x12),

                      // ---- Card 2: Weights & Pricing
                      _formCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Weights & Pricing',
                              style: FinText.rowTitle,
                            ),
                            const SizedBox(height: FinSpace.x12),
                            _numField(
                              _weigh,
                              'Weigh-in (total kg) *',
                              suffix: 'kg',
                              validator: (v) {
                                final x = double.tryParse(v ?? '');
                                return (x == null || x <= 0)
                                    ? 'Enter the weigh-in weight'
                                    : null;
                              },
                            ),
                            const SizedBox(height: FinSpace.x12),
                            Row(
                              children: [
                                Expanded(
                                  child: _numField(
                                    _good,
                                    'Good *',
                                    suffix: 'kg',
                                    validator: (v) {
                                      final x = double.tryParse(v ?? '');
                                      return (x == null || x < 0)
                                          ? 'Required'
                                          : null;
                                    },
                                  ),
                                ),
                                const SizedBox(width: FinSpace.x12),
                                Expanded(
                                  child: _numField(
                                    _bad,
                                    'Bad *',
                                    suffix: 'kg',
                                    validator: (v) {
                                      final x = double.tryParse(v ?? '');
                                      return (x == null || x < 0)
                                          ? 'Required'
                                          : null;
                                    },
                                  ),
                                ),
                              ],
                            ),
                            if (weigh > 0) ...[
                              const SizedBox(height: FinSpace.x8),
                              Wrap(
                                spacing: FinSpace.x8,
                                runSpacing: FinSpace.x8,
                                children: [
                                  _helperPill(
                                    'All good (${_fmtKg(weigh)} kg, 0 bad)',
                                    () => setState(() {
                                      _good.text = _fmtKg(weigh);
                                      _bad.text = '0';
                                    }),
                                  ),
                                  if (good > 0 &&
                                      remainingBad > 0.0001 &&
                                      (bad - remainingBad).abs() > 0.0001)
                                    _helperPill(
                                      'Remaining ${_fmtKg(remainingBad)} kg as bad',
                                      () => setState(() {
                                        _bad.text = _fmtKg(remainingBad);
                                      }),
                                    ),
                                ],
                              ),
                            ],
                            if (over)
                              Padding(
                                padding: const EdgeInsets.only(top: 8, left: 4),
                                child: Text(
                                  'Good + bad (${used.toStringAsFixed(2)} kg) is more than the weigh-in '
                                  '(${weigh.toStringAsFixed(2)} kg).',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: FinColors.danger,
                                  ),
                                ),
                              )
                            else if (weigh > 0 && gap > 0.0001)
                              Padding(
                                padding: const EdgeInsets.only(top: 8, left: 4),
                                child: Text(
                                  'Unaccounted: ${gap.toStringAsFixed(2)} kg (dirt, soil, etc.)',
                                  style: FinText.meta,
                                ),
                              ),
                            const SizedBox(height: FinSpace.x12),
                            _numField(
                              _price,
                              'Price per kg (good quality) *',
                              prefix: '₱ ',
                              validator: (v) {
                                final x = double.tryParse(v ?? '');
                                return (x == null || x <= 0)
                                    ? 'Enter the price per kg'
                                    : null;
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: FinSpace.x12),

                      // ---- Live total (display only; the server calculates the saved total)
                      Container(
                        padding: const EdgeInsets.all(FinSpace.x16),
                        decoration: BoxDecoration(
                          color: FinColors.blueSoft,
                          borderRadius: BorderRadius.circular(FinRadius.group),
                          border: Border.all(
                            color: FinColors.blue.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Total price',
                                  style: FinText.rowTitle.copyWith(
                                    color: FinColors.navy,
                                  ),
                                ),
                                Money(
                                  '₱${total.toStringAsFixed(2)}',
                                  style: FinText.moneyBig.copyWith(
                                    color: FinColors.blue,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${good.toStringAsFixed(2)} kg good × ₱${price.toStringAsFixed(2)}. '
                              'Bad kilos are recorded but not bought.',
                              style: FinText.meta.copyWith(
                                color: FinColors.navy.withValues(alpha: 0.75),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: FinSpace.x12),

                      // ---- Card 3: Photos & Remarks
                      _formCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextFormField(
                              controller: _remarks,
                              enabled: !_busy,
                              maxLines: 2,
                              style: FinText.body,
                              decoration: finInputDecoration(
                                label: 'Remarks (optional)',
                                icon: Icons.notes_outlined,
                              ),
                            ),
                            const SizedBox(height: FinSpace.x16),
                            _photoSection(),
                          ],
                        ),
                      ),
                      const SizedBox(height: FinSpace.x20),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _busy ? null : _submit,
                          icon: _busy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.check),
                          label: Text(
                            _busy ? 'Saving...' : 'Save entry',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: FinColors.blue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(FinRadius.row),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: FinSpace.x16),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
