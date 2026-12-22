import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import '../models/models.dart';
import '../services/supabase_service.dart';
import '../utils/security_utils.dart';

class AppState extends ChangeNotifier {
  final SupabaseService _service;

  AppState(this._service);

  static const _kCartKey = 'fb_mobile_cart_v1';
  static const _kProfileKey = 'fb_mobile_profile_v1';
  static const _kDistrictKey = 'fb_mobile_district_v1';
  static const _kLocationConfirmedKey = 'fb_mobile_loc_confirmed_v1';
  static const _kOrderIdsKey = 'fb_mobile_tracked_orders_v1';
  static const _kRequestIdsKey = 'fb_mobile_tracked_requests_v1';
  static const _kKnownPhonesKey = 'fb_mobile_known_phones_v1';
  static const _kPendingCheckoutKey = 'fb_mobile_pending_checkout_v1';

  bool isLoadingCatalog = true;
  String? catalogError;
  List<CategoryModel> categories = const [];
  List<ProductModel> products = const [];

  AbujaDistrict selectedDistrict = AppConfig.abujaDistricts.first;
  bool isLocationConfirmed = false;
  bool isDetectingLocation = false;

  List<CartItemModel> cart = [];
  CustomerProfile? customerProfile;

  List<OrderModel> orders = [];
  List<CustomShoppingRequestModel> customRequests = [];
  List<String> _trackedOrderIds = [];
  List<String> _trackedRequestIds = [];
  bool isSyncingOrders = false;

  int currentTabIndex = 0;
  String? shopCategoryFilter;
  String shopSearchQuery = '';

  Timer? _pollTimer;

  /// The owner's minimum order. The server enforces it too.
  int minOrder = AppConfig.defaultMinOrder;
  int get amountToMinimum => cartSubtotal >= minOrder ? 0 : minOrder - cartSubtotal;

  int get cartItemCount => cart.fold(0, (sum, i) => sum + i.quantity);
  int get cartSubtotal => cart.fold(0, (sum, i) => sum + i.lineSubtotal);

  int get activeOrderCount =>
      orders.where((o) => o.orderStatus != 'delivered' && o.orderStatus != 'cancelled').length;

  int get pendingQuotationCount => customRequests
      .where((r) => r.status == 'quotation_ready' && r.quotation?.status == 'awaiting_customer_approval')
      .length;

  Future<void> initialize() async {
    await _restoreLocalState();
    await Future.wait([
      refreshCatalog(),
      refreshMinOrder(),
      refreshTrackedActivity(silent: true),
    ]);

    // Lightweight 45-second background sync while customer has active orders or custom lists
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 45), (_) {
      if (_trackedOrderIds.isNotEmpty || _trackedRequestIds.isNotEmpty) {
        refreshTrackedActivity(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> refreshMinOrder() async {
    final value = await _service.fetchMinOrder();
    if (value != null && value != minOrder) {
      minOrder = value;
      notifyListeners();
    }
  }

  // The unpaid order made from this basket. The basket is emptied only once
  // that order is paid, and trying again within 2 hours reuses the same order.
  static const _reuseOrderFor = Duration(hours: 2);

  String get _cartSignature {
    final lines = cart
        .map((i) => [i.productId, i.variantId, i.quantity, i.unitPrice, i.specialInstructions ?? ''].join(':'))
        .toList()
      ..sort();
    return lines.join('|');
  }

  Future<Map<String, dynamic>?> _readPendingCheckout() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final saved = jsonDecode(prefs.getString(_kPendingCheckoutKey) ?? 'null');
      return saved is Map ? Map<String, dynamic>.from(saved) : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _settlePendingCheckout() async {
    final pending = await _readPendingCheckout();
    if (pending == null) return;
    final paid = orders.any((o) => o.id == pending['orderId'] && o.paymentStatus == 'paid');
    if (!paid) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kPendingCheckoutKey);
    // Keep anything the customer added after they placed the order.
    if (pending['cart'] == _cartSignature) await clearCart();
  }

  Future<void> _restoreLocalState() async {
    final prefs = await SharedPreferences.getInstance();
    final savedDistId = prefs.getString(_kDistrictKey);
    if (savedDistId != null) {
      selectedDistrict = AppConfig.abujaDistricts.firstWhere(
        (d) => d.id == savedDistId,
        orElse: () => AppConfig.abujaDistricts.first,
      );
    }
    isLocationConfirmed = prefs.getBool(_kLocationConfirmedKey) ?? false;

    final rawCart = prefs.getString(_kCartKey);
    if (rawCart != null) {
      try {
        final decoded = jsonDecode(rawCart) as List<dynamic>;
        cart = decoded.map((e) => CartItemModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      } catch (_) {}
    }

    final rawProfile = prefs.getString(_kProfileKey);
    if (rawProfile != null) {
      try {
        customerProfile = CustomerProfile.fromJson(Map<String, dynamic>.from(jsonDecode(rawProfile) as Map));
      } catch (_) {}
    }

    _trackedOrderIds = prefs.getStringList(_kOrderIdsKey) ?? [];
    _trackedRequestIds = prefs.getStringList(_kRequestIdsKey) ?? [];
    _knownPhones = prefs.getStringList(_kKnownPhonesKey) ?? [];
    notifyListeners();
  }

  Future<void> refreshCatalog() async {
    isLoadingCatalog = true;
    catalogError = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _service.fetchCategories(),
        _service.fetchProducts(),
      ]);
      categories = results[0] as List<CategoryModel>;
      products = results[1] as List<ProductModel>;
      catalogError = null;
    } catch (_) {
      catalogError = 'Could not load fresh foodstuffs. Pull down to retry.';
    } finally {
      isLoadingCatalog = false;
      notifyListeners();
    }
  }

