import 'package:chopel_app/core/utils/platoon_helper.dart';
import 'package:chopel_app/models/soldier.dart';

/// Order-independent, Unicode-safe soldier search helper for IDF Hebrew rosters.
/// Handles reversed names ("פריזה אריאל" vs "אריאל פריזה"), double spaces,
/// non-breaking spaces, RTL/LTR hidden marks from Excel/WhatsApp, commas, and partial tokens.
class SoldierSearchHelper {
  static final RegExp _invisibleChars = RegExp(
    r'[\u200B-\u200F\u202A-\u202E\u2066-\u2069\uFEFF]',
  );
  static final RegExp _separators = RegExp(r'[\u00A0\s,.\-_/\\()"׳״'']+');
  static final RegExp _nonDigits = RegExp(r'\D');

  /// Normalizes text for resilient Hebrew/Latin search.
  static String normalize(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    return raw
        .replaceAll(_invisibleChars, '')
        .replaceAll(_separators, ' ')
        .trim()
        .toLowerCase();
  }

  /// Splits normalized text into non-empty search tokens.
  static List<String> tokenize(String? raw) {
    final norm = normalize(raw);
    if (norm.isEmpty) return const [];
    return norm.split(' ').where((t) => t.isNotEmpty).toList();
  }

  /// Returns true if [soldier] matches [rawQuery] across name (any word order),
  /// personal number, phone number, platoon, allergies, or optional [extraText].
  static bool matchesSoldier(
    Soldier soldier,
    String rawQuery, {
    String? extraText,
  }) {
    final tokens = tokenize(rawQuery);
    if (tokens.isEmpty) return true;

    final normalizedPlatoon = (soldier.platoon != null && soldier.platoon!.trim().isNotEmpty)
        ? '${normalize(soldier.platoon)} ${normalize(PlatoonHelper.formatDisplay(soldier.platoon))}'
        : '';

    final haystack = [
      normalize(soldier.name),
      normalize(soldier.personalNumber),
      normalize(soldier.phoneNumber),
      normalizedPlatoon,
      normalize(soldier.allergies),
      normalize(extraText),
    ].where((s) => s.isNotEmpty).join(' ');

    final digitsHaystack = [
      (soldier.personalNumber ?? '').replaceAll(_nonDigits, ''),
      (soldier.phoneNumber ?? '').replaceAll(_nonDigits, ''),
    ].where((s) => s.isNotEmpty).join(' ');

    // Every typed word/token must match somewhere in the soldier's fields (in ANY order!)
    for (final token in tokens) {
      if (haystack.contains(token)) continue;
      final tokenDigits = token.replaceAll(_nonDigits, '');
      if (tokenDigits.isNotEmpty && digitsHaystack.contains(tokenDigits)) continue;
      return false;
    }

    return true;
  }
}

