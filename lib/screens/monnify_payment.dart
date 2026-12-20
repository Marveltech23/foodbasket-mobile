import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/security_utils.dart';

/// Outcome of a payment attempt, so callers can decide what to show next.
enum MonnifyPaymentOutcome { paid, pending, cancelled, failed }

/// Pays for an unpaid order with Monnify (card, bank transfer or USSD).
///
/// 1. The server (monnify-init) checks the order and opens a Monnify checkout
///    for the amount stored in the database.
/// 2. Monnify's secure page opens inside the app.
/// 3. When the customer finishes, the server (verify-monnify) confirms the
///    payment with Monnify before the order is marked paid. Monnify's webhook
///    also confirms it independently, so a bank transfer that arrives later
///    still marks the order paid.
Future<MonnifyPaymentOutcome> payForOrderWithMonnify(
  BuildContext context,
  AppState state,
  OrderModel order,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);

  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const Center(child: CircularProgressIndicator()),
  );
  final start = await state.startMonnifyPayment(order);
  navigator.pop(); // loading dialog

  if (!start.ok || start.checkoutUrl == null || start.reference == null) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '${start.error ?? 'Online payment is not available right now.'} '
          'Your order is saved — you can pay from My Orders.',
        ),
      ),
    );
    return MonnifyPaymentOutcome.failed;
  }

  final finished = await navigator.push<bool>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => MonnifyCheckoutPage(
        checkoutUrl: start.checkoutUrl!,
        redirectUrl: start.redirectUrl ?? 'https://getfoodbasket.com/payment-complete',
        orderNumber: order.orderNumber,
        amount: order.total,
      ),
    ),
  );

  // Even if the customer closed the page, check with the server: a transfer
  // may already have gone through.
  final verify = await state.verifyMonnifyPayment(
    reference: start.reference!,
    orderId: order.id,
  );

  if (verify.status == 'paid') {
    messenger.showSnackBar(
      SnackBar(content: Text('Payment confirmed for order ${order.orderNumber}. We\'re on it!')),
    );
    return MonnifyPaymentOutcome.paid;
  }
  if (verify.status == 'pending' && finished == true) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'Payment is being confirmed. Bank transfers can take a few minutes — '
          'your order will update automatically.',
        ),
      ),
    );
    return MonnifyPaymentOutcome.pending;
  }
  if (finished != true) {
    messenger.showSnackBar(
      SnackBar(
        content: Text('Payment not completed. Your order ${order.orderNumber} is saved — tap "Pay now" in My Orders anytime.'),
      ),
    );
    return MonnifyPaymentOutcome.cancelled;
  }
  messenger.showSnackBar(
    SnackBar(content: Text(verify.error ?? 'We could not confirm this payment. Please contact support.')),
  );
  return MonnifyPaymentOutcome.failed;
}

/// Shows Monnify's hosted checkout. Pops with `true` once Monnify sends the
/// customer to our redirect URL (payment finished), or `false` if closed.
class MonnifyCheckoutPage extends StatefulWidget {
  final String checkoutUrl;
  final String redirectUrl;
  final String orderNumber;
  final int amount;

  const MonnifyCheckoutPage({
    super.key,
    required this.checkoutUrl,
    required this.redirectUrl,
    required this.orderNumber,
    required this.amount,
  });

  @override
  State<MonnifyCheckoutPage> createState() => _MonnifyCheckoutPageState();
}

class _MonnifyCheckoutPageState extends State<MonnifyCheckoutPage> {
  late final WebViewController _controller;
  bool _loading = true;
  bool _done = false;

  bool _isRedirect(String url) => url.startsWith(widget.redirectUrl);

  bool _isAllowedHost(Uri uri) {
    final host = uri.host.toLowerCase();
    return uri.scheme == 'https' &&
        (host == 'monnify.com' || host.endsWith('.monnify.com'));
  }

  void _finish(bool completed) {
    if (_done || !mounted) return;
    _done = true;
    Navigator.of(context).pop(completed);
  }

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            if (_isRedirect(request.url)) {
              _finish(true);
              return NavigationDecision.prevent;
            }
            final uri = Uri.tryParse(request.url);
            // Stay on Monnify's checkout (and the bank pages it opens for card
            // 3-D Secure). Block anything that is not https.
            if (uri == null || uri.scheme != 'https') return NavigationDecision.prevent;
            return NavigationDecision.navigate;
          },
          onPageStarted: (url) {
            if (_isRedirect(url)) _finish(true);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
        ),
      );
    final start = Uri.tryParse(widget.checkoutUrl);
    if (start != null && _isAllowedHost(start)) {
      _controller.loadRequest(start);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _finish(false));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Pay ${SecurityUtils.formatNaira(widget.amount)}'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Close payment',
          onPressed: () => _finish(false),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(22),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.lock_outline, size: 13, color: AppColors.inkMuted),
                const SizedBox(width: 4),
                Text(
                  'Order ${widget.orderNumber} · Secured by Monnify',
                  style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
                ),
              ],
            ),
          ),
        ),
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_loading) const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}
