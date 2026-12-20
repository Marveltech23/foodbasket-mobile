import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:intl/intl.dart';

class SecurityUtils {
  static const int maxRawPhotoBytes = 5 * 1024 * 1024; // 5 MB raw upload cap
  static const int maxImageDimension = 4096; // Prevent pixel flood / decompression bomb
  static const int maxEncodedDataUrlChars = 320000; // Matches Postgres 350 KB RLS cap

  static final NumberFormat _nairaFormat = NumberFormat('#,##0', 'en_NG');

  static String formatNaira(num amount) => '₦${_nairaFormat.format(amount.round())}';

  /// Generates a cryptographically secure random hex ID.
  static String generateSecureId(String prefix, {int byteLength = 8}) {
    final rng = Random.secure();
    final bytes = List<int>.generate(byteLength, (_) => rng.nextInt(256));
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return prefix.isEmpty ? hex : '$prefix-$hex';
  }

  /// Inspects raw binary magic bytes — never trusts file names or browser/OS MIME strings.
  /// Permits ONLY genuine JPEG, PNG, or WebP headers.
  static String? detectRealImageFormat(Uint8List bytes) {
    if (bytes.length < 12) return null;
    // JPEG: FF D8 FF
    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) return 'jpeg';
    // PNG: 89 50 4E 47 0D 0A 1A 0A
    if (bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A) {
      return 'png';
    }
    // WebP: RIFF....WEBP
    if (bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'webp';
    }
    return null;
  }

  /// Full storefront photo security pipeline:
  /// 1) Rejects empty or > 5 MB raw files
  /// 2) Inspects magic bytes (blocks SVG/HTML/JS/PHP/PDF/EXE/polyglots)
  /// 3) Decodes pixel bitmap & caps dimensions <= 4096x4096
  /// 4) Resizes & re-encodes fresh JPEG (strips all EXIF/GPS & embedded payloads)
  /// 5) Hard-caps final base64 Data URL <= 320 KB for safe Supabase RLS insertion
  static ({bool ok, String? dataUrl, String? error}) sanitizeStorefrontPhoto(Uint8List rawBytes) {
    if (rawBytes.isEmpty) {
      return (ok: false, dataUrl: null, error: 'Selected photo is empty.');
    }
    if (rawBytes.length > maxRawPhotoBytes) {
      return (ok: false, dataUrl: null, error: 'Photo is too large (max 5 MB allowed).');
    }

    final format = detectRealImageFormat(rawBytes);
    if (format == null) {
      return (
        ok: false,
        dataUrl: null,
        error: 'Security check rejected this file: only genuine JPEG, PNG, or WebP photos are allowed.',
      );
    }

    final decoded = img.decodeImage(rawBytes);
    if (decoded == null ||
        decoded.width <= 0 ||
        decoded.height <= 0 ||
        decoded.width > maxImageDimension ||
        decoded.height > maxImageDimension) {
      return (
        ok: false,
        dataUrl: null,
        error: 'Photo dimensions are invalid or exceed ${maxImageDimension}x$maxImageDimension px.',
      );
    }

    // Re-encode clean JPEG pixels (strips EXIF GPS metadata + trailing payloads)
    img.Image resized = decoded;
    if (decoded.width > 640 || decoded.height > 640) {
      resized = decoded.width >= decoded.height
          ? img.copyResize(decoded, width: 640)
          : img.copyResize(decoded, height: 640);
    }

    var encodedJpg = img.encodeJpg(resized, quality: 72);
    var dataUrl = 'data:image/jpeg;base64,${base64Encode(encodedJpg)}';

    if (dataUrl.length > 260000) {
      final smaller = resized.width >= resized.height
          ? img.copyResize(resized, width: 480)
          : img.copyResize(resized, height: 480);
      encodedJpg = img.encodeJpg(smaller, quality: 58);
      dataUrl = 'data:image/jpeg;base64,${base64Encode(encodedJpg)}';
    }

    if (dataUrl.length > maxEncodedDataUrlChars) {
      return (
        ok: false,
        dataUrl: null,
        error: 'Photo is still too large after compression. Please retake a clearer photo.',
      );
    }

    return (ok: true, dataUrl: dataUrl, error: null);
  }

  /// Sanitizes custom shopping list quantity text: allows positive numbers, decimals (1.5), or fractions (1/2).
  /// Strictly rejects -1, 0, leading zeros, and HTML/script tags.
  static String sanitizeQuantityInput(String raw) {
    final withoutTags = raw.replaceAll(RegExp(r'<[^>]*>'), '');
    final cleaned = withoutTags
        .replaceAll(RegExp(r'[^0-9./]'), '')
        .replaceFirst(RegExp(r'^0+(?=[1-9])'), '');
    final limited = cleaned.length > 10 ? cleaned.substring(0, 10) : cleaned;
    if (limited == '0' || limited == '/' || limited == '.') return '';
    return limited;
  }

  static final RegExp _positiveQtyRegex = RegExp(
    r'^(?:[1-9][0-9]*(?:\.[0-9]{1,2})?|0?\.[1-9][0-9]?|[1-9][0-9]*\/[1-9][0-9]*)$',
  );

  static bool isValidPositiveQuantity(String raw) => _positiveQtyRegex.hasMatch(raw.trim());

  /// Strips ASCII control bytes and trims user text safely.
  static String sanitizePlainText(String raw, {int maxLength = 400}) {
    final stripped = raw.replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]'), '').trim();
    return stripped.length > maxLength ? stripped.substring(0, maxLength) : stripped;
  }

  /// Validates strictly safe HTTPS URLs for external launches or images.
  static bool isSafeHttpsUrl(String? rawUrl) {
    final clean = (rawUrl ?? '').trim();
    if (clean.isEmpty) return false;
    final uri = Uri.tryParse(clean);
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
  }

  /// Normalizes Nigerian phone number for tel: / WhatsApp links (strips all non-digits).
  static String normalizeNigerianPhoneForWhatsApp(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('234') && digits.length >= 13) return digits;
    if (digits.startsWith('0') && digits.length >= 11) return '234${digits.substring(1)}';
    if (digits.length == 10 && RegExp(r'^[789]').hasMatch(digits)) return '234$digits';
    return digits;
  }
}