  void setTab(int index, {String? categoryId}) {
    currentTabIndex = index;
    if (categoryId != null) {
      shopCategoryFilter = categoryId;
    }
    notifyListeners();
  }

  void setShopCategoryFilter(String? categoryId) {
    shopCategoryFilter = categoryId;
    notifyListeners();
  }

  void setShopSearchQuery(String query) {
    shopSearchQuery = query;
    notifyListeners();
  }

  Future<void> confirmDistrict(AbujaDistrict district) async {
    selectedDistrict = district;
    isLocationConfirmed = true;
    notifyListeners();
    HapticFeedback.selectionClick();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kDistrictKey, district.id);
    await prefs.setBool(_kLocationConfirmedKey, true);
  }

  Future<({bool ok, String message})> detectLocationDistrict() async {
    isDetectingLocation = true;
    notifyListeners();
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return (ok: false, message: 'Location services are off. Please select your Abuja area manually.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        return (ok: false, message: 'Location permission denied. Pick your Abuja area from the list.');
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      );
      final nearest = AppConfig.findNearestDistrict(pos.latitude, pos.longitude);
      await confirmDistrict(nearest);
      return (ok: true, message: 'Confirmed location: ${nearest.name}');
    } catch (_) {
      return (ok: false, message: 'Could not detect GPS location. Select your Abuja area manually.');
    } finally {
      isDetectingLocation = false;
      notifyListeners();
    }
  }

  Future<void> addToCart(
    ProductModel product,
    ProductVariantModel variant, {
    int quantity = 1,
    String? specialInstructions,
  }) async {
    final safeQty = quantity.clamp(1, 500);
    final idx = cart.indexWhere((i) => i.productId == product.id && i.variantId == variant.id);
    if (idx >= 0) {
      final nextQty = (cart[idx].quantity + safeQty).clamp(1, 500);
      cart[idx] = cart[idx].copyWith(
        quantity: nextQty,
        specialInstructions: specialInstructions ?? cart[idx].specialInstructions,
      );
    } else {
      cart.add(
        CartItemModel(
          productId: product.id,
          variantId: variant.id,
          productName: product.name,
          variantName: variant.name,
          unit: variant.unit,
          unitPrice: variant.price,
          quantity: safeQty,
          image: product.image,
          specialInstructions: specialInstructions,
        ),
      );
    }
    HapticFeedback.lightImpact();
    notifyListeners();
    await _persistCart();
  }

  Future<void> updateCartQuantity(String productId, String variantId, int nextQty) async {
    if (nextQty <= 0) {
      cart.removeWhere((i) => i.productId == productId && i.variantId == variantId);
    } else {
      final idx = cart.indexWhere((i) => i.productId == productId && i.variantId == variantId);
      if (idx >= 0) {
        cart[idx] = cart[idx].copyWith(quantity: nextQty.clamp(1, 500));
      }
    }
    notifyListeners();
    await _persistCart();
  }

  Future<void> clearCart() async {
    cart = [];
    notifyListeners();
    await _persistCart();
  }

  Future<void> _persistCart() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kCartKey, jsonEncode(cart.map((e) => e.toJson()).toList()));
  }

  Future<void> saveCustomerProfile(CustomerProfile profile) async {
    customerProfile = profile;
    final matchedDistrict = AppConfig.abujaDistricts.where(
      (d) => d.name.toLowerCase() == profile.district.trim().toLowerCase(),
    );
    if (matchedDistrict.isNotEmpty) {
      selectedDistrict = matchedDistrict.first;
      isLocationConfirmed = true;
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kProfileKey, jsonEncode(profile.toJson()));
    if (matchedDistrict.isNotEmpty) {
      await prefs.setString(_kDistrictKey, selectedDistrict.id);
      await prefs.setBool(_kLocationConfirmedKey, true);
    }
  }

  // Phone numbers used on this device for orders and lists. Sent with tracking
  // lookups so the server returns full details (migration 007).
  List<String> _knownPhones = [];

  List<String> get _phonesForLookup {
    final out = <String>[];
    for (final p in [customerProfile?.phone, ..._knownPhones]) {
      final v = (p ?? '').trim();
      if (v.isNotEmpty && !out.contains(v)) out.add(v);
      if (out.length >= 5) break;
    }
    return out;
  }

  Future<void> _rememberPhone(String phone) async {
    final v = phone.trim();
    if (v.isEmpty) return;
    _knownPhones = [v, ..._knownPhones.where((p) => p != v)].take(5).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kKnownPhonesKey, _knownPhones);
  }

  Future<void> _rememberTrackedOrder(OrderModel order) async {
    await _rememberPhone(order.customerPhone);
    final next = {order.id, order.orderNumber, ..._trackedOrderIds}.take(25).toList();
    _trackedOrderIds = next;
    orders = [order, ...orders.where((o) => o.id != order.id)];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kOrderIdsKey, _trackedOrderIds);
    notifyListeners();
  }

  Future<void> _rememberTrackedRequest(CustomShoppingRequestModel req) async {
    await _rememberPhone(req.phone);
    final next = {req.id, req.requestNumber, ..._trackedRequestIds}.take(25).toList();
    _trackedRequestIds = next;
    customRequests = [req, ...customRequests.where((r) => r.id != req.id)];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kRequestIdsKey, _trackedRequestIds);
    notifyListeners();
  }

  Future<({bool ok, OrderModel? order, String? error})> placeOrder({
    required CustomerProfile customer,
    required String deliveryInstructions,
  }) async {
    if (cart.isEmpty) {
      return (ok: false, order: null, error: 'Your basket is empty.');
    }
    if (amountToMinimum > 0) {
      return (
        ok: false,
        order: null,
        error: 'Add ${SecurityUtils.formatNaira(amountToMinimum)} more to check out.',
      );
    }
    final details = jsonEncode([customer.toJson(), deliveryInstructions]);
    final pending = await _readPendingCheckout();
    if (pending != null &&
        pending['cart'] == _cartSignature &&
        pending['details'] == details &&
        DateTime.now().millisecondsSinceEpoch - (pending['at'] as int? ?? 0) < _reuseOrderFor.inMilliseconds) {
      final match = orders.where((o) => o.id == pending['orderId'] && o.paymentStatus == 'pending');
      if (match.isNotEmpty) return (ok: true, order: match.first, error: null);
    }
    final res = await _service.createVerifiedOrder(
      customer: customer,
      items: cart,
      deliveryInstructions: deliveryInstructions,
    );
    if (res.ok && res.order != null) {
      await saveCustomerProfile(customer);
      await _rememberTrackedOrder(res.order!);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _kPendingCheckoutKey,
        jsonEncode({
          'orderId': res.order!.id,
          'cart': _cartSignature,
          'details': details,
          'at': DateTime.now().millisecondsSinceEpoch,
        }),
      );
      HapticFeedback.mediumImpact();
    }
    return res;
  }

  Future<({bool ok, CustomShoppingRequestModel? request, String? error})> submitCustomList({
    required CustomerProfile customer,
    required List<Map<String, dynamic>> items,
    String? additionalInstructions,
    String? sanitizedPhotoDataUrl,
  }) async {
    final res = await _service.submitCustomRequest(
      customer: customer,
      items: items,
      additionalInstructions: additionalInstructions,
      sanitizedPhotoDataUrl: sanitizedPhotoDataUrl,
    );
    if (res.ok && res.request != null) {
      await saveCustomerProfile(customer);
      await _rememberTrackedRequest(res.request!);
      HapticFeedback.mediumImpact();
    }
    return res;
  }

  Future<void> refreshTrackedActivity({bool silent = false}) async {
    if (_trackedOrderIds.isEmpty && _trackedRequestIds.isEmpty) return;
    if (!silent) {
      isSyncingOrders = true;
      notifyListeners();
    }
    try {
      final prevStatuses = {for (final o in orders) o.id: o.orderStatus};
      final prevQuoteReady = pendingQuotationCount;

      final phones = _phonesForLookup;
      final prevOrders = {for (final o in orders) o.id: o};
      final prevReqs = {for (final r in customRequests) r.id: r};
      final fetchedOrders = (await _service.fetchTrackedOrders(_trackedOrderIds, phones: phones))
          .map((o) => o.mergedWith(prevOrders[o.id]))
          .toList();
      final fetchedReqs = (await _service.fetchTrackedCustomRequests(_trackedRequestIds, phones: phones))
          .map((r) => r.mergedWith(prevReqs[r.id]))
          .toList();

      if (fetchedOrders.isNotEmpty) orders = fetchedOrders;
      await _settlePendingCheckout();
      if (fetchedReqs.isNotEmpty) customRequests = fetchedReqs;

      // Subtle haptic alert if any order stage changed or a new quotation arrived
      final statusChanged = orders.any((o) => prevStatuses[o.id] != null && prevStatuses[o.id] != o.orderStatus);
      if (statusChanged || pendingQuotationCount > prevQuoteReady) {
        HapticFeedback.heavyImpact();
      }
    } catch (_) {
      // Offline resilient — preserve last known orders silently
    } finally {
      isSyncingOrders = false;
      notifyListeners();
    }
  }

  Future<({bool found, String message})> restoreByPhoneAndEmail(String phone, String email) async {
    isSyncingOrders = true;
    notifyListeners();
    try {
      final res = await _service.restoreCustomerHistory(phone, email);
      if (res.error != null) {
        return (found: false, message: res.error!);
      }
      if (!res.found) {
        return (found: false, message: 'No previous orders or custom lists matched that phone and email.');
      }
      if (res.profile != null) {
        await saveCustomerProfile(res.profile!);
      }
      await _rememberPhone(phone);
      if (res.orders.isNotEmpty) {
        orders = res.orders;
        _trackedOrderIds = {
          ...res.orders.map((o) => o.id),
          ...res.orders.map((o) => o.orderNumber),
          ..._trackedOrderIds,
        }.take(25).toList();
      }
      if (res.requests.isNotEmpty) {
        customRequests = res.requests;
        _trackedRequestIds = {
          ...res.requests.map((r) => r.id),
          ...res.requests.map((r) => r.requestNumber),
          ..._trackedRequestIds,
        }.take(25).toList();
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_kOrderIdsKey, _trackedOrderIds);
      await prefs.setStringList(_kRequestIdsKey, _trackedRequestIds);
      return (
        found: true,
        message: 'Restored ${res.orders.length} order(s) and ${res.requests.length} custom list(s).',
      );
    } finally {
      isSyncingOrders = false;
      notifyListeners();
    }
  }

  Future<({bool ok, OrderModel? order, String? error})> approveQuotation(CustomShoppingRequestModel req) async {
    final quote = req.quotation;
    if (quote == null) {
      return (ok: false, order: null, error: 'Quotation not ready yet.');
    }
    final res = await _service.approveQuotationAndCreateOrder(
      quotationId: quote.id,
      phone: req.phone,
      email: req.email,
    );
    if (res.ok && res.order != null) {
      await _rememberTrackedOrder(res.order!);
      await refreshTrackedActivity(silent: true);
      HapticFeedback.mediumImpact();
    }
    return res;
  }

  Future<({bool ok, String? checkoutUrl, String? reference, String? redirectUrl, String? error})>
      startPayment(OrderModel order) {
    return _service.startPayment(
      orderId: order.id,
      phone: order.customerPhone,
      email: order.customerEmail,
    );
  }

  Future<({String status, String? error})> verifyPayment({
    required String reference,
    required String orderId,
  }) async {
    final res = await _service.verifyPayment(reference: reference, orderId: orderId);
    if (res.status == 'paid') await refreshTrackedActivity(silent: true);
    return res;
  }

  Future<bool> declineQuotation(CustomShoppingRequestModel req) async {
    final quote = req.quotation;
    if (quote == null) return false;
    final ok = await _service.declineQuotation(
      requestId: req.id,
      quotationId: quote.id,
      phone: req.phone,
      email: req.email,
    );
    if (ok) {
      await refreshTrackedActivity(silent: true);
    }
    return ok;
  }
}
