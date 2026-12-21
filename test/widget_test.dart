import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:foodbasket_mobile/config/app_config.dart';
import 'package:foodbasket_mobile/main.dart';
import 'package:foodbasket_mobile/models/models.dart';
import 'package:foodbasket_mobile/services/supabase_service.dart';
import 'package:foodbasket_mobile/state/app_state.dart';
import 'package:foodbasket_mobile/utils/security_utils.dart';

class _FakeSupabaseService extends SupabaseService {
  @override
  Future<List<CategoryModel>> fetchCategories() async => const [
        CategoryModel(
          id: 'cat-grains',
          name: 'Grains & Staples',
          slug: 'grains-staples',
          description: 'Ijebu garri, local rice, honey beans',
          image: '',
        ),
      ];

  @override
  Future<List<ProductModel>> fetchProducts() async => const [
        ProductModel(
          id: 'prod-garri',
          name: 'Ijebu Garri',
          categoryId: 'cat-grains',
          description: 'Freshly sieved Ijebu garri from Abuja market.',
          image: '',
          isPopular: true,
          inStock: true,
          variants: [
            ProductVariantModel(
              id: 'var-1kg',
              name: '1 kg',
              unit: 'kg',
              unitAmount: 1,
              price: 2000,
              inStock: true,
            ),
          ],
        ),
      ];

  @override
  Future<List<OrderModel>> fetchTrackedOrders(List<String> ids, {List<String> phones = const []}) async => const [];

  @override
  Future<List<CustomShoppingRequestModel>> fetchTrackedCustomRequests(List<String> ids, {List<String> phones = const []}) async => const [];

  @override
  Future<
      ({
        bool found,
        CustomerProfile? profile,
        List<OrderModel> orders,
        List<CustomShoppingRequestModel> requests,
        String? error,
      })> restoreCustomerHistory(String phone, String email) async {
    return (
      found: true,
      profile: CustomerProfile(
        name: 'Amina Bello',
        phone: phone,
        email: email,
        address: '14 Maitama Sule Street',
        district: 'Maitama',
        landmark: 'Near Hilton',
      ),
      orders: const <OrderModel>[],
      requests: const <CustomShoppingRequestModel>[],
      error: null,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('SecurityUtils — Photo Magic-Byte & EXIF-Stripping Pipeline', () {
    test('detectRealImageFormat identifies JPEG, PNG, WebP and blocks SVG/HTML/PHP/PDF', () {
      final jpegHeader = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0, 0, 0, 0, 0, 0, 0, 0]);
      final pngHeader = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0]);
      final webpHeader = Uint8List.fromList([
        0x52, 0x49, 0x46, 0x46, 0x24, 0x00, 0x00, 0x00, 0x57, 0x45, 0x42, 0x50,
      ]);

      expect(SecurityUtils.detectRealImageFormat(jpegHeader), 'jpeg');
      expect(SecurityUtils.detectRealImageFormat(pngHeader), 'png');
      expect(SecurityUtils.detectRealImageFormat(webpHeader), 'webp');

      expect(SecurityUtils.detectRealImageFormat(Uint8List.fromList(utf8.encode('<svg onload=alert(1)></svg>'))), isNull);
      expect(SecurityUtils.detectRealImageFormat(Uint8List.fromList(utf8.encode('<html><script>alert(1)</script></html>'))), isNull);
      expect(SecurityUtils.detectRealImageFormat(Uint8List.fromList(utf8.encode('<?php system(\$_GET["c"]); ?>'))), isNull);
      expect(SecurityUtils.detectRealImageFormat(Uint8List.fromList(utf8.encode('%PDF-1.7 fake image'))), isNull);
      expect(SecurityUtils.detectRealImageFormat(Uint8List.fromList([0xFF, 0xD8])), isNull);
    });

    test('sanitizeStorefrontPhoto re-encodes genuine PNG into clean JPEG Data URL <= 320 KB', () {
      final canvas = img.Image(width: 80, height: 60);
      img.fill(canvas, color: img.ColorRgb8(15, 62, 46));
      final rawPng = Uint8List.fromList(img.encodePng(canvas));

      final result = SecurityUtils.sanitizeStorefrontPhoto(rawPng);
      expect(result.ok, isTrue);
      expect(result.error, isNull);
      expect(result.dataUrl, isNotNull);
      expect(result.dataUrl!.startsWith('data:image/jpeg;base64,'), isTrue);
      expect(result.dataUrl!.length, lessThanOrEqualTo(SecurityUtils.maxEncodedDataUrlChars));
    });

