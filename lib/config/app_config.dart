import 'dart:math' as math;

import 'package:intl/intl.dart';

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

  /// Live chat (tawk.to), from the widget link `https://embed.tawk.to/PROPERTY/WIDGET`.
  /// Both IDs are public. Without them, chat opens WhatsApp instead.
  static const _tawkPropertyId = String.fromEnvironment('TAWK_PROPERTY_ID');
  static const _tawkWidgetId = String.fromEnvironment('TAWK_WIDGET_ID');
  static Uri? get liveChatUri {
    final id = RegExp(r'^[A-Za-z0-9]{6,40}$');
    return id.hasMatch(_tawkPropertyId) && id.hasMatch(_tawkWidgetId)
        ? Uri.https('tawk.to', '/chat/$_tawkPropertyId/$_tawkWidgetId')
        : null;
  }

  /// Used until the owner's setting loads. The server enforces the real one.
  static const defaultMinOrder = 35000;

  static const deliveryLineLabel = 'Free';

  /// Abuja FCT coverage areas with GPS centroids for automatic district detection.
  static const List<AbujaDistrict> abujaDistricts = [
    AbujaDistrict(id: 'wuse', name: 'Wuse 1 & 2', zone: 'Phase 1', lat: 9.0765, lng: 7.4760),
    AbujaDistrict(id: 'maitama', name: 'Maitama', zone: 'Phase 1', lat: 9.0882, lng: 7.4934),
    AbujaDistrict(id: 'garki', name: 'Garki 1 & 2', zone: 'Phase 1', lat: 9.0331, lng: 7.4892),
    AbujaDistrict(id: 'asokoro', name: 'Asokoro', zone: 'Phase 1', lat: 9.0480, lng: 7.5240),
    AbujaDistrict(id: 'central', name: 'Central Business District', zone: 'Central', lat: 9.0579, lng: 7.4951),
    AbujaDistrict(id: 'utako-jabi', name: 'Utako & Jabi', zone: 'Phase 2', lat: 9.0695, lng: 7.4368),
    AbujaDistrict(id: 'gwarinpa', name: 'Gwarinpa Estate', zone: 'Phase 2', lat: 9.1099, lng: 7.4042),
    AbujaDistrict(id: 'katampe', name: 'Katampe & Mabushi', zone: 'Phase 2', lat: 9.0994, lng: 7.4563),
    AbujaDistrict(id: 'wuye', name: 'Wuye', zone: 'Phase 2', lat: 9.0562, lng: 7.4480),
    AbujaDistrict(id: 'guzape', name: 'Guzape & Asokoro Ext.', zone: 'Phase 2', lat: 9.0190, lng: 7.5085),
    AbujaDistrict(id: 'apo-gudu', name: 'Apo Resettlement & Gudu', zone: 'Phase 3', lat: 8.9980, lng: 7.4820),
    AbujaDistrict(id: 'lifecamp', name: 'Life Camp', zone: 'Phase 3', lat: 9.0772, lng: 7.3921),
    AbujaDistrict(id: 'lokogoma', name: 'Lokogoma & Sunnyvale', zone: 'Phase 3', lat: 8.9830, lng: 7.4480),
    AbujaDistrict(id: 'galadimawa', name: 'Galadimawa', zone: 'Phase 3', lat: 9.0078, lng: 7.4342),
    AbujaDistrict(id: 'kubwa', name: 'Kubwa', zone: 'Suburbs', lat: 9.1538, lng: 7.3220),
    AbujaDistrict(id: 'lugbe', name: 'Lugbe & Airport Rd', zone: 'Suburbs', lat: 8.9868, lng: 7.3733),
    AbujaDistrict(id: 'dawaki', name: 'Dawaki & Dutse', zone: 'Suburbs', lat: 9.1342, lng: 7.3860),
    AbujaDistrict(id: 'bwari', name: 'Bwari', zone: 'Suburbs', lat: 9.2895, lng: 7.3802),
    AbujaDistrict(id: 'karu-nyanya', name: 'Karu & Nyanya Axis', zone: 'Suburbs', lat: 9.0285, lng: 7.5715),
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

  /// Delivery is every Wednesday and Saturday, Abuja time (UTC+1). Order by
  /// Monday 8 PM for Wednesday, or Thursday 8 PM for Saturday. The server sets
  /// the real date when payment is confirmed; this only tells customers what to expect.
  static ({DateTime nextDate, String nextLabel, String banner}) getDeliverySchedule([DateTime? now]) {
    final wat = (now ?? DateTime.now()).toUtc().add(const Duration(hours: 1));
    var day = DateTime.utc(wat.year, wat.month, wat.day);
    while ((day.weekday != DateTime.wednesday && day.weekday != DateTime.saturday) ||
        !wat.isBefore(day.subtract(const Duration(hours: 28)))) {
      day = day.add(const Duration(days: 1));
    }
    final weekday = DateFormat('EEEE');
    final cutoffDay = weekday.format(day.subtract(const Duration(days: 2)));
    return (
      nextDate: day,
      nextLabel: DateFormat('EEEE, d MMMM').format(day),
      banner: 'Free delivery Wed & Sat · Order by $cutoffDay 8 PM for ${weekday.format(day)}',
    );
  }

  /// "2026-12-23" -> "Wednesday, 23 December"
  static String? formatDeliveryDate(String? isoDate) {
    final date = DateTime.tryParse(isoDate ?? '');
    return date == null ? null : DateFormat('EEEE, d MMMM').format(date);
  }
}
