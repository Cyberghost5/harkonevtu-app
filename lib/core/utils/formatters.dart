import 'package:intl/intl.dart';

class AppFormatters {
  static final NumberFormat _amountFormatter = NumberFormat('#,##0.00', 'en_US');
  static final NumberFormat _integerFormatter = NumberFormat('#,##0', 'en_US');

  /// Formats amount with thousand separators and 2 decimal places.
  /// Example: 15000 -> "15,000.00"
  static String formatAmount(num amount) {
    return _amountFormatter.format(amount);
  }

  /// Formats amount without trailing zeros if integer, e.g. 15000 -> "15,000"
  static String formatInteger(num amount) {
    return _integerFormatter.format(amount);
  }

  /// Formats amount with currency symbol.
  /// Example: (15000, '₦') -> "₦15,000.00"
  static String formatCurrency(num amount, [String symbol = '₦']) {
    return '$symbol${_amountFormatter.format(amount)}';
  }

  /// Formats raw date string or DateTime object into professional human readable format.
  /// Example: "2026-09-03T18:08:59.000000Z" -> "Sep 03, 2026 • 06:08 PM"
  static String formatDate(dynamic dateInput) {
    if (dateInput == null) return '';
    final str = dateInput.toString().trim();
    if (str.isEmpty) return '';

    try {
      DateTime dt;
      if (dateInput is DateTime) {
        dt = dateInput.toLocal();
      } else {
        dt = DateTime.parse(str).toLocal();
      }
      return DateFormat('MMM dd, yyyy • hh:mm a').format(dt);
    } catch (_) {
      return str;
    }
  }

  /// Short date format: "Sep 03, 2026"
  static String formatShortDate(dynamic dateInput) {
    if (dateInput == null) return '';
    final str = dateInput.toString().trim();
    if (str.isEmpty) return '';

    try {
      DateTime dt;
      if (dateInput is DateTime) {
        dt = dateInput.toLocal();
      } else {
        dt = DateTime.parse(str).toLocal();
      }
      return DateFormat('MMM dd, yyyy').format(dt);
    } catch (_) {
      return str;
    }
  }

  /// Sanitizes phone number to standard Nigerian 11-digit format (e.g. 08012345678).
  /// Strips spaces, dashes, brackets, +234, 234, trunk prefixes, and adds leading 0 if omitted.
  static String sanitizePhoneNumber(String raw) {
    if (raw.isEmpty) return '';

    // Strip everything except numeric digits
    var cleaned = raw.replaceAll(RegExp(r'\D'), '');

    // Handle +234 (0) 80... -> digits become 234080...
    if (cleaned.startsWith('2340')) {
      cleaned = '0${cleaned.substring(4)}';
    }
    // Handle 0234...
    else if (cleaned.startsWith('0234')) {
      cleaned = '0${cleaned.substring(4)}';
    }
    // Handle standard international +23480... / 23480...
    else if (cleaned.startsWith('234') && cleaned.length >= 13) {
      cleaned = '0${cleaned.substring(3)}';
    }
    // Handle 10-digit number without leading zero (e.g. 8012345678, 7012345678, 9012345678)
    else if (cleaned.length == 10 && RegExp(r'^[789]').hasMatch(cleaned)) {
      cleaned = '0$cleaned';
    }

    // If longer than 11 digits and starts with 0, take first 11 digits
    if (cleaned.length > 11 && cleaned.startsWith('0')) {
      cleaned = cleaned.substring(0, 11);
    }

    return cleaned;
  }

  /// Sanitizes any phone number into standard Nigerian 11-digit format (e.g. 08012345678).
  /// Strips out all non-digit characters, handles international dialing codes (+234, 234),
  /// trunk prefixes (2340, 0234), and missing leading zeros (e.g. 8031234567 -> 08031234567).
  static String sanitizePhoneNumber(String raw) {
    var cleaned = raw.replaceAll(RegExp(r'\D'), '');

    // Handle +234 (0) 80... or similar formats
    if (cleaned.startsWith('2340')) {
      cleaned = '0${cleaned.substring(4)}';
    } else if (cleaned.startsWith('0234')) {
      cleaned = '0${cleaned.substring(4)}';
    } else if (cleaned.startsWith('234') && cleaned.length >= 13) {
      cleaned = '0${cleaned.substring(3)}';
    } else if (cleaned.length == 10 && RegExp(r'^[789]').hasMatch(cleaned)) {
      cleaned = '0$cleaned';
    }

    if (cleaned.length > 11 && cleaned.startsWith('0')) {
      cleaned = cleaned.substring(0, 11);
    }

    return cleaned;
  }
}