    test('sanitizeStorefrontPhoto rejects empty, oversized, and spoofed script payloads', () {
      expect(SecurityUtils.sanitizeStorefrontPhoto(Uint8List(0)).ok, isFalse);

      final fakeSvg = Uint8List.fromList(utf8.encode('<svg xmlns="http://www.w3.org/2000/svg"><script>alert(1)</script></svg>'));
      final svgRes = SecurityUtils.sanitizeStorefrontPhoto(fakeSvg);
      expect(svgRes.ok, isFalse);
      expect(svgRes.error, contains('Security check rejected'));

      final oversized = Uint8List(SecurityUtils.maxRawPhotoBytes + 1);
      expect(SecurityUtils.sanitizeStorefrontPhoto(oversized).ok, isFalse);
    });
  });

  group('SecurityUtils — Positive-Only Quantities, URLs & Phones', () {
    test('sanitizeQuantityInput strips negative signs, zero, and script tags', () {
      expect(SecurityUtils.sanitizeQuantityInput('2'), '2');
      expect(SecurityUtils.sanitizeQuantityInput('1.5'), '1.5');
      expect(SecurityUtils.sanitizeQuantityInput('1/2'), '1/2');
      expect(SecurityUtils.sanitizeQuantityInput('003'), '3');
      expect(SecurityUtils.sanitizeQuantityInput('0'), '');
      expect(SecurityUtils.sanitizeQuantityInput('<script>2</script>'), '2');
      expect(SecurityUtils.sanitizeQuantityInput('-5'), '5');
    });

    test('isValidPositiveQuantity strictly accepts positive figures only', () {
      expect(SecurityUtils.isValidPositiveQuantity('1'), isTrue);
      expect(SecurityUtils.isValidPositiveQuantity('2.5'), isTrue);
      expect(SecurityUtils.isValidPositiveQuantity('0.5'), isTrue);
      expect(SecurityUtils.isValidPositiveQuantity('1/2'), isTrue);

      expect(SecurityUtils.isValidPositiveQuantity('0'), isFalse);
      expect(SecurityUtils.isValidPositiveQuantity('-1'), isFalse);
      expect(SecurityUtils.isValidPositiveQuantity('0.0'), isFalse);
      expect(SecurityUtils.isValidPositiveQuantity('1/0'), isFalse);
      expect(SecurityUtils.isValidPositiveQuantity(''), isFalse);
    });

    test('isSafeHttpsUrl and phone normalizer handle inputs safely', () {
      expect(SecurityUtils.isSafeHttpsUrl('https://getfoodbasket.com/a.jpg'), isTrue);
      expect(SecurityUtils.isSafeHttpsUrl('http://getfoodbasket.com/a.jpg'), isFalse);
      expect(SecurityUtils.isSafeHttpsUrl('javascript:alert(1)'), isFalse);
      expect(SecurityUtils.isSafeHttpsUrl(''), isFalse);

      expect(SecurityUtils.normalizeNigerianPhoneForWhatsApp('0803 821 0044'), '2348038210044');
      expect(SecurityUtils.normalizeNigerianPhoneForWhatsApp('+234 (0) 803-821-0044'), '23408038210044');
      expect(SecurityUtils.normalizeNigerianPhoneForWhatsApp('8038210044'), '2348038210044');
      expect(SecurityUtils.formatNaira(16500), '₦16,500');
    });
  });

  group('AppConfig — Abuja District Detection & Operating Hours', () {
    test('finds nearest Abuja district from GPS coordinates', () {
      expect(AppConfig.findNearestDistrict(9.0765, 7.4760).id, 'wuse');
      expect(AppConfig.findNearestDistrict(9.1100, 7.4040).id, 'gwarinpa');
      expect(AppConfig.findNearestDistrict(9.0882, 7.4934).id, 'maitama');
    });

    test('infers district from street address text', () {
      expect(AppConfig.inferDistrictFromAddress('Plot 14, Adetokunbo Ademola Crescent, Wuse 2')?.id, 'wuse');
      expect(AppConfig.inferDistrictFromAddress('3rd Avenue, Gwarinpa Estate')?.id, 'gwarinpa');
      expect(AppConfig.inferDistrictFromAddress('Unknown Street Nowhere'), isNull);
    });

    test('returns valid operating status and delivery slots', () {
      final status = AppConfig.getAbujaOperatingStatus();
      expect(status.shortBanner, isNotEmpty);
      expect(status.deliverySlots, isNotEmpty);
    });
  });

  group('AppState & FoodBasketApp Widget Smoke Test', () {
    test('AppState enforces positive-only cart quantities and accurate subtotals', () async {
      final state = AppState(_FakeSupabaseService());
      await state.refreshCatalog();
      final garri = state.products.first;
      final variant = garri.variants.first;

      await state.addToCart(garri, variant, quantity: -5);
      expect(state.cartItemCount, 1);
      expect(state.cartSubtotal, 2000);

      await state.addToCart(garri, variant, quantity: 2);
      expect(state.cartItemCount, 3);
      expect(state.cartSubtotal, 6000);

      await state.updateCartQuantity(garri.id, variant.id, 0);
      expect(state.cart, isEmpty);
      state.dispose();
    });

    testWidgets('FoodBasketApp renders core customer navigation and switches tabs cleanly', (tester) async {
      final state = AppState(_FakeSupabaseService());
      await state.refreshCatalog();

      await tester.pumpWidget(FoodBasketApp(state: state));
      await tester.pumpAndSettle();

      final navBar = find.byType(NavigationBar);
      expect(find.text('Food Basket'), findsOneWidget);
      expect(find.descendant(of: navBar, matching: find.text('Home')), findsOneWidget);
      expect(find.descendant(of: navBar, matching: find.text('Shop')), findsOneWidget);
      expect(find.descendant(of: navBar, matching: find.text('Custom List')), findsOneWidget);
      expect(find.descendant(of: navBar, matching: find.text('Orders')), findsOneWidget);

      // Tap Shop tab
      await tester.tap(find.descendant(of: navBar, matching: find.text('Shop')));
      await tester.pumpAndSettle();
      expect(find.text('Ijebu Garri'), findsOneWidget);

      // Tap Custom List tab
      await tester.tap(find.descendant(of: navBar, matching: find.text('Custom List')));
      await tester.pumpAndSettle();
      expect(find.text('Send Custom Shopping List'), findsOneWidget);

      // Tap Orders tab
      await tester.tap(find.descendant(of: navBar, matching: find.text('Orders')));
      await tester.pumpAndSettle();
      expect(find.text('Orders & Custom Lists'), findsOneWidget);

      state.dispose();
    });

    test('restoreByPhoneAndEmail syncs customerProfile and selectedDistrict', () async {
      final state = AppState(_FakeSupabaseService());
      final res = await state.restoreByPhoneAndEmail('08031234567', 'amina@example.com');
      expect(res.found, isTrue);
      expect(state.customerProfile?.name, 'Amina Bello');
      expect(state.customerProfile?.address, '14 Maitama Sule Street');
      expect(state.selectedDistrict.id, 'maitama');
      expect(state.isLocationConfirmed, isTrue);
      state.dispose();
    });

    testWidgets('Checkout automatically displays Saved Delivery Details card when profile exists', (tester) async {
      final state = AppState(_FakeSupabaseService());
      await state.refreshCatalog();
      await state.saveCustomerProfile(
        const CustomerProfile(
          name: 'Chidi Okafor',
          phone: '08035550199',
          email: 'chidi@example.com',
          address: 'Plot 22, Aminu Kano Crescent',
          district: 'Wuse 1 & 2',
          landmark: 'Beside Banex Plaza',
        ),
      );
      await state.addToCart(state.products.first, state.products.first.variants.first);

      await tester.pumpWidget(FoodBasketApp(state: state));
      await tester.pumpAndSettle();

      // Open Basket sheet and advance to Checkout step
      await tester.tap(find.text('View Basket'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Proceed to Checkout'));
      await tester.pumpAndSettle();

      expect(find.text('Saved Delivery Details'), findsOneWidget);
      expect(find.text('Chidi Okafor'), findsOneWidget);
      expect(find.text('Edit details'), findsOneWidget);

      // Tapping Edit details reveals pre-filled form fields
      await tester.tap(find.text('Edit details'));
      await tester.pumpAndSettle();
      expect(find.text('Full Name *'), findsOneWidget);

      state.dispose();
    });
  });
}
