import 'package:uuid/uuid.dart';

class DefaultEquipmentCatalog {
  /// Official IDF SAP standard equipment catalog for `ארגז חופ"ל` and `הווסט שלי (ציוד חובש)`.
  static const List<Map<String, dynamic>> items = [
    // =========================================================================
    // 1. ארגז חופ"ל - ציוד מתכלה ותרופות
    // =========================================================================
    {'name': 'תכשיר דוחה יתושים', 'category': 'ארגז חופל', 'item_type': 'מתכלה', 'minimum_required': 6},
    {'name': 'קרם זובירקס (2 גרם)', 'category': 'ארגז חופל', 'item_type': 'מתכלה', 'minimum_required': 2},
    {'name': 'קרם הגנה', 'category': 'ארגז חופל', 'item_type': 'מתכלה', 'minimum_required': 0, 'initial_quantity': 1},
    {'name': 'טיפות אף (10 מ"ל)', 'category': 'ארגז חופל', 'item_type': 'מתכלה', 'minimum_required': 5},
    {'name': 'משחת וזלין לבן (10 גרם)', 'category': 'ארגז חופל', 'item_type': 'מתכלה', 'minimum_required': 10},
    {'name': 'פראצטמול / אקמול טבליות (500 מ"ג)', 'category': 'ארגז חופל', 'item_type': 'מתכלה', 'minimum_required': 100},
    {'name': 'דיפירון / אופטלגין טבליות (500 מ"ג)', 'category': 'ארגז חופל', 'item_type': 'מתכלה', 'minimum_required': 50},
    {'name': 'טבליות לטיהור מים (פיוריטבס)', 'category': 'ארגז חופל', 'item_type': 'מתכלה', 'minimum_required': 200},
    {'name': 'טבליות מציצה לחיטוי/כאב גרון', 'category': 'ארגז חופל', 'item_type': 'מתכלה', 'minimum_required': 120},
    {'name': 'אימודיום (2 מ"ג)', 'category': 'ארגז חופל', 'item_type': 'מתכלה', 'minimum_required': 30},
    {'name': 'טבליות לעיסה לצרבת', 'category': 'ארגז חופל', 'item_type': 'מתכלה', 'minimum_required': 48},
    {'name': 'תמיסת כלורהקסידין (100 סמ"ק)', 'category': 'ארגז חופל', 'item_type': 'מתכלה', 'minimum_required': 1},
    {'name': 'תמיסת יודין / פולידין (20 מ"ל)', 'category': 'ארגז חופל', 'item_type': 'מתכלה', 'minimum_required': 2},
    {'name': 'קרם נגד פטריות (ביפונאזול / קלוטרימזול)', 'category': 'ארגז חופל', 'item_type': 'מתכלה', 'minimum_required': 10},
    {'name': 'פונגימון אבקה (30 גרם)', 'category': 'ארגז חופל', 'item_type': 'מתכלה', 'minimum_required': 10},
    {'name': 'מזרק אפי-פן', 'category': 'ארגז חופל', 'item_type': 'מתכלה', 'minimum_required': 1},
    {'name': 'סוכריית אקטיק (Actiq)', 'category': 'ארגז חופל', 'item_type': 'מתכלה', 'minimum_required': 2},
    {'name': 'צמר גפן (100 גרם בשקית)', 'category': 'ארגז חופל', 'item_type': 'מתכלה', 'minimum_required': 1},
    {'name': 'מיקרופור / לייקופלסט (1.5×5 מ\')', 'category': 'ארגז חופל', 'item_type': 'מתכלה', 'minimum_required': 2},
    {'name': 'פדי גזה סטריליים (3×3 אינץ\')', 'category': 'ארגז חופל', 'item_type': 'מתכלה', 'minimum_required': 30},
    {'name': 'פלסטרים', 'category': 'ארגז חופל', 'item_type': 'מתכלה', 'minimum_required': 100},
    {'name': 'תחבושת גאזה / אגד (3 אינץ\')', 'category': 'ארגז חופל', 'item_type': 'מתכלה', 'minimum_required': 30},
    {'name': 'אגד אלסטי (4 אינץ\')', 'category': 'ארגז חופל', 'item_type': 'מתכלה', 'minimum_required': 2},
    {'name': 'תחבושת אישית', 'category': 'ארגז חופל', 'item_type': 'מתכלה', 'minimum_required': 2},
    {'name': 'מקלות עץ עם צמר גפן (6 אינץ\')', 'category': 'ארגז חופל', 'item_type': 'מתכלה', 'minimum_required': 100},
    {'name': 'מחט לואר (21G × 1.5 אינץ\')', 'category': 'ארגז חופל', 'item_type': 'מתכלה', 'minimum_required': 10},

    // =========================================================================
    // 1. ארגז חופ"ל - ציוד קבוע וטפסים
    // =========================================================================
    {'name': 'מספריים לחומר ע"ר (מלע"כ)', 'category': 'ארגז חופל', 'item_type': 'קבוע', 'minimum_required': 1},
    {'name': 'מד חום (דיגיטלי / כספית)', 'category': 'ארגז חופל', 'item_type': 'קבוע', 'minimum_required': 2},
    {'name': 'מד לחץ דם ידני עם שעון', 'category': 'ארגז חופל', 'item_type': 'קבוע', 'minimum_required': 1},
    {'name': 'סטטוסקופ', 'category': 'ארגז חופל', 'item_type': 'קבוע', 'minimum_required': 1},
    {'name': 'פנקס הפניות רופא / מסדר חולים (טופס 102)', 'category': 'ארגז חופל', 'item_type': 'קבוע', 'minimum_required': 1},
    {'name': 'פנקס רישום טיפולים מרפאתיים (טופס 530)', 'category': 'ארגז חופל', 'item_type': 'קבוע', 'minimum_required': 1},
    {'name': 'ארגז עץ (הקופסה עצמה)', 'category': 'ארגז חופל', 'item_type': 'קבוע', 'minimum_required': 1},

    // =========================================================================
    // 2. הווסט שלי (ציוד חובש) - ציוד מתכלה
    // =========================================================================
    {'name': 'אגד אלסטי (4 אינץ\')', 'category': 'וסט חובש', 'item_type': 'מתכלה', 'minimum_required': 2},
    {'name': 'תחבושת אישית (בערכה המתכלה)', 'category': 'וסט חובש', 'item_type': 'מתכלה', 'minimum_required': 2},
    {'name': 'פראצטמול / אקמול טבליות (500 מ"ג)', 'category': 'וסט חובש', 'item_type': 'מתכלה', 'minimum_required': 20},
    {'name': 'אקמול קפליות (500 מ"ג)', 'category': 'וסט חובש', 'item_type': 'מתכלה', 'minimum_required': 2},
    {'name': 'סוכריית אקטיק (Actiq)', 'category': 'וסט חובש', 'item_type': 'מתכלה', 'minimum_required': 2},
    {'name': 'פדי גזה סטריליים (3×3 אינץ\')', 'category': 'וסט חובש', 'item_type': 'מתכלה', 'minimum_required': 10},
    {'name': 'כפפות רפואיות חד פעמיות (בינוני וגדול)', 'category': 'וסט חובש', 'item_type': 'מתכלה', 'minimum_required': 10},
    {'name': 'ונפלון כתום 14G', 'category': 'וסט חובש', 'item_type': 'מתכלה', 'minimum_required': 2},
    {'name': 'ונפלון ירוק 18G', 'category': 'וסט חובש', 'item_type': 'מתכלה', 'minimum_required': 2},
    {'name': 'משולשי בד', 'category': 'וסט חובש', 'item_type': 'מתכלה', 'minimum_required': 4},
    {'name': 'שקית נוזלים לעירוי (הרטמן 500 מ"ל / 1 ליטר / סליין 500 מ"ל)', 'category': 'וסט חובש', 'item_type': 'מתכלה', 'minimum_required': 1},
    {'name': 'אמפולות סליין (10 מ"ל)', 'category': 'וסט חובש', 'item_type': 'מתכלה', 'minimum_required': 4},
    {'name': 'מזרק 5 סמ"ק', 'category': 'וסט חובש', 'item_type': 'מתכלה', 'minimum_required': 2},
    {'name': 'מחט לואר (21G × 1.5 אינץ\')', 'category': 'וסט חובש', 'item_type': 'מתכלה', 'minimum_required': 2},
    {'name': 'תחבושת גאזה / אגד (3 אינץ\')', 'category': 'וסט חובש', 'item_type': 'מתכלה', 'minimum_required': 5},
    {'name': 'מיקרופור / לייקופלסט (1.5×5 מ\')', 'category': 'וסט חובש', 'item_type': 'מתכלה', 'minimum_required': 1},
    {'name': 'פדים סטריליים לחיטוי עור', 'category': 'וסט חובש', 'item_type': 'מתכלה', 'minimum_required': 2},
    {'name': 'סט עירוי נוזלים', 'category': 'וסט חובש', 'item_type': 'מתכלה', 'minimum_required': 1},

    // =========================================================================
    // 2. הווסט שלי (ציוד חובש) - ציוד קבוע
    // =========================================================================
    {'name': 'תחבושת אישית אלסטית / תחבושת שדה קטנה', 'category': 'וסט חובש', 'item_type': 'קבוע', 'minimum_required': 2},
    {'name': 'תחבושת המוסטטית לעצירת דימומים / קומבאט גאז (10×10)', 'category': 'וסט חובש', 'item_type': 'קבוע', 'minimum_required': 1},
    {'name': 'מעביר אוויר (AW פלסטי מס\' 3)', 'category': 'וסט חובש', 'item_type': 'קבוע', 'minimum_required': 2},
    {'name': 'מספריים לחומר ע"ר (מלע"כ)', 'category': 'וסט חובש', 'item_type': 'קבוע', 'minimum_required': 1},
    {'name': 'חוסם ורידים', 'category': 'וסט חובש', 'item_type': 'קבוע', 'minimum_required': 1},
    {'name': 'חוסם עורקים CAT', 'category': 'וסט חובש', 'item_type': 'קבוע', 'minimum_required': 2},
    {'name': 'חוסם עורקים גומי סיליקון', 'category': 'וסט חובש', 'item_type': 'קבוע', 'minimum_required': 1},
    {'name': 'פנס מצח / פנס רפואי', 'category': 'וסט חובש', 'item_type': 'קבוע', 'minimum_required': 1},
    {'name': 'מד חום', 'category': 'וסט חובש', 'item_type': 'קבוע', 'minimum_required': 1},
    {'name': 'שמיכת הצלה (מילוט)', 'category': 'וסט חובש', 'item_type': 'קבוע', 'minimum_required': 1},
    {'name': 'תחבושת קרליקס / גזה דחוסה', 'category': 'וסט חובש', 'item_type': 'קבוע', 'minimum_required': 1},
    {'name': 'תחבושת אלסטית לבנה', 'category': 'וסט חובש', 'item_type': 'קבוע', 'minimum_required': 1},
    {'name': 'מד סטורציה לאצבע (MD300)', 'category': 'וסט חובש', 'item_type': 'קבוע', 'minimum_required': 1},
    {'name': 'תחבושת נגד כוויה / תחבושת מטלין', 'category': 'וסט חובש', 'item_type': 'קבוע', 'minimum_required': 1},
  ];

