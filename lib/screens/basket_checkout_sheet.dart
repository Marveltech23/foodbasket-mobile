import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../config/app_config.dart';
import 'monnify_payment.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/security_utils.dart';
import '../widgets/location_picker_sheet.dart';

Future<void> showBasketCheckoutSheet(BuildContext context, AppState state) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.canvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => _BasketCheckoutSheet(state: state),
  );
}

class _BasketCheckoutSheet extends StatefulWidget {
  final AppState state;

  const _BasketCheckoutSheet({required this.state});

  @override
  State<_BasketCheckoutSheet> createState() => _BasketCheckoutSheetState();
}

class _BasketCheckoutSheetState extends State<_BasketCheckoutSheet> {
  bool _inCheckoutStep = false;
  bool _locationConfirmed = false;
  bool _riderPaymentAgreed = false;
  bool _isPlacing = false;
  bool _editingDetails = false;
  bool _isLookingUpProfile = false;

  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _landmarkCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _lookupPhoneCtrl = TextEditingController();
  final _lookupEmailCtrl = TextEditingController();
  late String _deliverySlot;

  @override
  void initState() {
    super.initState();
    _syncFromProfile(widget.state.customerProfile, overwrite: true);
    widget.state.addListener(_onStateChanged);
    _deliverySlot = AppConfig.getAbujaOperatingStatus().deliverySlots.first;
  }

  void _onStateChanged() {
    if (!mounted) return;
    _syncFromProfile(widget.state.customerProfile, overwrite: false);
  }

  void _syncFromProfile(CustomerProfile? p, {bool overwrite = false}) {
    if (p == null) return;
    if (overwrite || _nameCtrl.text.trim().isEmpty) _nameCtrl.text = p.name;
    if (overwrite || _phoneCtrl.text.trim().isEmpty) _phoneCtrl.text = p.phone;
    if (overwrite || _emailCtrl.text.trim().isEmpty) _emailCtrl.text = p.email;
    if (overwrite || _addressCtrl.text.trim().isEmpty) _addressCtrl.text = p.address;
    if (overwrite || _landmarkCtrl.text.trim().isEmpty) _landmarkCtrl.text = p.landmark ?? '';
  }

  bool _hasCompleteSavedProfile(CustomerProfile? p) {
    if (p == null) return false;
    return p.name.trim().length >= 2 &&
        p.phone.trim().length >= 9 &&
        p.email.contains('@') &&
        p.address.trim().length >= 5;
  }

