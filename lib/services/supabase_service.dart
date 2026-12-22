import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';
import '../utils/security_utils.dart';

class SupabaseService {
  SupabaseClient get _client => Supabase.instance.client;

  Future<List<CategoryModel>> fetchCategories() async {
    final res = await _client.from('categories').select('*').order('created_at', ascending: true);
    return (res as List<dynamic>)
        .map((row) => CategoryModel.fromDb(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  Future<List<ProductModel>> fetchProducts() async {
    final res = await _client
        .from('products')
        .select('*, product_variants(*)')
        .order('created_at', ascending: false);
    return (res as List<dynamic>)
        .map((row) => ProductModel.fromDb(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  /// The owner's minimum order, or null when it cannot be loaded.
  Future<int?> fetchMinOrder() async {
    try {
      final data = await _client.rpc('get_store_info');
      final value = data is Map ? num.tryParse('${data['minOrder']}') : null;
      return value?.round();
    } catch (_) {
      return null;
    }
  }

  /// Creates an order via the server-authoritative `create_verified_order` RPC
  /// (prices, subtotals, and CSPRNG 4-digit delivery PIN are calculated exclusively on Postgres).
  Future<({bool ok, OrderModel? order, String? error})> createVerifiedOrder({
    required CustomerProfile customer,
    required List<CartItemModel> items,
    required String deliveryInstructions,
    String paymentMethod = 'paystack',
    bool marketingOptIn = true,
  }) async {
    try {
      final data = await _client.rpc(
        'create_verified_order',
        params: {
          'p_customer_name': SecurityUtils.sanitizePlainText(customer.name, maxLength: 120),
          'p_customer_phone': SecurityUtils.sanitizePlainText(customer.phone, maxLength: 40),
          'p_customer_email': SecurityUtils.sanitizePlainText(customer.email, maxLength: 120).toLowerCase(),
          'p_delivery_address': SecurityUtils.sanitizePlainText(customer.address, maxLength: 300),
          'p_district': customer.district,
          'p_landmark': customer.landmark != null && customer.landmark!.trim().isNotEmpty
              ? SecurityUtils.sanitizePlainText(customer.landmark!, maxLength: 150)
              : null,
          'p_delivery_instructions': deliveryInstructions.trim().isNotEmpty
              ? SecurityUtils.sanitizePlainText(deliveryInstructions, maxLength: 400)
              : null,
          'p_payment_method': paymentMethod,
          'p_marketing_opt_in': marketingOptIn,
          'p_items': items
              .map(
                (it) => {
                  'product_id': it.productId,
                  'variant_id': it.variantId,
                  'quantity': it.quantity.clamp(1, 500),
                  'instructions': it.specialInstructions != null && it.specialInstructions!.trim().isNotEmpty
                      ? SecurityUtils.sanitizePlainText(it.specialInstructions!, maxLength: 250)
                      : null,
                },
              )
              .toList(),
        },
      );

      if (data is Map) {
        return (ok: true, order: OrderModel.fromDb(Map<String, dynamic>.from(data)), error: null);
      }
      return (ok: false, order: null, error: 'Unable to confirm order from server. Please try again.');
    } catch (err) {
      return (ok: false, order: null, error: _friendlyError(err));
    }
  }

  /// Submits a custom shopping list (typed items and/or sanitized handwritten photo)
  /// complying with the strict RLS `Customer Insert Requests` policy.
  Future<({bool ok, CustomShoppingRequestModel? request, String? error})> submitCustomRequest({
    required CustomerProfile customer,
    required List<Map<String, dynamic>> items,
    String? additionalInstructions,
    String? sanitizedPhotoDataUrl,
  }) async {
    try {
      final id = SecurityUtils.generateSecureId('req', byteLength: 8);
      final reqNum = 'REQ-ABJ-${SecurityUtils.generateSecureId('', byteLength: 3).toUpperCase()}';
      final nowIso = DateTime.now().toIso8601String();

      final payload = {
        'id': id,
        'request_number': reqNum,
        'created_at': nowIso,
        'customer_name': SecurityUtils.sanitizePlainText(customer.name, maxLength: 120),
        'phone': SecurityUtils.sanitizePlainText(customer.phone, maxLength: 40),
        'email': SecurityUtils.sanitizePlainText(customer.email, maxLength: 120).toLowerCase(),
        'delivery_address': SecurityUtils.sanitizePlainText(customer.address, maxLength: 300),
        'district': customer.district,
        'additional_instructions': additionalInstructions != null && additionalInstructions.trim().isNotEmpty
            ? SecurityUtils.sanitizePlainText(additionalInstructions, maxLength: 500)
            : null,
        'attached_photo_url': sanitizedPhotoDataUrl,
        'items': items,
        'status': 'submitted',
        'status_history': [
          {
            'status': 'submitted',
            'timestamp': nowIso,
            'note': 'Custom shopping list submitted via Food Basket mobile app (${items.length} items).',
          },
        ],
      };

      await _client.from('custom_shopping_requests').insert(payload);

      // Register in customer CRM (best effort, never blocks submission)
      try {
        await _client.rpc(
          'upsert_customer_from_activity',
          params: {
            'p_name': payload['customer_name'],
            'p_phone': payload['phone'],
            'p_email': payload['email'],
            'p_district': customer.district,
            'p_address': payload['delivery_address'],
            'p_landmark': customer.landmark,
            'p_delivery_instructions': payload['additional_instructions'],
            'p_order_amount': 0,
            'p_is_order': false,
            'p_is_custom_list': true,
            'p_marketing_opt_in': true,
            'p_source': 'custom_list',
          },
        );
      } catch (_) {}

      return (
        ok: true,
        request: CustomShoppingRequestModel.fromDb(payload),
        error: null,
      );
    } catch (err) {
      return (ok: false, request: null, error: _friendlyError(err));
    }
  }

  Future<List<OrderModel>> fetchTrackedOrders(List<String> identifiers, {List<String> phones = const []}) async {
    if (identifiers.isEmpty) return const [];
    final data = await _client.rpc(
      'get_tracked_orders',
      // Migration 007: personal details come back only with the owner's phone.
      params: {
        'p_identifiers': identifiers.take(25).toList(),
        'p_phones': phones.take(5).toList(),
      },
    );
    if (data is! List) return const [];
    return data.map((e) => OrderModel.fromDb(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<List<CustomShoppingRequestModel>> fetchTrackedCustomRequests(List<String> identifiers, {List<String> phones = const []}) async {
    if (identifiers.isEmpty) return const [];
    final data = await _client.rpc(
      'get_tracked_custom_requests',
      // Migration 007: personal details come back only with the owner's phone.
      params: {
        'p_identifiers': identifiers.take(25).toList(),
        'p_phones': phones.take(5).toList(),
      },
    );
    if (data is! List) return const [];
    return data
        .map((e) => CustomShoppingRequestModel.fromDb(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<({bool found, CustomerProfile? profile, List<OrderModel> orders, List<CustomShoppingRequestModel> requests, String? error})>
      restoreCustomerHistory(String phone, String email) async {
    try {
      final data = await _client.rpc(
        'restore_customer_history',
        params: {
          'p_phone': SecurityUtils.sanitizePlainText(phone, maxLength: 40),
          'p_email': SecurityUtils.sanitizePlainText(email, maxLength: 120).toLowerCase(),
        },
      );
      if (data is! Map) {
        return (found: false, profile: null, orders: const <OrderModel>[], requests: const <CustomShoppingRequestModel>[], error: null);
      }
      final map = Map<String, dynamic>.from(data);
      final rawOrders = (map['orders'] as List<dynamic>? ?? [])
          .map((e) => OrderModel.fromDb(Map<String, dynamic>.from(e as Map)))
          .toList();
      final rawReqs = (map['custom_requests'] as List<dynamic>? ?? [])
          .map((e) => CustomShoppingRequestModel.fromDb(Map<String, dynamic>.from(e as Map)))
          .toList();
      final rawCust = map['profile'] ?? map['customer'];
      CustomerProfile? profile;
      if (rawCust is Map) {
        final cust = Map<String, dynamic>.from(rawCust);
        profile = CustomerProfile(
          name: (cust['name'] ?? '').toString(),
          phone: (cust['phone'] ?? phone).toString(),
          email: (cust['email'] ?? email).toString(),
          address: (cust['address'] ?? '').toString(),
          district: (cust['district'] ?? 'Wuse 1 & 2').toString(),
          landmark: cust['landmark']?.toString(),
        );
      } else if (rawOrders.isNotEmpty) {
        final latest = rawOrders.first;
        profile = CustomerProfile(
          name: latest.customerName,
          phone: latest.customerPhone,
          email: latest.customerEmail,
          address: latest.deliveryAddress,
          district: latest.district,
        );
      } else if (rawReqs.isNotEmpty) {
        final latestReq = rawReqs.first;
        profile = CustomerProfile(
          name: latestReq.customerName,
          phone: latestReq.phone,
          email: latestReq.email,
          address: latestReq.deliveryAddress,
          district: latestReq.district,
        );
      }
      final found = profile != null || rawOrders.isNotEmpty || rawReqs.isNotEmpty;
      return (found: found, profile: profile, orders: rawOrders, requests: rawReqs, error: null);
    } catch (err) {
      return (
        found: false,
        profile: null,
        orders: const <OrderModel>[],
        requests: const <CustomShoppingRequestModel>[],
        error: _friendlyError(err),
      );
    }
  }

  Future<({bool ok, OrderModel? order, String? error})> approveQuotationAndCreateOrder({
    required String quotationId,
    required String phone,
    required String email,
    String paymentMethod = 'paystack',
  }) async {
    try {
      final data = await _client.rpc(
        'approve_quotation_and_create_order',
        params: {
          'p_quotation_id': quotationId,
          'p_payment_method': paymentMethod,
          'p_phone': SecurityUtils.sanitizePlainText(phone, maxLength: 40),
          'p_email': SecurityUtils.sanitizePlainText(email, maxLength: 120).toLowerCase(),
        },
      );
      if (data is Map) {
        return (ok: true, order: OrderModel.fromDb(Map<String, dynamic>.from(data)), error: null);
      }
      return (ok: false, order: null, error: 'Could not approve quotation right now.');
    } catch (err) {
      return (ok: false, order: null, error: _friendlyError(err));
    }
  }

  /// Asks the server (paystack-init edge function) to open a Paystack checkout
  /// for an unpaid order. The server checks the order belongs to this phone +
  /// email and charges the order total stored in the database.
  Future<({bool ok, String? checkoutUrl, String? reference, String? redirectUrl, String? error})>
      startPayment({
    required String orderId,
    required String phone,
    required String email,
  }) async {
    try {
      final res = await _client.functions.invoke(
        'paystack-init',
        body: {
          'orderId': orderId,
          'phone': phone.trim(),
          'email': email.trim().toLowerCase(),
          'channel': 'mobile_app',
        },
      );
      final data = res.data;
      if (data is Map && data['ok'] == true && data['checkoutUrl'] is String) {
        return (
          ok: true,
          checkoutUrl: data['checkoutUrl'] as String,
          reference: data['reference']?.toString(),
          redirectUrl: data['redirectUrl']?.toString(),
          error: null,
        );
      }
      return (
        ok: false,
        checkoutUrl: null,
        reference: null,
        redirectUrl: null,
        error: data is Map ? data['error']?.toString() : 'Could not start payment.',
      );
    } on FunctionException catch (err) {
      final details = err.details;
      final msg = details is Map ? details['error']?.toString() : null;
      return (
        ok: false,
        checkoutUrl: null,
        reference: null,
        redirectUrl: null,
        error: msg ?? 'Online payment is not available right now. Please try again shortly.',
      );
    } catch (err) {
      return (ok: false, checkoutUrl: null, reference: null, redirectUrl: null, error: _friendlyError(err));
    }
  }

  /// Asks the server (verify-paystack) to confirm a payment with Paystack.
  /// Returns 'paid', 'pending', 'failed' or 'review'. If we cannot get an
  /// answer it is 'pending', never 'failed': the money may have arrived.
  Future<({String status, String? error})> verifyPayment({
    required String reference,
    required String orderId,
  }) async {
    try {
      final res = await _client.functions.invoke(
        'verify-paystack',
        body: {'reference': reference, 'orderId': orderId},
      );
      final data = res.data;
      final status = data is Map ? data['status']?.toString() : null;
      return (
        status: const {'paid', 'failed', 'review'}.contains(status) ? status! : 'pending',
        error: data is Map ? data['error']?.toString() : null,
      );
    } catch (_) {
      return (status: 'pending', error: null);
    }
  }

  Future<bool> declineQuotation({
    required String requestId,
    required String quotationId,
    required String phone,
    required String email,
  }) async {
    try {
      final res = await _client.rpc(
        'customer_decide_quotation',
        params: {
          'p_request_id': requestId,
          'p_quotation_id': quotationId,
          'p_decision': 'declined',
          'p_linked_order_number': null,
          'p_phone': SecurityUtils.sanitizePlainText(phone, maxLength: 40),
          'p_email': SecurityUtils.sanitizePlainText(email, maxLength: 120).toLowerCase(),
        },
      );
      return res == true;
    } catch (_) {
      return false;
    }
  }

  String _friendlyError(Object err) {
    // Written by our server for customers to read.
    if (err is PostgrestException && RegExp(r'^(The minimum order is|Please refresh the page)').hasMatch(err.message)) {
      return err.message;
    }
    final msg = err.toString();
    if (msg.contains('Rate limit')) {
      return 'Too many requests in a short time. Please wait a moment and try again.';
    }
    if (msg.contains('SocketException') || msg.contains('Failed host lookup')) {
      return 'No internet connection. Please check your network and try again.';
    }
    return 'Something went wrong while communicating with Food Basket. Please try again.';
  }
}
