import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../config/app_config.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/security_utils.dart';
import '../widgets/location_picker_sheet.dart';

class _DraftListItem {
  final String id;
  final TextEditingController nameController;
  final TextEditingController qtyController;
  final TextEditingController notesController;
  String unit = 'paint bucket';

  _DraftListItem({
    required this.id,
    String name = '',
    String qty = '1',
    String notes = '',
  })  : nameController = TextEditingController(text: name),
        qtyController = TextEditingController(text: qty),
        notesController = TextEditingController(text: notes);

  void dispose() {
    nameController.dispose();
    qtyController.dispose();
    notesController.dispose();
  }
}

class CustomListScreen extends StatefulWidget {
  final AppState state;

  const CustomListScreen({super.key, required this.state});

  @override
  State<CustomListScreen> createState() => _CustomListScreenState();
}

class _CustomListScreenState extends State<CustomListScreen> {
  static const List<String> _units = [
    'paint bucket',
    'derica',
    'tuber',
    'kg',
    'bag',
    'bunch',
    'basket',
    'litre',
    'pieces',
    'pack',
  ];

  final _formKey = GlobalKey<FormState>();
  final List<_DraftListItem> _items = [_DraftListItem(id: 'row-1')];

  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _instructionsCtrl = TextEditingController();

  bool _locationConfirmed = false;
  bool _isSubmitting = false;
  bool _isProcessingPhoto = false;
  String? _sanitizedPhotoDataUrl;
  Uint8List? _previewPhotoBytes;
  String? _submittedRequestNumber;

  @override
  void initState() {
    super.initState();
    _syncProfileControllers(widget.state.customerProfile, overwrite: true);
    widget.state.addListener(_onStateChanged);
  }

  void _onStateChanged() {
    if (!mounted) return;
    _syncProfileControllers(widget.state.customerProfile, overwrite: false);
  }

