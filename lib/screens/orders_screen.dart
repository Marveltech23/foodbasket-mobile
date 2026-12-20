import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_config.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/security_utils.dart';
import 'monnify_payment.dart';

class OrdersScreen extends StatefulWidget {
  final AppState state;

  const OrdersScreen({super.key, required this.state});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  bool _showRestoreForm = false;

  static const List<({String key, String label})> _orderSteps = [
    (key: 'order_received', label: 'Received'),
    (key: 'payment_confirmed', label: 'Paid'),
    (key: 'shopping_in_progress', label: 'Shopping'),
    (key: 'checked_and_packed', label: 'Packed'),
    (key: 'out_for_delivery', label: 'Dispatched'),
    (key: 'delivered', label: 'Delivered'),
  ];

  @override
  void initState() {
    super.initState();
    _syncControllers(widget.state.customerProfile);
    widget.state.addListener(_onStateChanged);
  }

  void _onStateChanged() {
    if (!mounted) return;
    _syncControllers(widget.state.customerProfile);
  }

  void _syncControllers(CustomerProfile? p) {
    if (p == null) return;
    if (_phoneCtrl.text.trim().isEmpty) _phoneCtrl.text = p.phone;
    if (_emailCtrl.text.trim().isEmpty) _emailCtrl.text = p.email;
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _launchCall(String phone) async {
    final digits = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    final uri = Uri(scheme: 'tel', path: digits);
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  Future<void> _launchWhatsApp(String phone, String text) async {
    final normalized = SecurityUtils.normalizeNigerianPhoneForWhatsApp(phone);
    final uri = Uri.parse('https://wa.me/$normalized?text=${Uri.encodeComponent(text)}');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _openQuotationSheet(CustomShoppingRequestModel req) {
    final quote = req.quotation;
    if (quote == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        bool busy = false;
        return StatefulBuilder(
          builder: (ctx, setModalState) => SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.lineStrong,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Quotation ${quote.quotationNumber}',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: AppColors.ink),
                  ),
                  Text(
                    'For ${req.requestNumber} · ${req.district}',
                    style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
                  ),
                  const SizedBox(height: 14),
                  Card(
                    child: Column(
                      children: quote.items
                          .map(
                            (it) => ListTile(
                              dense: true,
                              title: Text(
                                it.foodstuffName,
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                              ),
                              subtitle: Text(
                                '${it.quantityQuoted} · ${SecurityUtils.formatNaira(it.unitPrice)} each',
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: Text(
                                SecurityUtils.formatNaira(it.itemSubtotal),
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.subtle,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Foodstuffs Subtotal', style: TextStyle(fontSize: 13)),
                            Text(SecurityUtils.formatNaira(quote.itemsSubtotal),
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Delivery (${req.district})', style: const TextStyle(fontSize: 13)),
                            Text(
                                quote.deliveryFee > 0
                                    ? SecurityUtils.formatNaira(quote.deliveryFee)
                                    : AppConfig.deliveryLineLabel,
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                          ],
                        ),
                        const Divider(height: 18),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Total Payable',
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                            Text(
                              SecurityUtils.formatNaira(quote.totalPayable),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: AppColors.brand,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (quote.staffNotes != null && quote.staffNotes!.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Shopper Note: ${quote.staffNotes}',
                      style: const TextStyle(fontSize: 13, color: AppColors.inkSecondary),
                    ),
                  ],
                  const SizedBox(height: 18),
                  if (quote.status == 'awaiting_customer_approval') ...[
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: busy
                            ? null
                            : () async {
                                final messenger = ScaffoldMessenger.of(context);
                                setModalState(() => busy = true);
                                final res = await widget.state.approveQuotation(req);
                                if (!ctx.mounted) return;
                                setModalState(() => busy = false);
                                Navigator.of(ctx).pop();
                                if (!res.ok || res.order == null) {
                                  messenger.showSnackBar(
                                    SnackBar(content: Text(res.error ?? 'Could not approve quotation.')),
                                  );
                                  return;
                                }
                                if (!mounted) return;
                                await payForOrderWithMonnify(context, widget.state, res.order!);
                              },
                        child: busy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : Text('Approve & Pay · ${SecurityUtils.formatNaira(quote.totalPayable)}'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: busy
                            ? null
                            : () async {
                                setModalState(() => busy = true);
                                await widget.state.declineQuotation(req);
                                if (!ctx.mounted) return;
                                Navigator.of(ctx).pop();
                              },
                        child: const Text('Decline Quotation'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;

    return RefreshIndicator(
      color: AppColors.brand,
      onRefresh: () => state.refreshTrackedActivity(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Orders & Custom Lists',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                  letterSpacing: -0.3,
                ),
              ),
              TextButton.icon(
                onPressed: () => setState(() => _showRestoreForm = !_showRestoreForm),
                icon: const Icon(Icons.history, size: 18),
                label: const Text('Restore'),
              ),
            ],
          ),

          if (_showRestoreForm || (state.orders.isEmpty && state.customRequests.isEmpty)) ...[
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Restore Previous Orders (No Password Needed)',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.ink),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Enter the phone & email you used on web or mobile to sync your orders and quotes.',
                      style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(labelText: 'Phone Number'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(labelText: 'Email Address'),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: state.isSyncingOrders
                            ? null
                            : () async {
                                final res = await state.restoreByPhoneAndEmail(
                                  _phoneCtrl.text,
                                  _emailCtrl.text,
                                );
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(res.message)),
                                );
                                if (res.found) setState(() => _showRestoreForm = false);
                              },
                        child: Text(state.isSyncingOrders ? 'Syncing...' : 'Find My Orders & Lists'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Custom Shopping Lists & Quotations
          if (state.customRequests.isNotEmpty) ...[
            const Text(
              'Custom Shopping Lists',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.ink),
            ),
            const SizedBox(height: 8),
            ...state.customRequests.map((req) {
              final hasReadyQuote =
                  req.quotation != null && req.quotation!.status == 'awaiting_customer_approval';
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              req.requestNumber,
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                            ),
                            _StatusPill(
                              label: req.status.replaceAll('_', ' ').toUpperCase(),
                              highlight: hasReadyQuote,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${req.items.length} item(s) · ${req.district}',
                          style: const TextStyle(fontSize: 13, color: AppColors.inkSecondary),
                        ),
                        if (hasReadyQuote) ...[
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: () => _openQuotationSheet(req),
                              child: Text(
                                'Review Quote · ${SecurityUtils.formatNaira(req.quotation!.totalPayable)}',
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            }),
            const SizedBox(height: 16),
          ],

          // Active & Past Orders (Live Order Tracker)
          if (state.orders.isNotEmpty) ...[
            const Text(
              'Live Order Tracking',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.ink),
            ),
            const SizedBox(height: 8),
            ...state.orders.map((order) {
              final currentStepIdx = _orderSteps.indexWhere((s) => s.key == order.orderStatus);
              final effectiveIdx = currentStepIdx < 0 ? 0 : currentStepIdx;

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              order.orderNumber,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                            ),
                            _StatusPill(
                              label: order.orderStatus.replaceAll('_', ' ').toUpperCase(),
                              highlight: order.orderStatus == 'out_for_delivery',
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          order.deliveryFee > 0
                              ? '${order.district} · Total: ${SecurityUtils.formatNaira(order.total)}'
                              : '${order.district} · ${order.paymentStatus == 'paid' ? 'Paid' : 'To pay'}: ${SecurityUtils.formatNaira(order.total)} (foodstuffs) · Delivery paid to rider',
                          style: const TextStyle(fontSize: 13, color: AppColors.inkSecondary),
                        ),
                        if (order.paymentStatus == 'pending' &&
                            order.orderStatus != 'cancelled' &&
                            order.orderStatus != 'refunded') ...[
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: () => payForOrderWithMonnify(context, widget.state, order),
                              icon: const Icon(Icons.lock_outline, size: 18),
                              label: Text('Pay now · ${SecurityUtils.formatNaira(order.total)}'),
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),

                        // Visual Stage Stepper
                        Row(
                          children: List.generate(_orderSteps.length, (idx) {
                            final done = idx <= effectiveIdx;
                            return Expanded(
                              child: Column(
                                children: [
                                  Container(
                                    height: 4,
                                    margin: const EdgeInsets.symmetric(horizontal: 2),
                                    decoration: BoxDecoration(
                                      color: done ? AppColors.brand : AppColors.line,
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _orderSteps[idx].label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: done ? FontWeight.w600 : FontWeight.w400,
                                      color: done ? AppColors.brand : AppColors.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ),

                        // 4-Digit Delivery PIN Card
                        if (order.deliveryPin != null &&
                            order.deliveryPin!.isNotEmpty &&
                            order.orderStatus != 'delivered') ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: AppColors.brandSoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  '4-Digit Delivery PIN (Share at doorstep)',
                                  style: TextStyle(fontSize: 12, color: AppColors.brand, fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  order.deliveryPin!,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 3,
                                    color: AppColors.brand,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        // Assigned Dispatch Rider Contact
                        if (order.assignedRider != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.subtle,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppColors.line),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.local_shipping_outlined, size: 18, color: AppColors.brand),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Dispatch: ${order.assignedRider!.name}',
                                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                      ),
                                      if (order.assignedRider!.eta != null)
                                        Text(
                                          'ETA: ${order.assignedRider!.eta}',
                                          style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
                                        ),
                                      if (order.deliveryFee <= 0 &&
                                          (order.assignedRider!.riderFare ?? 0) > 0)
                                        Text(
                                          'Delivery fare: pay the rider ${SecurityUtils.formatNaira(order.assignedRider!.riderFare!)} on arrival',
                                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                        ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed: () => _launchCall(order.assignedRider!.phone),
                                  icon: const Icon(Icons.phone_outlined, color: AppColors.brand),
                                  tooltip: 'Call dispatch',
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            }),
          ],

          // Support Footer Card
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Need help with an order?',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                        Text(
                          'Abuja Order Desk · ${AppConfig.supportPhoneDisplay}',
                          style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => _launchCall(AppConfig.supportPhoneRaw),
                    icon: const Icon(Icons.phone_outlined, color: AppColors.brand),
                  ),
                  IconButton(
                    onPressed: () => _launchWhatsApp(
                      AppConfig.supportWhatsAppDigits,
                      'Hello Food Basket Abuja, I need help with my order.',
                    ),
                    icon: const Icon(Icons.chat_outlined, color: AppColors.brand),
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

class _StatusPill extends StatelessWidget {
  final String label;
  final bool highlight;

  const _StatusPill({required this.label, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: highlight ? AppColors.statusWarningBg : AppColors.brandSoft,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: highlight ? AppColors.statusWarning : AppColors.brand,
        ),
      ),
    );
  }
}