  static List<Map<String, dynamic>> buildRowsForUnit(
    String unitId, {
    List<Map<String, dynamic>>? catalogSource,
  }) {
    const uuid = Uuid();
    final source = (catalogSource != null && catalogSource.isNotEmpty) ? catalogSource : items;
    return source.map((item) {
      final minReq = (item['minimum_required'] as num?)?.toInt() ?? 1;
      final initQty = (item['initial_quantity'] as num?)?.toInt() ?? minReq;
      return <String, dynamic>{
        'id': uuid.v4(),
        'name': item['name'],
        'quantity': initQty,
        'minimum_required': minReq,
        'status': 'IN_STOCK',
        'category': item['category'] ?? 'וסט חובש',
        'item_type': item['item_type'] ?? 'מתכלה',
        'unit_id': unitId,
      };
    }).toList();
  }

  /// Builds the official SAP `ארגז חופ"ל` rows for [unitId].
  static List<Map<String, dynamic>> buildCompanyBoxRows(String unitId) {
    const uuid = Uuid();
    final boxTemplate = items.where((item) => item['category'] == 'ארגז חופל');
    return boxTemplate.map((item) {
      final minReq = (item['minimum_required'] as num?)?.toInt() ?? 1;
      final initQty = (item['initial_quantity'] as num?)?.toInt() ?? minReq;
      return <String, dynamic>{
        'id': uuid.v4(),
        'name': item['name'],
        'quantity': initQty,
        'minimum_required': minReq,
        'status': 'IN_STOCK',
        'category': 'ארגז חופל',
        'item_type': item['item_type'] ?? 'מתכלה',
        'unit_id': unitId,
      };
    }).toList();
  }

  /// Builds the standard IDF `וסט חובש` rows assigned personally to [medicId].
  static List<Map<String, dynamic>> buildMedicVestRows(String unitId, String medicId) {
    const uuid = Uuid();
    final vestTemplate = items.where((item) => item['category'] == 'וסט חובש');
    return vestTemplate.map((item) {
      final minReq = (item['minimum_required'] as num?)?.toInt() ?? 1;
      final initQty = (item['initial_quantity'] as num?)?.toInt() ?? minReq;
      return <String, dynamic>{
        'id': uuid.v4(),
        'name': item['name'],
        'quantity': initQty,
        'minimum_required': minReq,
        'status': 'IN_STOCK',
        'category': 'וסט חובש::$medicId',
        'item_type': item['item_type'] ?? 'מתכלה',
        'unit_id': unitId,
      };
    }).toList();
  }
}
