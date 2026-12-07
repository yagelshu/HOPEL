import 'package:chopel_app/core/services/battalion_staff_service.dart';
import 'package:chopel_app/core/utils/platoon_helper.dart';
import 'package:intl/intl.dart';

/// Pure analytics & reporting service for end-of-deployment summaries and post-deployment learning.
class DeploymentSummaryService {
  static final RegExp _dispensedItemRegex = RegExp(r'([^,:\n(]+?)\s*\(x(\d+)\)');

  /// Computes structured analytics from raw Supabase rows for a deployment.
  static Map<String, dynamic> computeStats({
    required List<Map<String, dynamic>> cases,
    required List<Map<String, dynamic>> soldiers,
    required List<Map<String, dynamic>> equipment,
    DateTime? startDate,
    DateTime? endDate,
    String? lessonsLearned,
  }) {
    final soldierById = <String, Map<String, dynamic>>{};
    for (final s in soldiers) {
      final id = s['id']?.toString();
      if (id != null && id.isNotEmpty) {
        soldierById[id] = s;
      }
    }

    final categories = <String, int>{};
    final platoons = <String, int>{};
    final dispensedTotals = <String, int>{};
    final uniqueSoldierIds = <String>{};
    final exceptionalCases = <Map<String, dynamic>>[];
    int matabReferrals = 0;

    for (final c in cases) {
      final soldierId = c['soldier_id']?.toString() ?? '';
      if (soldierId.isNotEmpty) uniqueSoldierIds.add(soldierId);

      final soldier = soldierById[soldierId];
      final soldierName = soldier?['name']?.toString().trim() ?? '';
      final rawPlatoon = soldier?['platoon']?.toString();
      final platoonLabel = (rawPlatoon != null && rawPlatoon.trim().isNotEmpty)
          ? PlatoonHelper.formatDisplay(rawPlatoon)
          : 'ללא מחלקה';
      platoons[platoonLabel] = (platoons[platoonLabel] ?? 0) + 1;

      final cat = (c['category']?.toString().trim().isNotEmpty == true)
          ? c['category'].toString().trim()
          : 'שגרת מרפאה';
      categories[cat] = (categories[cat] ?? 0) + 1;

      final desc = c['description']?.toString() ?? '';
      if (cat == BattalionStaffService.matabCategory ||
          cat == 'בדיקת רופא' ||
          desc.contains('בקשת תור לרופא') ||
          desc.contains('ממתין למט"ב') ||
          desc.contains('בדיקת מט"ב')) {
        matabReferrals++;
      }

      // Parse dispensed medications/supplies recorded via InventoryDispenseHelper
      for (final line in desc.split('\n')) {
        if (line.contains('נופק מהמלאי')) {
          final colonIdx = line.indexOf(':');
          final payload = colonIdx >= 0 ? line.substring(colonIdx + 1) : line;
          for (final match in _dispensedItemRegex.allMatches(payload)) {
            final itemName = match.group(1)?.trim() ?? '';
            final qty = int.tryParse(match.group(2) ?? '0') ?? 0;
            if (itemName.isNotEmpty && qty > 0) {
              dispensedTotals[itemName] = (dispensedTotals[itemName] ?? 0) + qty;
            }
          }
        }
      }

      final severity = (c['severity']?.toString().trim() ?? 'שגרה');
      if (severity == 'חירום' || severity == 'דחוף' || severity == 'קריטי') {
        exceptionalCases.add({
          'soldierName': soldierName,
          'platoon': platoonLabel,
          'category': cat,
          'description': desc,
          'severity': severity,
          'date': c['created_date'],
        });
      }
    }

    final sortedCats = categories.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final sortedPlatoons = platoons.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final sortedDispensed = dispensedTotals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    int trackedEquipmentCount = 0;
    int missingEqCount = 0;
    final missingItems = <Map<String, dynamic>>[];

    for (final eq in equipment) {
      final minReq = (eq['minimum_required'] as num?)?.toInt() ?? 0;
      final qty = (eq['quantity'] as num?)?.toInt() ?? 0;
      final status = eq['status']?.toString() ?? '';
      // Skip unstandardized items (e.g. sunscreen with minimum_required == 0) from deficit calculation
      if (minReq <= 0) continue;
      trackedEquipmentCount++;
      if (status == 'MISSING' || qty < minReq) {
        missingEqCount++;
        missingItems.add({
          'name': eq['name']?.toString() ?? 'פריט ללא שם',
          'quantity': qty,
          'minimumRequired': minReq,
          'deficit': (minReq - qty).clamp(1, 9999),
        });
      }
    }

    missingItems.sort((a, b) => (b['deficit'] as int).compareTo(a['deficit'] as int));

    final effectiveEnd = endDate ?? DateTime.now();
    final durationDays = startDate != null
        ? (effectiveEnd.difference(startDate).inDays + 1).clamp(1, 9999)
        : null;

    return {
      'totalCases': cases.length,
      'uniqueSoldiersTreated': uniqueSoldierIds.length,
      'totalSoldiers': soldiers.length,
      'matabReferrals': matabReferrals,
      'urgentCasesCount': exceptionalCases.length,
      'startDate': startDate?.toIso8601String(),
      'endDate': effectiveEnd.toIso8601String(),
      'durationDays': durationDays,
      'categories': sortedCats.map((e) => {'name': e.key, 'count': e.value}).toList(),
      'platoons': sortedPlatoons.map((e) => {'name': e.key, 'count': e.value}).toList(),
      'dispensedItems': sortedDispensed.map((e) => {'name': e.key, 'quantity': e.value}).toList(),
      'exceptionalCases': exceptionalCases,
      'missingEquipment': missingEqCount,
      'totalEquipment': trackedEquipmentCount,
      'missingItems': missingItems,
      'criticalMissing': missingItems.take(5).map((e) => e['name'] as String).toList(),
      'lessonsLearned': (lessonsLearned ?? '').trim(),
      'archivedAt': DateTime.now().toIso8601String(),
    };
  }

