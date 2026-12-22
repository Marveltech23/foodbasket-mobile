import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_config.dart';

/// Opens live chat (tawk.to), or WhatsApp until live chat is set up.
/// Only the order number is ever shared.
Future<void> openSupportChat(BuildContext context, {String? orderNumber}) async {
  final messenger = ScaffoldMessenger.of(context);
  final message = orderNumber == null
      ? 'Hello Food Basket! I need help with my order.'
      : 'Hello Food Basket! I need help with the payment for order #$orderNumber.';
  final uri = AppConfig.liveChatUri ??
      Uri.https('wa.me', '/${AppConfig.supportWhatsAppDigits}', {'text': message});
  var opened = false;
  try {
    opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    // Handled below.
  }
  if (!opened) {
    messenger.showSnackBar(
      const SnackBar(content: Text('Could not open the chat. Please call ${AppConfig.supportPhoneDisplay}.')),
    );
  }
}