  Future<void> _lookupSavedCustomer() async {
    final phone = _lookupPhoneCtrl.text.trim();
    final email = _lookupEmailCtrl.text.trim();
    if (phone.length < 9 || !email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter your phone number and email address to auto-fill.')),
      );
      return;
    }
    setState(() => _isLookingUpProfile = true);
    final res = await widget.state.restoreByPhoneAndEmail(phone, email);
    if (!mounted) return;
    setState(() => _isLookingUpProfile = false);
    if (res.found) {
      _syncFromProfile(widget.state.customerProfile, overwrite: true);
      setState(() => _editingDetails = false);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          res.found
              ? 'Details loaded for ${widget.state.customerProfile?.name ?? 'your account'}!'
              : res.message,
        ),
      ),
    );
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    _landmarkCtrl.dispose();
    _notesCtrl.dispose();
    _lookupPhoneCtrl.dispose();
    _lookupEmailCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitOrder() async {
    final saved = widget.state.customerProfile;
    final usingSavedCard = _hasCompleteSavedProfile(saved) && !_editingDetails;

    if (!usingSavedCard) {
      if (!(_formKey.currentState?.validate() ?? false)) return;
    } else if (_nameCtrl.text.trim().length < 2 ||
        _phoneCtrl.text.trim().length < 9 ||
        !_emailCtrl.text.contains('@') ||
        _addressCtrl.text.trim().length < 5) {
      setState(() => _editingDetails = true);
      return;
    }

    if (!_locationConfirmed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please confirm your Abuja delivery location before placing your order.')),
      );
      return;
    }

    if (!_riderPaymentAgreed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please confirm that you will pay the rider for delivery on arrival.')),
      );
      return;
    }

    setState(() => _isPlacing = true);
    final profile = CustomerProfile(
      name: _nameCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      email: _emailCtrl.text.trim().toLowerCase(),
      address: _addressCtrl.text.trim(),
      district: widget.state.selectedDistrict.name,
      landmark: _landmarkCtrl.text.trim().isEmpty ? null : _landmarkCtrl.text.trim(),
    );

    final combinedNotes = '[Delivery Window: $_deliverySlot]'
        '${_notesCtrl.text.trim().isNotEmpty ? ' — ${_notesCtrl.text.trim()}' : ''}';

    final res = await widget.state.placeOrder(
      customer: profile,
      deliveryInstructions: combinedNotes,
    );

    if (!mounted) return;
    setState(() => _isPlacing = false);

    if (!res.ok || res.order == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res.error ?? 'Unable to place order right now.')),
      );
      return;
    }

    // Pay straight away (Monnify opens on top of this sheet), then show the order.
    await payForOrderWithMonnify(context, widget.state, res.order!);
    if (!mounted) return;
    Navigator.of(context).pop();
    widget.state.setTab(3);
  }

  @override
  Widget build(BuildContext context) {
    final slots = AppConfig.getAbujaOperatingStatus().deliverySlots;
    return AnimatedBuilder(
      animation: widget.state,
      builder: (_, _) {
        final state = widget.state;
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.85,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          builder: (_, scrollCtrl) {
            return SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
                child: Column(
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.lineStrong,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
                      child: Row(
                        children: [
                          if (_inCheckoutStep)
                            IconButton(
                              onPressed: () => setState(() => _inCheckoutStep = false),
                              icon: const Icon(Icons.arrow_back, size: 20),
                            ),
                          Expanded(
                            child: Text(
                              _inCheckoutStep
                                  ? 'Confirm Location & Checkout'
                                  : 'Your Basket (${state.cartItemCount})',
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w600,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(Icons.close, size: 20),
                          ),
                        ],
                      ),
                    ),
                    const Divider(),
                    Expanded(
                      child: state.cart.isEmpty
                          ? const Center(
                              child: Text(
                                'Your basket is empty.',
                                style: TextStyle(fontSize: 15, color: AppColors.inkMuted),
                              ),
                            )
                          : _inCheckoutStep
                              ? _buildCheckoutForm(scrollCtrl, state, slots)
                              : _buildBasketList(scrollCtrl, state),
                    ),
                    if (state.cart.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                        decoration: const BoxDecoration(
                          color: AppColors.surface,
                          border: Border(top: BorderSide(color: AppColors.line)),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Foodstuffs Subtotal', style: TextStyle(fontSize: 13)),
                                Text(
                                  SecurityUtils.formatNaira(state.cartSubtotal),
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Delivery (${state.selectedDistrict.name})',
                                  style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
                                ),
                                const Text(
                                  AppConfig.deliveryLineLabel,
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                onPressed: _isPlacing
                                    ? null
                                    : () {
                                        if (_inCheckoutStep) {
                                          _submitOrder();
                                        } else {
                                          setState(() => _inCheckoutStep = true);
                                        }
                                      },
                                child: _isPlacing
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                      )
                                    : Text(_inCheckoutStep ? 'Place Order & Pay ${SecurityUtils.formatNaira(state.cartSubtotal)}' : 'Proceed to Checkout'),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildBasketList(ScrollController scrollCtrl, AppState state) {
    return ListView.separated(
      controller: scrollCtrl,
      padding: const EdgeInsets.all(16),
      itemCount: state.cart.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, idx) {
        final item = state.cart[idx];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: CachedNetworkImage(
                    imageUrl: item.image,
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                    placeholder: (_, _) => Container(color: AppColors.subtle),
                    errorWidget: (_, _, _) => Container(color: AppColors.subtle),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.productName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                      Text(
                        item.variantName,
                        style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        SecurityUtils.formatNaira(item.lineSubtotal),
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.brand),
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      onPressed: () => state.updateCartQuantity(
                        item.productId,
                        item.variantId,
                        item.quantity - 1,
                      ),
                      icon: const Icon(Icons.remove_circle_outline, size: 22),
                    ),
                    Text('${item.quantity}', style: const TextStyle(fontWeight: FontWeight.w600)),
                    IconButton(
                      onPressed: () => state.updateCartQuantity(
                        item.productId,
                        item.variantId,
                        item.quantity + 1,
                      ),
                      icon: const Icon(Icons.add_circle_outline, size: 22, color: AppColors.brand),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCheckoutForm(ScrollController scrollCtrl, AppState state, List<String> slots) {
    final saved = state.customerProfile;
    final showSavedCard = _hasCompleteSavedProfile(saved) && !_editingDetails;

    return Form(
      key: _formKey,
      child: ListView(
        controller: scrollCtrl,
        padding: const EdgeInsets.all(16),
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => showLocationPickerSheet(context, state),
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
                      'Abuja Location: ${state.selectedDistrict.name} (${state.selectedDistrict.zone})',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const Icon(Icons.keyboard_arrow_down, color: AppColors.inkMuted),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          if (showSavedCard) ...[
            Card(
              color: AppColors.brandSoft,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: AppColors.brand, width: 1),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Row(
                            children: [
                              Icon(Icons.check_circle, size: 18, color: AppColors.brand),
                              SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Saved Delivery Details',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.brand),
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () => setState(() => _editingDetails = true),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text('Edit details'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _nameCtrl.text,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.ink),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_phoneCtrl.text} · ${_emailCtrl.text}',
                      style: const TextStyle(fontSize: 13, color: AppColors.inkSecondary),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_addressCtrl.text}${_landmarkCtrl.text.trim().isNotEmpty ? ' (Near ${_landmarkCtrl.text.trim()})' : ''}',
                      style: const TextStyle(fontSize: 13, color: AppColors.inkSecondary, height: 1.35),
                    ),
                  ],
                ),
              ),
            ),
          ] else ...[
            if (!_hasCompleteSavedProfile(saved)) ...[
              Card(
                color: AppColors.subtle,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Ordered before? Auto-fill your saved details',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.ink),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _lookupPhoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Registered Phone / WhatsApp',
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _lookupEmailCtrl,
                              keyboardType: TextInputType.emailAddress,
                              decoration: const InputDecoration(
                                labelText: 'Email Address',
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: _isLookingUpProfile ? null : _lookupSavedCustomer,
                            child: _isLookingUpProfile
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Text('Auto-Fill'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ] else ...[
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => setState(() => _editingDetails = false),
                  child: const Text('Use saved summary card'),
                ),
              ),
            ],
            TextFormField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Full Name *'),
              validator: (v) => (v == null || v.trim().length < 2) ? 'Enter your name' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone / WhatsApp *'),
              validator: (v) => (v == null || v.trim().length < 9) ? 'Enter a valid phone' : null,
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
              decoration: const InputDecoration(labelText: 'Abuja Street Address / Estate *'),
              validator: (v) => (v == null || v.trim().length < 5) ? 'Enter your street address' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _landmarkCtrl,
              decoration: const InputDecoration(labelText: 'Nearby Landmark (Optional)'),
            ),
          ],
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: slots.contains(_deliverySlot) ? _deliverySlot : slots.first,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Preferred Abuja Delivery Window'),
            items: slots
                .map(
                  (s) => DropdownMenuItem(
                    value: s,
                    child: Text(s, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _deliverySlot = v);
            },
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _notesCtrl,
            decoration: const InputDecoration(labelText: 'Dispatch Instructions (Optional)'),
          ),
          const SizedBox(height: 12),
          CheckboxListTile(
            value: _locationConfirmed,
            onChanged: (v) => setState(() => _locationConfirmed = v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            tileColor: AppColors.subtle,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: const BorderSide(color: AppColors.line),
            ),
            title: Text(
              'I confirm my Abuja delivery location is ${state.selectedDistrict.name} and the address above is accurate for dispatch delivery.',
              style: const TextStyle(fontSize: 13, height: 1.4),
            ),
          ),
          const SizedBox(height: 12),
          Material(
            color: const Color(0xFFFFFBEB),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: const BorderSide(color: Color(0xFFFDE68A)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    AppConfig.deliveryNotice,
                    style: TextStyle(fontSize: 13, height: 1.4),
                  ),
                  CheckboxListTile(
                    value: _riderPaymentAgreed,
                    onChanged: (v) => setState(() => _riderPaymentAgreed = v ?? false),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      AppConfig.deliveryConsent,
                      style: TextStyle(fontSize: 13, height: 1.4, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
