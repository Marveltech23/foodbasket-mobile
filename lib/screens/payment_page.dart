import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../config/app_config.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/security_utils.dart';
import '../utils/support_chat.dart';

/// Opens Paystack for an unpaid order. Returns true once the payment is
/// confirmed by our server.
Future<bool> payForOrder(BuildContext context, AppState state, OrderModel order) async {
  final paid = await Navigator.of(context).push<bool>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => PaymentPage(state: state, order: order),
    ),
  );
  return paid == true;
}

enum _Phase { opening, checkout, confirming, notCompleted, paid, review }

/// 1. The server (paystack-init) starts the payment, for the amount in the database.
/// 2. Paystack's own page opens inside the app.
/// 3. The server (verify-paystack) confirms the money with Paystack before the
///    order counts as paid. The webhook and a 5-minute check do the same, so a
///    late bank transfer is never lost.
class PaymentPage extends StatefulWidget {
  final AppState state;
  final OrderModel order;

  const PaymentPage({super.key, required this.state, required this.order});

  @override
  State<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends State<PaymentPage> {
  static const _checkDelays = [0, 4, 6, 8, 10, 15, 20, 30, 30, 60];

  _Phase _phase = _Phase.opening;
  String _detail = '';
  WebViewController? _controller;
  bool _pageLoading = true;

  /// Changes with every attempt, so answers for an older attempt are ignored.
  int _attempt = 0;
  String? _reference;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _attempt++;
    super.dispose();
  }

  static bool _isPaystack(Uri uri) {
    final host = uri.host.toLowerCase();
    return uri.scheme == 'https' && (host == 'paystack.com' || host.endsWith('.paystack.com'));
  }

  Future<void> _start() async {
    final id = ++_attempt;
    setState(() {
      _phase = _Phase.opening;
      _detail = '';
      _pageLoading = true;
    });
    final res = await widget.state.startPayment(widget.order);
    if (!mounted || _attempt != id) return;
    final url = Uri.tryParse(res.checkoutUrl ?? '');
    if (!res.ok || res.reference == null || url == null || !_isPaystack(url)) {
      setState(() {
        _phase = _Phase.notCompleted;
        _detail = res.error ?? 'We could not start the payment. Please try again shortly.';
      });
      return;
    }
    _reference = res.reference;
    final redirect = Uri.parse(res.redirectUrl ?? 'https://getfoodbasket.com/payment-complete');

    // Paystack sends the customer to our page when they finish or cancel.
    bool handleReturn(String address) {
      final uri = Uri.tryParse(address);
      if (uri == null || uri.host != redirect.host || uri.path != redirect.path) return false;
      _leaveCheckout(id, finished: uri.queryParameters['cancelled'] != '1');
      return true;
    }

    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            if (handleReturn(request.url)) return NavigationDecision.prevent;
            // Banks open their own https pages for card checks.
            final scheme = Uri.tryParse(request.url)?.scheme;
            return scheme == 'https' || scheme == 'about'
                ? NavigationDecision.navigate
                : NavigationDecision.prevent;
          },
          onPageStarted: handleReturn,
          onPageFinished: (_) {
            if (mounted) setState(() => _pageLoading = false);
          },
        ),
      )
      ..loadRequest(url);
    setState(() {
      _controller = controller;
      _phase = _Phase.checkout;
    });
  }

  void _leaveCheckout(int id, {required bool finished}) {
    if (!mounted || _attempt != id || _phase != _Phase.checkout) return;
    setState(() {
      _controller = null;
      _phase = finished ? _Phase.confirming : _Phase.notCompleted;
    });
    _keepChecking(id, _reference!);
  }

  /// Asks for about three minutes, even after a closed window: a bank transfer
  /// may still arrive. After that the server continues by itself for 24 hours.
  Future<void> _keepChecking(int id, String reference) async {
    for (final delay in _checkDelays) {
      await Future<void>.delayed(Duration(seconds: delay));
      if (!mounted || _attempt != id) return;
      final res = await widget.state.verifyPayment(reference: reference, orderId: widget.order.id);
      if (!mounted || _attempt != id) return;
      final next = switch (res.status) {
        'paid' => _Phase.paid,
        'review' => _Phase.review,
        'failed' => _Phase.notCompleted,
        _ => null,
      };
      if (next != null) {
        setState(() => _phase = next);
        return;
      }
    }
  }

  void _close() => Navigator.of(context).pop(_phase == _Phase.paid);

  @override
  Widget build(BuildContext context) {
    final inCheckout = _phase == _Phase.checkout;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        inCheckout ? _leaveCheckout(_attempt, finished: false) : _close();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('Pay ${SecurityUtils.formatNaira(widget.order.total)}'),
          leading: IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'Close payment',
            onPressed: () => inCheckout ? _leaveCheckout(_attempt, finished: false) : _close(),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(24),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Order ${widget.order.orderNumber} · Secured by Paystack',
                style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
              ),
            ),
          ),
        ),
        body: inCheckout
            ? Stack(
                children: [
                  WebViewWidget(controller: _controller!),
                  if (_pageLoading) const Center(child: CircularProgressIndicator()),
                ],
              )
            : SafeArea(child: _buildStatus(context)),
      ),
    );
  }

  Widget _buildStatus(BuildContext context) {
    if (_phase == _Phase.opening) return const Center(child: CircularProgressIndicator());
    final (icon, color, title, text) = switch (_phase) {
      _Phase.paid => (
          Icons.check_circle_outline,
          AppColors.statusSuccess,
          'Payment confirmed',
          'We received ${SecurityUtils.formatNaira(widget.order.total)}. '
              'Your delivery day is ${AppConfig.getDeliverySchedule().nextLabel}.',
        ),
      _Phase.confirming => (
          Icons.schedule,
          AppColors.statusWarning,
          'Confirming your payment',
          "We're confirming your payment. If your bank has debited you, please don't pay again. "
              "We'll update this page once it's confirmed.",
        ),
      _Phase.review => (
          Icons.info_outline,
          AppColors.statusWarning,
          'We are checking your payment',
          "We received a payment that needs checking. Please don't pay again. Chat with us and we'll sort it out.",
        ),
      _ => (
          Icons.error_outline,
          AppColors.statusDanger,
          "Payment didn't go through",
          '${_detail.isEmpty ? 'Your basket is saved, so you can try again.' : _detail}\n\n'
              "If your bank debited you, don't pay again. Chat with us and we'll check it.",
        ),
    };
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
      children: [
        Icon(icon, size: 56, color: color),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: AppColors.ink),
        ),
        const SizedBox(height: 8),
        Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, height: 1.45, color: AppColors.inkSecondary),
        ),
        const SizedBox(height: 28),
        if (_phase == _Phase.paid) FilledButton(onPressed: _close, child: const Text('Track my order')),
        if (_phase == _Phase.notCompleted) ...[
          FilledButton(onPressed: _start, child: const Text('Try again')),
          const SizedBox(height: 10),
        ],
        if (_phase != _Phase.paid)
          OutlinedButton.icon(
            onPressed: () => openSupportChat(context, orderNumber: widget.order.orderNumber),
            icon: const Icon(Icons.chat_outlined, size: 18),
            label: const Text('Chat with support'),
          ),
      ],
    );
  }
}