  void _syncProfileControllers(CustomerProfile? p, {bool overwrite = false}) {
    if (p == null) return;
    if (overwrite || _nameCtrl.text.trim().isEmpty) _nameCtrl.text = p.name;
    if (overwrite || _phoneCtrl.text.trim().isEmpty) _phoneCtrl.text = p.phone;
    if (overwrite || _emailCtrl.text.trim().isEmpty) _emailCtrl.text = p.email;
    if (overwrite || _addressCtrl.text.trim().isEmpty) _addressCtrl.text = p.address;
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    for (final row in _items) {
      row.dispose();
    }
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    _instructionsCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickListPhoto(ImageSource source) async {
    setState(() => _isProcessingPhoto = true);
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: source, imageQuality: 85);
      if (picked == null) return;
      final rawBytes = await picked.readAsBytes();
      final result = SecurityUtils.sanitizeStorefrontPhoto(rawBytes);
      if (!mounted) return;
      if (!result.ok || result.dataUrl == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.error ?? 'Photo could not be verified.')),
        );
        return;
      }
      setState(() {
        _sanitizedPhotoDataUrl = result.dataUrl;
        _previewPhotoBytes = rawBytes;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Photo verified, compressed & EXIF-stripped.')),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not access camera or photo library.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessingPhoto = false);
    }
  }

  void _addRow() {
    setState(() {
      _items.add(_DraftListItem(id: 'row-${DateTime.now().microsecondsSinceEpoch}'));
    });
  }

  void _removeRow(int index) {
    if (_items.length <= 1) return;
    setState(() {
      final removed = _items.removeAt(index);
      removed.dispose();
    });
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_locationConfirmed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please confirm your Abuja delivery location before submitting.')),
      );
      return;
    }

    final validRows = _items.where((r) => r.nameController.text.trim().isNotEmpty).toList();
    if (validRows.isEmpty && _sanitizedPhotoDataUrl == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add at least one foodstuff item or attach a photo of your list.')),
      );
      return;
    }

    for (final row in validRows) {
      if (!SecurityUtils.isValidPositiveQuantity(row.qtyController.text)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Quantity for "${row.nameController.text.trim()}" must be a positive number (e.g. 1, 2, 1.5, or 1/2).',
            ),
          ),
        );
        return;
      }
    }

    setState(() => _isSubmitting = true);
    final payloadItems = validRows.isNotEmpty
        ? validRows
            .map(
              (r) => {
                'id': r.id,
                'foodstuffName': SecurityUtils.sanitizePlainText(r.nameController.text, maxLength: 140),
                'quantity': r.qtyController.text.trim(),
                'unit': r.unit,
                'notes': SecurityUtils.sanitizePlainText(r.notesController.text, maxLength: 200),
              },
            )
            .toList()
        : [
            {
              'id': 'photo-item-1',
              'foodstuffName': 'Handwritten List Photo (See Attached Image)',
              'quantity': '1',
              'unit': 'pack',
              'notes': 'Transcribe from attached customer photo',
            },
          ];

    final profile = CustomerProfile(
      name: _nameCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      email: _emailCtrl.text.trim().toLowerCase(),
      address: _addressCtrl.text.trim(),
      district: widget.state.selectedDistrict.name,
    );

    final res = await widget.state.submitCustomList(
      customer: profile,
      items: payloadItems,
      additionalInstructions: _instructionsCtrl.text.trim(),
      sanitizedPhotoDataUrl: _sanitizedPhotoDataUrl,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (!res.ok || res.request == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res.error ?? 'Could not submit your list right now.')),
      );
      return;
    }

    setState(() {
      _submittedRequestNumber = res.request!.requestNumber;
      _sanitizedPhotoDataUrl = null;
      _previewPhotoBytes = null;
      _locationConfirmed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_submittedRequestNumber != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.check_circle, size: 48, color: AppColors.statusSuccess),
                  const SizedBox(height: 12),
                  const Text(
                    'Shopping List Received!',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: AppColors.ink),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Reference: $_submittedRequestNumber',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.brand),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Our Abuja shopper team is reviewing your items now. You will receive an itemized quote to approve before paying.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: AppColors.inkSecondary, height: 1.45),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {
                        setState(() => _submittedRequestNumber = null);
                        widget.state.setTab(3);
                      },
                      child: const Text('Track My List & Quote'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: () => setState(() => _submittedRequestNumber = null),
                    child: const Text('Send Another List'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Send Custom Shopping List',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Snap a photo of your handwritten list or type your foodstuffs below. You review and approve the itemized quote before paying.',
              style: TextStyle(fontSize: 14, color: AppColors.inkSecondary, height: 1.45),
            ),
            const SizedBox(height: 16),

            // Photo Upload Card (Camera or Gallery)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Attach Handwritten List Photo (Optional)',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.ink),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'JPEG, PNG, or WebP · Auto-compressed & private',
                      style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
                    ),
                    const SizedBox(height: 12),
                    if (_previewPhotoBytes != null) ...[
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.memory(
                              _previewPhotoBytes!,
                              height: 170,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            top: 8,
                            right: 8,
                            child: IconButton.filled(
                              style: IconButton.styleFrom(backgroundColor: AppColors.ink),
                              onPressed: () => setState(() {
                                _previewPhotoBytes = null;
                                _sanitizedPhotoDataUrl = null;
                              }),
                              icon: const Icon(Icons.close, size: 18, color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _isProcessingPhoto ? null : () => _pickListPhoto(ImageSource.camera),
                            icon: const Icon(Icons.camera_alt_outlined, size: 18),
                            label: const Text('Camera'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _isProcessingPhoto ? null : () => _pickListPhoto(ImageSource.gallery),
                            icon: const Icon(Icons.photo_library_outlined, size: 18),
                            label: const Text('Gallery'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Typed Foodstuff Rows
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Foodstuff Items',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.ink),
                ),
                TextButton.icon(
                  onPressed: _addRow,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add Item'),
                ),
              ],
            ),
            ...List.generate(_items.length, (i) {
              final row = _items[i];
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: row.nameController,
                                decoration: InputDecoration(
                                  labelText: 'Foodstuff #${i + 1}',
                                  hintText: 'e.g. Benue Yam, Egusi, Crayfish',
                                ),
                              ),
                            ),
                            if (_items.length > 1)
                              IconButton(
                                onPressed: () => _removeRow(i),
                                icon: const Icon(Icons.delete_outline, color: AppColors.statusDanger),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            SizedBox(
                              width: 100,
                              child: TextFormField(
                                controller: row.qtyController,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                onChanged: (val) {
                                  final clean = SecurityUtils.sanitizeQuantityInput(val);
                                  if (clean != val) {
                                    row.qtyController.value = TextEditingValue(
                                      text: clean,
                                      selection: TextSelection.collapsed(offset: clean.length),
                                    );
                                  }
                                },
                                decoration: const InputDecoration(
                                  labelText: 'Qty *',
                                  hintText: '1',
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                initialValue: row.unit,
                                isExpanded: true,
                                decoration: const InputDecoration(labelText: 'Unit'),
                                items: _units
                                    .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                                    .toList(),
                                onChanged: (val) {
                                  if (val != null) setState(() => row.unit = val);
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: row.notesController,
                          decoration: const InputDecoration(
                            labelText: 'Quality / Shopper Note (Optional)',
                            hintText: 'e.g. Dry sweet tubers, sand-free crayfish',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),

            const SizedBox(height: 16),
            const Text(
              'Your Abuja Delivery Details',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.ink),
            ),
            const SizedBox(height: 10),

            // Location Picker Button (No fixed prices)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => showLocationPickerSheet(context, widget.state),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.lineStrong),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.location_on_outlined, size: 18, color: AppColors.brand),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Abuja Area: ${widget.state.selectedDistrict.name} (${widget.state.selectedDistrict.zone})',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.ink),
                      ),
                    ),
                    const Icon(Icons.keyboard_arrow_down, color: AppColors.inkMuted),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Full Name *'),
              validator: (v) => (v == null || v.trim().length < 2) ? 'Enter your name' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone / WhatsApp Number *'),
              validator: (v) => (v == null || v.trim().length < 9) ? 'Enter a valid phone number' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email Address *'),
              validator: (v) => (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _addressCtrl,
              decoration: const InputDecoration(
                labelText: 'Abuja Street Address / Estate *',
                hintText: 'e.g. House 12, 4th Avenue, Gwarinpa',
              ),
              onChanged: (val) {
                final inferred = AppConfig.inferDistrictFromAddress(val);
                if (inferred != null && inferred.id != widget.state.selectedDistrict.id) {
                  widget.state.confirmDistrict(inferred);
                }
              },
              validator: (v) => (v == null || v.trim().length < 5) ? 'Enter your delivery address' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _instructionsCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Additional Shopper Instructions (Optional)',
                hintText: 'Preferred delivery time or substitution notes...',
              ),
            ),
            const SizedBox(height: 12),

            // Required Location Confirmation Checkbox
            CheckboxListTile(
              value: _locationConfirmed,
              onChanged: (val) => setState(() => _locationConfirmed = val ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              tileColor: AppColors.subtle,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: const BorderSide(color: AppColors.line),
              ),
              title: Text(
                'I confirm my Abuja delivery location is ${widget.state.selectedDistrict.name} and my address above is accurate. Delivery is free on orders from ${SecurityUtils.formatNaira(widget.state.minOrder)}.',
                style: const TextStyle(fontSize: 13, color: AppColors.ink, height: 1.4),
              ),
            ),
            const SizedBox(height: 16),

            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _isSubmitting ? null : _handleSubmit,
                child: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Submit List for Free Quotation'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
