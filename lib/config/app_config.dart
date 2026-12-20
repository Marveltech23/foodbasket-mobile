import 'dart:math' as math;

import '../models/models.dart';

class AppConfig {
  static const String appName = 'Food Basket';
  static const String tagline = 'Your Market, Delivered.';

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://gwkirywuejlnynvudzhf.supabase.co',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_-0IgVajMbbc8G0lr_5Bn-A__HeopT-2',
  );

  static const String supportPhoneDisplay = '+234 (0) 803 821 0044';
  static const String supportPhoneRaw = '+2348038210044';
  static const String supportWhatsAppDigits = '2348038210044';
  static const String supportEmail = 'support@getfoodbasket.com';

  static const String heroImageUrl =
      'https://gwkirywuejlnynvudzhf.supabase.co/storage/v1/object/public/catalog-images/hero/nigerian-foodstuffs-hero-6c983b16.jpg';

  /// Abuja FCT coverage areas with GPS centroids for automatic district detection.
  /// Note: Delivery is paid by the customer directly to the rider on arrival
  /// (Bolt / inDrive or our own rider); it is never charged in the app.
  static const deliveryLineLabel = 'Paid to rider on arrival';
  static const deliveryNotice =
      'Delivery (Bolt / inDrive) is paid directly to the rider when your order arrives. '
      'Estimated ₦1,500 – ₦3,500 depending on your area. We\'ll send you the rider\'s name, '
      'phone number and exact fare before they arrive.';
  static const deliveryConsent =
      'I understand that I will pay the rider for delivery when my order arrives.';
  static const List<AbujaDistrict> abujaDistricts = [
    AbujaDistrict(id: 'wuse', name: 'Wuse 1 & 2', zone: 'Phase 1', estimatedHours: '1 - 2 hrs', lat: 9.0765, lng: 7.4760),
    AbujaDistrict(id: 'maitama', name: 'Maitama', zone: 'Phase 1', estimatedHours: '1 - 2 hrs', lat: 9.0882, lng: 7.4934),
    AbujaDistrict(id: 'garki', name: 'Garki 1 & 2', zone: 'Phase 1', estimatedHours: '1 - 2 hrs', lat: 9.0331, lng: 7.4892),
    AbujaDistrict(id: 'asokoro', name: 'Asokoro', zone: 'Phase 1', estimatedHours: '1 - 2.5 hrs', lat: 9.0480, lng: 7.5240),
    AbujaDistrict(id: 'central', name: 'Central Business District', zone: 'Central', estimatedHours: '1 - 2 hrs', lat: 9.0579, lng: 7.4951),
    AbujaDistrict(id: 'utako-jabi', name: 'Utako & Jabi', zone: 'Phase 2', estimatedHours: '1 - 2 hrs', lat: 9.0695, lng: 7.4368),
    AbujaDistrict(id: 'gwarinpa', name: 'Gwarinpa Estate', zone: 'Phase 2', estimatedHours: '2 - 3 hrs', lat: 9.1099, lng: 7.4042),
    AbujaDistrict(id: 'katampe', name: 'Katampe & Mabushi', zone: 'Phase 2', estimatedHours: '1.5 - 2.5 hrs', lat: 9.0994, lng: 7.4563),
    AbujaDistrict(id: 'wuye', name: 'Wuye', zone: 'Phase 2', estimatedHours: '1 - 2 hrs', lat: 9.0562, lng: 7.4480),
    AbujaDistrict(id: 'guzape', name: 'Guzape & Asokoro Ext.', zone: 'Phase 2', estimatedHours: '2 - 3 hrs', lat: 9.0190, lng: 7.5085),
    AbujaDistrict(id: 'apo-gudu', name: 'Apo Resettlement & Gudu', zone: 'Phase 3', estimatedHours: '2 - 3.5 hrs', lat: 8.9980, lng: 7.4820),
    AbujaDistrict(id: 'lifecamp', name: 'Life Camp', zone: 'Phase 3', estimatedHours: '2 - 3 hrs', lat: 9.0772, lng: 7.3921),
    AbujaDistrict(id: 'lokogoma', name: 'Lokogoma & Sunnyvale', zone: 'Phase 3', estimatedHours: '2.5 - 4 hrs', lat: 8.9830, lng: 7.4480),
    AbujaDistrict(id: 'galadimawa', name: 'Galadimawa', zone: 'Phase 3', estimatedHours: '2.5 - 4 hrs', lat: 9.0078, lng: 7.4342),
    AbujaDistrict(id: 'kubwa', name: 'Kubwa', zone: 'Suburbs', estimatedHours: '3 - 4.5 hrs', lat: 9.1538, lng: 7.3220),
    AbujaDistrict(id: 'lugbe', name: 'Lugbe & Airport Rd', zone: 'Suburbs', estimatedHours: '3 - 4.5 hrs', lat: 8.9868, lng: 7.3733),
    AbujaDistrict(id: 'dawaki', name: 'Dawaki & Dutse', zone: 'Suburbs', estimatedHours: '3 - 4 hrs', lat: 9.1342, lng: 7.3860),
    AbujaDistrict(id: 'bwari', name: 'Bwari', zone: 'Suburbs', estimatedHours: '4 - 6 hrs', lat: 9.2895, lng: 7.3802),
    AbujaDistrict(id: 'karu-nyanya', name: 'Karu & Nyanya Axis', zone: 'Suburbs', estimatedHours: '3 - 5 hrs', lat: 9.0285, lng: 7.5715),
  ];

  static AbujaDistrict findNearestDistrict(double lat, double lng) {
    AbujaDistrict nearest = abujaDistricts.first;
    double bestDist = double.infinity;
    for (final d in abujaDistricts) {
      final dLat = lat - d.lat;
      final dLng = lng - d.lng;
      final dist = math.sqrt(dLat * dLat + dLng * dLng);
      if (dist < bestDist) {
        bestDist = dist;
        nearest = d;
      }
    }
    return nearest;
  }

  static AbujaDistrict? inferDistrictFromAddress(String address) {
    final lower = address.toLowerCase();
    for (final d in abujaDistricts) {
      final tokens = d.name.toLowerCase().split(RegExp(r'[\s&/]+')).where((t) => t.length >= 4);
      for (final token in tokens) {
        if (lower.contains(token)) return d;
      }
    }
    return null;
  }

  /// Computes current Abuja (WAT, UTC+1) operating status.
  static ({bool isSameDayAvailable, String shortBanner, List<String> deliverySlots})
      getAbujaOperatingStatus() {
    final watNow = DateTime.now().toUtc().add(const Duration(hours: 1));
    final hour = watNow.hour;
    final isSameDay = hour >= 7 && hour < 15;
    if (isSameDay) {
      return (
        isSameDayAvailable: true,
        shortBanner: 'Same-day fresh Abuja dispatch open · Order before 3:00 PM',
        deliverySlots: const [
          'Today · Afternoon (1:00 PM - 4:00 PM)',
          'Today · Evening (4:00 PM - 7:00 PM)',
          'Tomorrow · Morning (8:00 AM - 11:00 AM)',
          'Tomorrow · Afternoon (12:00 PM - 3:00 PM)',
        ],
      );
    }
    return (
      isSameDayAvailable: false,
      shortBanner: 'Next-day fresh delivery · Delivering Tomorrow 8:00 AM',
      deliverySlots: const [
        'Tomorrow · Morning (8:00 AM - 11:00 AM)',
        'Tomorrow · Midday (11:00 AM - 2:00 PM)',
        'Tomorrow · Afternoon (2:00 PM - 5:00 PM)',
      ],
    );
  }
}
