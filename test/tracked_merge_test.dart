import 'package:flutter_test/flutter_test.dart';
import 'package:foodbasket_mobile/models/models.dart';

Map<String, dynamic> _row({required bool limited}) => {
      'id': 'ord-abc123',
      'order_number': 'MB-ABJ-1A2B3C4D',
      'created_at': '2026-12-21T10:00:00Z',
      if (!limited) ...{
        'customer_name': 'Ada',
        'customer_phone': '08030000000',
        'customer_email': 'ada@example.com',
        'delivery_address': '12 Example Street',
        'delivery_pin': '4821',
      },
      'district': 'Wuse',
      'subtotal': 5000,
      'delivery_fee': 0,
      'total': 5000,
      'payment_status': 'pending',
      'order_status': limited ? 'out_for_delivery' : 'order_received',
      'order_items': [],
      'status_history': [],
      'limited': limited,
    };

void main() {
  test('a status-only order keeps the details the app already has', () {
    final full = OrderModel.fromDb(_row(limited: false));
    final limited = OrderModel.fromDb(_row(limited: true));
    expect(limited.isLimited, isTrue);
    expect(limited.customerPhone, isEmpty);

    final merged = limited.mergedWith(full);
    expect(merged.orderStatus, 'out_for_delivery');
    expect(merged.customerPhone, '08030000000');
    expect(merged.customerEmail, 'ada@example.com');
    expect(merged.deliveryPin, '4821');
    expect(merged.isLimited, isFalse);
  });

  test('a full order is used as-is', () {
    final full = OrderModel.fromDb(_row(limited: false));
    expect(full.isLimited, isFalse);
    expect(identical(full.mergedWith(null), full), isTrue);
  });
}