  /// Builds a clean, commander-ready Hebrew WhatsApp summary report for the מ"פ / חוג"ד / מט"ב.
  static String buildWhatsAppSummaryReport({
    required String deploymentName,
    required Map<String, dynamic> stats,
    String? unitName,
  }) {
    final sb = StringBuffer();
    final headerUnit = (unitName != null && unitName.trim().isNotEmpty) ? ' | $unitName' : '';
    sb.writeln('📋 *דו"ח סיכום רפואי – סיום תעסוקה*');
    sb.writeln('📍 *$deploymentName*$headerUnit');

    final startStr = _formatDate(stats['startDate']?.toString());
    final endStr = _formatDate(stats['endDate']?.toString());
    final durationDays = stats['durationDays'];
    if (startStr != null && endStr != null) {
      final daysPart = durationDays != null ? ' ($durationDays ימים)' : '';
      sb.writeln('📅 *תקופה:* $startStr – $endStr$daysPart');
    }
    sb.writeln('────────────────────');

    final totalCases = (stats['totalCases'] as num?)?.toInt() ?? 0;
    final uniqueSoldiers = (stats['uniqueSoldiersTreated'] as num?)?.toInt();
    final matabReferrals = (stats['matabReferrals'] as num?)?.toInt() ?? 0;
    final exceptional = (stats['exceptionalCases'] as List?) ?? const [];

    sb.writeln('📊 *נתוני מפתח:*');
    sb.writeln('• סה"כ פניות רפואיות: *$totalCases*');
    if (uniqueSoldiers != null && uniqueSoldiers > 0) {
      sb.writeln('• חיילים שטופלו: *$uniqueSoldiers*');
    }
    if (matabReferrals > 0) {
      sb.writeln('• הפניות לבדיקת מט"ב/רופא: *$matabReferrals*');
    }
    sb.writeln('• אירועים דחופים / חירום: *${exceptional.length}*');

    final categories = (stats['categories'] as List?) ?? const [];
    if (categories.isNotEmpty) {
      sb.writeln('\n🩺 *פילוח תחלואה מוביל:*');
      for (final cat in categories.take(5)) {
        final count = (cat['count'] as num?)?.toInt() ?? 0;
        final pct = totalCases > 0 ? ((count / totalCases) * 100).round() : 0;
        sb.writeln('• ${cat['name']}: $count ($pct%)');
      }
    }

    final platoons = (stats['platoons'] as List?) ?? const [];
    if (platoons.isNotEmpty) {
      sb.writeln('\n🪖 *פילוח פניות לפי מחלקות:*');
      for (final p in platoons) {
        sb.writeln('• ${p['name']}: ${p['count']}');
      }
    }

    final dispensed = (stats['dispensedItems'] as List?) ?? const [];
    if (dispensed.isNotEmpty) {
      sb.writeln('\n💊 *צריכת תרופות וציוד מתכלה (מובילים):*');
      for (final item in dispensed.take(6)) {
        sb.writeln('• ${item['name']}: ${item['quantity']}');
      }
    }

    final totalEq = (stats['totalEquipment'] as num?)?.toInt() ?? 0;
    final missingEq = (stats['missingEquipment'] as num?)?.toInt() ?? 0;
    final readyPct = totalEq == 0 ? 100 : (((totalEq - missingEq) / totalEq) * 100).round();
    sb.writeln('\n🎒 *כשירות ציוד רפואי בסיום:* *$readyPct%*');

    final missingItems = (stats['missingItems'] as List?) ?? const [];
    if (missingItems.isNotEmpty) {
      sb.writeln('חוסרים להשלמה מול החוג"ד:');
      for (final item in missingItems.take(8)) {
        sb.writeln('• ${item['name']} (חסר ${item['deficit']})');
      }
      if (missingItems.length > 8) {
        sb.writeln('• ועוד ${missingItems.length - 8} פריטים נוספים');
      }
    } else if (missingEq == 0) {
      sb.writeln('כל הציוד עומד בתקן – ללא חוסרים.');
    }

    final lessons = (stats['lessonsLearned']?.toString() ?? '').trim();
    if (lessons.isNotEmpty) {
      sb.writeln('\n📝 *לקחים והמלצות לתעסוקה הבאה:*');
      sb.writeln(lessons);
    }

    sb.writeln('────────────────────');
    sb.writeln('הופק ממערכת HOPEL.');
    return sb.toString();
  }

  static String? _formatDate(String? iso) {
    if (iso == null || iso.isEmpty) return null;
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return null;
    return DateFormat('dd/MM/yy').format(parsed);
  }
}

