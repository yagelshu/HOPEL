import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Hybrid IDF field-medic clinical decision helper and allergy cross-checker.
/// 1. When online & deployed, calls the secure Supabase Edge Function (`clinical-copilot` -> Gemini AI)
///    with strictly anonymous clinical text (zero soldier PII) and enforces deterministic allergy blocks on top.
/// 2. When offline, slow (>6.5s), or unconfigured, falls back seamlessly to the comprehensive local engine in 0ms.
class MedicalCopilotService {
  static const String edgeFunctionName = 'clinical-copilot';
  static const Duration cloudTimeout = Duration(milliseconds: 6500);

  static final RegExp _prolongedDaysRegex = RegExp(
    r'(\b[4-9]\s*ימים|\b[1-9]\d+\s*ימים|שבוע|שבועיים|ממושך|מתמשך|כמה ימים|מספר ימים)',
  );

  /// Analyzes [complaint], optional free-text [notes], known [allergies], and optional vitals.
  Future<Map<String, dynamic>> analyzeSymptoms(
    String complaint, {
    String? notes,
    String? allergies,
    double? temperature,
    int? heartRate,
    String? bloodPressure,
    int? spo2,
    bool useCloudAi = true,
  }) async {
    final combinedText = [complaint.trim(), (notes ?? '').trim()]
        .where((s) => s.isNotEmpty)
        .join(' ');
    final trimmedAllergies = (allergies ?? '').trim();

    if (combinedText.isEmpty &&
        temperature == null &&
        heartRate == null &&
        (bloodPressure == null || bloodPressure.trim().isEmpty) &&
        spo2 == null) {
      return {
        'diagnosis': 'לא סופק תיאור מספיק',
        'treatment': 'נא להזין תלונה, הערות חופשיות או מדדים לקבלת הנחיות טיפול.',
        'redFlags': <String>[],
        'medications': <String>[],
        'followUpQuestions': <String>[],
        'source': 'local',
        'allergyWarnings': trimmedAllergies.isNotEmpty
            ? <String>['רגישות רשומה בתיק החייל: $trimmedAllergies']
            : <String>[],
      };
    }

    if (useCloudAi) {
      final aiResult = await _tryCloudAiAnalysis(
        complaint: complaint.trim(),
        notes: (notes ?? '').trim(),
        allergies: trimmedAllergies,
        temperature: temperature,
        heartRate: heartRate,
        bloodPressure: bloodPressure?.trim(),
        spo2: spo2,
      );
      if (aiResult != null) {
        return aiResult;
      }
    }

    return _analyzeLocally(
      combinedText: combinedText,
      trimmedAllergies: trimmedAllergies,
      temperature: temperature,
      heartRate: heartRate,
      bloodPressure: bloodPressure,
      spo2: spo2,
    );
  }

  Future<Map<String, dynamic>?> _tryCloudAiAnalysis({
    required String complaint,
    required String notes,
    required String allergies,
    double? temperature,
    int? heartRate,
    String? bloodPressure,
    int? spo2,
  }) async {
    try {
      final client = Supabase.instance.client;
      final vitals = <String, dynamic>{
        if (temperature != null) 'temperature': temperature,
        if (heartRate != null) 'heartRate': heartRate,
        if (bloodPressure != null && bloodPressure.isNotEmpty) 'bloodPressure': bloodPressure,
        if (spo2 != null) 'spo2': spo2,
      };

      final response = await client.functions
          .invoke(
            edgeFunctionName,
            body: {
              'complaint': complaint,
              'notes': notes,
              'allergies': allergies,
              'vitals': vitals,
            },
          )
          .timeout(cloudTimeout);

      if (response.status != 200 || response.data is! Map) {
        return null;
      }

      final data = Map<String, dynamic>.from(response.data as Map);
      final diagnosis = data['diagnosis']?.toString().trim() ?? '';
      final treatment = data['treatment']?.toString().trim() ?? '';
      if (diagnosis.isEmpty || treatment.isEmpty) {
        return null;
      }

      final aiMeds = (data['medications'] as List? ?? const [])
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
      final aiRedFlags = (data['redFlags'] as List? ?? const [])
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
      final aiFollowUps = (data['followUpQuestions'] as List? ?? const [])
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();

      // Always enforce deterministic hard allergy safety gate on top of AI output
      final allergyCheck = checkAllergyConflicts(
        allergies: allergies,
        recommendedMedications: aiMeds,
      );

      return {
        'diagnosis': diagnosis,
        'treatment': treatment,
        'redFlags': aiRedFlags,
        'medications': allergyCheck.safeMedications,
        'allergyWarnings': allergyCheck.warnings,
        'followUpQuestions': aiFollowUps,
        'source': 'ai',
      };
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> _analyzeLocally({
    required String combinedText,
    required String trimmedAllergies,
    double? temperature,
    int? heartRate,
    String? bloodPressure,
    int? spo2,
  }) {

    final lower = combinedText.toLowerCase();
    final List<String> diagnoses = [];
    final List<String> treatments = [];
    final List<String> redFlags = [];
    final List<String> medications = [];

    bool containsAny(List<String> keywords) => keywords.any(lower.contains);

    final hasProlongedDuration = _prolongedDaysRegex.hasMatch(lower);
    final hasNightWaking = containsAny(['בלילה', 'מעיר', 'התעורר', 'לא ישן', 'שינה']);

    // 1. Respiratory: Cough, Phlegm (ליחה/לחה), Bronchitis, Shortness of Breath, Asthma
    final hasCough = containsAny(['שיעול', 'משתעל', 'שעול', 'ליחה', 'לחה', 'כיח', 'ברונכיט']);
    final hasDyspnea = containsAny([
      'קוצר נשימה',
      'קשיי נשימה',
      'קשה לנשום',
      'צפצופים',
      'אסתמה',
      'אסטמה',
      'נשמת',
      'חנק',
    ]);
    if (hasCough || hasDyspnea) {
      final hasPhlegm = containsAny(['ליחה', 'לחה', 'כיח']);
      if (hasDyspnea) {
        diagnoses.add('חשד למצוקה נשימתית / התקף אסתמה / דלקת ריאות');
        treatments.add(
          '• נשימה: הושבה זקופה, מדידת סטורציה (SpO2), קצב נשימה, דופק וחום מיידית. עדכון דחוף למט"ב/רופא.',
        );
        redFlags.addAll([
          'סטורציה מתחת ל-95%',
          'קושי בהשלמת משפטים או שימוש בשרירי עזר',
          'כיחלון בשפתיים או דופק מהיר מעל 110',
        ]);
      } else if (hasPhlegm) {
        diagnoses.add(
          hasProlongedDuration || hasNightWaking
              ? 'שיעול לח ממושך (חשד לברונכיטיס / דלקת בדרכי הנשימה התחתונות)'
              : 'שיעול לח / זיהום בדרכי הנשימה',
        );
        treatments.add(
          '• שיעול וליחה: מדידת סטורציה (SpO2) וחום חובה. שתייה חמה ומרובה, מנוחה, הימנעות מעישון/אבק והפניה למט"ב להאזנה לריאות${hasProlongedDuration || hasNightWaking ? ' (במיוחד לאור משך השיעול / הפרעה לשינה)' : ''}.',
        );
        redFlags.addAll([
          'סטורציה מתחת ל-95% או קוצר נשימה במאמץ/מנוחה',
          'ליחה דמית או חום מעל 38.5',
          'כאב בחזה המחמיר בנשימה עמוקה',
        ]);
      } else {
        diagnoses.add(
          hasProlongedDuration || hasNightWaking
              ? 'שיעול יבש ממושך / גירוי דרכי נשימה (שקול אסתמה או זיהום ויראלי)'
              : 'שיעול יבש / זיהום ויראלי בדרכי הנשימה העליונות',
        );
        treatments.add(
          '• שיעול: מדידת סטורציה וחום, שתייה מרובה והרגעת גרון. אם נמשך מעל 5 ימים או מעיר בלילה – הפניה לבדיקת רופא/מט"ב להאזנה לריאות.',
        );
        redFlags.addAll([
          'קוצר נשימה או צפצופים בנשימה',
          'סטורציה מתחת ל-95%',
          'חום גבוה מעל 38.5 או כאב בחזה',
        ]);
      }
      medications.addAll(['טבליות מציצה (לכסניות) לחיטוי/כאב גרון', 'פראצטמול / אקמול טבליות (500 מ"ג) – במקרה של חום/כאבים']);
    }

    // 2. Chest pain / Palpitations
    if (containsAny(['כאב בחזה', 'כאבים בחזה', 'לחץ בחזה', 'דפיקות לב', 'חזה'])) {
      diagnoses.add('כאב בחזה / תלונה לבבית-נשימתית – דורש בירור דחוף');
      treatments.add(
        '• חזה: מנוחה מיידית בישיבה, מדידת דופק, ל"ד, סטורציה וחום, ועדכון מיידי למט"ב/רופא (לשקול אק"ג ופינוי).',
      );
      redFlags.addAll([
        'כאב לוחץ המקרין ליד שמאל, לסת או גב',
        'הזעה קרה, בחילה או קוצר נשימה',
        'ל"ד נמוך, דופק לא סדיר או סחרחורת',
      ]);
    }

    // 3. GI: Stomach, Diarrhea, Nausea/Vomiting, Heartburn, Constipation
    if (containsAny(['בטן', 'שלשול', 'שלשולים', 'גסטרו', 'הקאה', 'הקאות', 'מקיא', 'בחילה', 'בחילות'])) {
      diagnoses.add('חשד לגסטרואנטריטיס / זיהום במערכת העיכול');
      treatments.add(
        '• בטן/שלשולים/הקאות: מנוחה, שתייה בלגימות קטנות ותכופות, מעקב חום ומספר יציאות. לשים לב אם יש חיילים נוספים מאותה מחלקה (חשד להתפרצות).',
      );
      redFlags.addAll([
        'חום מעל 38.5 לאורך זמן או דם בצואה',
        'הקאות בלתי פוסקות ללא יכולת לשתות',
        'כאב ממוקד בבטן ימנית תחתונה או בטן קשה (גירוי צפקי)',
      ]);
      if (containsAny(['שלשול', 'שלשולים'])) {
        medications.add('אימודיום (2 מ"ג) – רק אם אין חום גבוה ואין דם בצואה');
      }
      medications.add('פראצטמול / אקמול טבליות (500 מ"ג)');
    }

    if (containsAny(['צרבת', 'ריפלוקס', 'חומציות'])) {
      diagnoses.add('צרבת / ריפלוקס קיבתי');
      treatments.add('• צרבת: הימנעות מאוכל שומני/חריף/קפאין ומשכיבה מיד לאחר האוכל. לשלול כאב לבבי אם מקרין או מלווה בקוצר נשימה.');
      redFlags.add('כאב לוחץ בחזה, הזעה קרה או קושי בבליעה');
      medications.add('טבליות לעיסה לצרבת');
    }

    if (containsAny(['עצירות', 'טחור', 'טחורים'])) {
      diagnoses.add('עצירות / אי-נוחות במערכת העיכול התחתונה');
      treatments.add('• עצירות/טחורים: הגברת שתייה, תזונה עשירה בסיבים, היגיינה מקומית. בהימצאות דימום משמעותי או כאב עז – הפניה לרופא.');
      redFlags.add('דימום רקטלי משמעותי, הקאות או היעדר גזים מוחלט');
    }

    // 4. ENT: Throat, Nose/Sinuses, Ears
    if (containsAny(['גרון', 'שקדים', 'בליעה', 'צרידות', 'דלקת גרון'])) {
      diagnoses.add('חשד לדלקת גרון (ויראלית / חיידקית)');
      treatments.add('• גרון: בדיקת לוע עם פנס (אודם/תפליטים), מישוש בלוטות צוואר, מדידת חום. במידת הצורך הפניה למט"ב למשטח גרון.');
      redFlags.addAll(['קושי בבליעת רוק או ריור', 'קושי בפתיחת פה או קוצר נשימה', 'נפיחות חד-צדדית ניכרת בגרון']);
      medications.addAll([
        'טבליות מציצה (לכסניות) לחיטוי/כאב גרון',
        'פראצטמול / אקמול טבליות (500 מ"ג)',
        'אנטיביוטיקה (פניצילין / מוקסיפן – רק באישור רופא)',
      ]);
    }

    if (containsAny(['נזלת', 'אף סתום', 'גודש באף', 'סינוס', 'סינוסיטיס', 'צינון', 'מצונן'])) {
      diagnoses.add('זיהום ויראלי בדרכי הנשימה העליונות / גודש אפי');
      treatments.add('• אף/סינוסים: שתייה מרובה, מנוחה, מדידת חום. אם יש לחץ פנים חזק מעל שבוע או החמרה דו-שלבית – הפניה לרופא.');
      redFlags.addAll(['נפיחות או אודם סביב העיניים', 'כאב ראש עז עם קשיון עורף או חום גבוה']);
      medications.addAll(['טיפות אף (10 מ"ל) – לשימוש קצר של עד 3–5 ימים', 'פראצטמול / אקמול טבליות (500 מ"ג)']);
    }

    if (containsAny(['דימום מהאף', 'דם מהאף', 'אפיסטקסיס'])) {
      diagnoses.add('דימום מהאף (אפיסטקסיס)');
      treatments.add('• דימום מהאף: הטיית ראש קדימה (לא אחורה!), לחיצה רציפה על החלק הרך של האף למשך 10–15 דקות, קירור גשר האף ומדידת ל"ד.');
      redFlags.addAll(['דימום שאינו פוסק לאחר 20 דקות לחץ רציף', 'ל"ד גבוה מאוד או חבלת ראש/אף']);
    }

    if (containsAny(['אוזן', 'אוזניים', 'שמיעה', 'טנטון', 'צלצול באוזן'])) {
      diagnoses.add('חשד לדלקת אוזן / פגיעת רעש');
      treatments.add('• אוזניים: מדידת חום, בירור חשיפה לירי/פיצוץ או מים, והפניה למט"ב לבדיקת אוטוסקופ. לא להכניס טיפות אם יש חשד לקרע בעור התוף/הפרשה.');
      redFlags.addAll(['הפרשה דמית/מוגלתית מהאוזן', 'נפיחות/רגישות מאחורי האוזן', 'סחרחורת עזה או ירידה פתאומית בשמיעה לאחר ירי']);
      medications.addAll(['פראצטמול / אקמול טבליות (500 מ"ג)', 'דיפירון / אופטלגין טבליות (500 מ"ג)']);
    }

    // 5. Eyes
    if (containsAny(['עין', 'עיניים', 'דלקת עיניים', 'גוף זר בעין', 'טשטוש ראייה', 'דמעת'])) {
      diagnoses.add('תלונה עינית (גירוי / דלקת / חשד לגוף זר)');
      treatments.add('• עיניים: שטיפה עדינה עם אמפולת סליין (0.9%), הימנעות משפשוף העין והסרת עדשות מגע. בחשד לגוף זר חודר/כוויה כימית – כיסוי עדין ופינוי מיידי לרופא.');
      redFlags.addAll(['פגיעה בחדות הראייה או רגישות קשה לאור', 'חבלה ישירה / כימיקל בעין', 'כאב עז בעין שלא חולף לאחר שטיפה']);
      medications.add('אמפולות סליין (10 מ"ל) לשטיפת העין');
    }

    // 6. Dental & Mouth (Teeth, Herpes/Cold sores, Aphthae)
    if (containsAny(['שן', 'שיניים', 'חניכיים', 'לסת'])) {
      diagnoses.add('כאב שיניים / חשד לזיהום דנטלי');
      treatments.add('• שיניים: שיכוך כאבים, מדידת חום, בדיקת נפיחות בלחי/לסת והפניה לרופא שיניים צבאי/מט"ב.');
      redFlags.addAll(['נפיחות מתפשטת לפנים, לעין או לצוואר', 'חום גבוה או קושי בפתיחת פה/בליעה']);
      medications.addAll(['פראצטמול / אקמול טבליות (500 מ"ג)', 'דיפירון / אופטלגין טבליות (500 מ"ג)']);
    }

    if (containsAny(['הרפס', 'פצע בשפה', 'שפתיים'])) {
      diagnoses.add('חשד להרפס שפתיים (Herpes Labialis)');
      treatments.add('• הרפס שפתיים: מריחה מקומית עם מקלון/ידיים שטופות, שמירה על היגיינה ואי-שיתוף כוסות/ציוד אישי.');
      redFlags.add('התפשטות נגעים לאזור העין או חום גבוה');
      medications.add('קרם זובירקס (2 גרם)');
    }

    // 7. Urinary Tract (UTI / Flank pain)
    if (containsAny(['שתן', 'צריבה בשתן', 'דלקת בשתן', 'דם בשתן', 'מותן', 'כליה'])) {
      diagnoses.add('חשד לדלקת בדרכי השתן (UTI) / אבן בכליה');
      treatments.add('• דרכי שתן: שתייה מרובה, מדידת חום ובירור כאבי מותן. הפניה לרופא/מט"ב לבדיקת שתן וטיפול מותאם.');
      redFlags.addAll(['חום גבוה עם צמרמורות וכאבי מותן (חשד לפיילונפריטיס)', 'דם גלוי בשתן או חוסר יכולת להטיל שתן']);
      medications.add('פראצטמול / אקמול טבליות (500 מ"ג)');
    }

    // 8. Headache, Dizziness, Dehydration, Heat Illness, Fainting
    if (containsAny(['ראש', 'מיגרנה'])) {
      diagnoses.add('כאב ראש / חשד להתייבשות או עומס');
      treatments.add('• כאב ראש: מנוחה במקום מוצל/חשוך, שתייה מרובה, מדידת ל"ד, דופק וחום.');
      redFlags.addAll(['כאב ראש פתאומי ועוצמתי מאוד', 'חום עם קשיון עורף או בלבול', 'הקאות מרובות, חבלת ראש או טשטוש ראייה']);
      medications.addAll(['פראצטמול / אקמול טבליות (500 מ"ג)', 'דיפירון / אופטלגין טבליות (500 מ"ג)']);
    }

    if (containsAny(['סחרחורת', 'התעלף', 'התעלפות', 'עילפון', 'התייבשות', 'מכת חום', 'עומס חום'])) {
      diagnoses.add('חשד להתייבשות / התעלפות / פגיעת חום');
      treatments.add('• התייבשות/חום: העברה מיידית לצל, השכבה והרמת רגליים, הסרת וסט וציוד, קירור ומדידת חום, דופק ול"ד. בחשד למכת חום – קירור אגרסיבי ופינוי דחוף!');
      redFlags.addAll(['שינוי במצב ההכרה / בלבול / הזיות', 'חום גוף גבוה מעל 39.5', 'דופק מהיר מאוד או ל"ד סיסטולי מתחת ל-90']);
      medications.add('שתייה קרה (אם בהכרה מלאה) / עירוי הרטמן לפי התוויה ואישור');
    }

    // 9. Fever (standalone or combined)
    if (containsAny(['חום', 'צמרמורת', 'צמרמורות', 'חולה'])) {
      diagnoses.add('מחלת חום / חשד לזיהום');
      treatments.add('• מחלת חום: מדידת מדדים מלאה, מנוחה, שתייה מרובה ומעקב חום. חום מעל 38.5 או שנמשך מעל 48 שעות – הפניה למט"ב.');
      redFlags.addAll(['חום מעל 39 שלא יורד', 'קשיי נשימה או פריחה שאינה מלבינה', 'ערפול הכרה או צמרמורות עזות']);
      medications.addAll(['פראצטמול / אקמול טבליות (500 מ"ג)', 'דיפירון / אופטלגין טבליות (500 מ"ג)']);
    }

    // 10. Burns
    if (containsAny(['כוויה', 'כוויות', 'נכווה'])) {
      diagnoses.add('כוויה עורית');
      treatments.add('• כוויה: הרחקה ממקור החום, הסרת תכשיטים/בגדים שאינם דבוקים, קירור במים זורמים פושרים (לא קרח!) וחבישה סטרילית ייעודית ללא פיצוץ שלפוחיות.');
      redFlags.addAll(['כוויה בפנים, צוואר, ידיים, מפשעה או היקפית בגפה', 'חשד לשאיפת עשן / פיח בדרכי אוויר', 'שטח כוויה נרחב או כוויה חשמלית/כימית']);
      medications.addAll(['תחבושת נגד כוויה / תחבושת מטלין', 'פראצטמול / אקמול טבליות (500 מ"ג)']);
    }

    // 11. Bites, Stings & Allergic Reactions
    if (containsAny(['עקיצה', 'עקיצות', 'אלרגיה', 'אלרגי', 'גרד', 'נפיחות בשפתיים', 'אנפילקסיס', 'דבורה', 'צירעה', 'יתוש'])) {
      diagnoses.add('תגובה לעקיצה / חשד לתגובה אלרגית');
      treatments.add('• עקיצה/אלרגיה: בדיקת נתיב אוויר, נשימה, פריחה מפושטת ומדדים. אם יש מעורבות נשימתית, צרידות, נפיחות לשון/שפתיים או ירידת ל"ד – חשד לאנפילקסיס, אפיפן ופינוי דחוף!');
      redFlags.addAll(['קוצר נשימה, צפצופים או צרידות פתאומית', 'נפיחות בשפתיים, לשון או פנים', 'פריחה מפושטת עם סחרחורת או ירידת ל"ד']);
      medications.add('מזרק אפי-פן – אך ורק במצב אנפילקסיס מסכן חיים בפרוטוקול!');
    }

    // 12. Skin, Wounds, Blisters, Chafing, Fungus, Ingrown nail
    if (containsAny(['פצע', 'חתך', 'דימום', 'שפשוף', 'שלפוחית', 'שלפוחיות', 'ציפורן חודרנית', 'מוגלה'])) {
      diagnoses.add('פצע שטחי / שלפוחית / זיהום מקומי');
      treatments.add('• פצע/עור: שטיפה יסודית בסליין/מים נקיים, חיטוי וחבישה סטרילית. לבדוק תוקף טטנוס ולזהות סימני זיהום מתפשט.');
      redFlags.addAll(['דימום שאינו פוסק לאחר לחץ ישיר', 'אודם מתפשט, חום מקומי, מוגלה או פסים אדומים', 'פגיעה בתחושה או בתנועת אצבעות']);
      medications.addAll(['תמיסת כלורהקסידין / יודין פולידין', 'פדי גזה סטריליים ופלסטרים']);
    }

    if (containsAny(['שפשפת', 'שפשפות'])) {
      diagnoses.add('שפשפת / גירוי עורי');
      treatments.add('• שפשפת: שטיפה עדינה, ייבוש ואוורור מלא של האזור, החלפת תחתונים/בגדים יבשים ומריחת משחה מגנה.');
      redFlags.add('סימני זיהום משני (מוגלה, חום מקומי מתפשט)');
      medications.add('משחת וזלין לבן (10 גרם)');
    }

    if (containsAny(['פטרת', 'פריחה', 'פטריה', 'גירוד ברגל', 'עור'])) {
      diagnoses.add('נגע עורי / חשד לפטרת או פריחה');
      treatments.add('• עור/פטרת: שמירה על יובש ואוורור, החלפת גרביים תכופה ומריחת תכשיר ייעודי.');
      redFlags.addAll(['פריחה המלווה בחום גבוה', 'פריחה שאינה מלבינה בלחיצה', 'נפיחות מהירה בפנים']);
      medications.addAll(['קרם נגד פטריות (ביפונאזול / קלוטרימזול)', 'פונגימון אבקה (30 גרם)']);
    }

    // 13. Orthopedic & Trauma
    if (containsAny(['גב', 'ברכיים', 'ברך', 'שריר', 'כתף', 'צוואר', 'כאבי רגליים', 'שברי מאמץ', 'קרסול'])) {
      diagnoses.add('כאב אורתופדי / עומס מאמץ');
      treatments.add('• אורתופדי: בדיקה פיזיקלית (טווח תנועה, רגישות ממוקמת, תחושה ודופק דיסטלי), מנוחה וקירור מקומי.');
      redFlags.addAll(['חוסר תחושה או חולשה בגפיים', 'איבוד שליטה על סוגרים', 'חוסר יכולת לשאת משקל או כאב עז במנוחה']);
      medications.addAll(['פראצטמול / אקמול טבליות (500 מ"ג)', 'דיפירון / אופטלגין טבליות (500 מ"ג)']);
    }

    if (containsAny(['נקע', 'חבלה', 'נפילה', 'מכה', 'שבר'])) {
      diagnoses.add('חבלה קהה / חשד לנקע או שבר');
      treatments.add('• חבלה/נקע: מנוחה, קירור, חבישה אלסטית והרמת הגפה (PRICE). בדיקת CMS (דופק, תחושה, תנועה) והפניה למט"ב/צילום לפי הצורך.');
      redFlags.addAll(['עיוות בולט של הגפה', 'חוסר יכולת לדרוך 4 צעדים', 'היעדר דופק פריפרי או נימול']);
      medications.addAll(['אגד אלסטי (4 אינץ\')', 'פראצטמול / אקמול טבליות (500 מ"ג)']);
    }

    if (containsAny(['טראומה', 'קטסטרופה', 'phtls', 'ירי', 'רסיס', 'הדף'])) {
      diagnoses.add('פצוע טראומה – הפעלת סכמת PHTLS מיידית');
      treatments.add('• טראומה: עצירת דימום פורץ (CAT/תחבושת המוסטטית), אבטחת נתיב אוויר ונשימה, מניעת היפותרמיה, עדכון דחוף למט"ב/חוג"ד ופינוי.');
      redFlags.addAll(['דימום פורץ קטסטרופלי', 'חסימת נתיב אוויר או פציעת חזה', 'ירידה במצב ההכרה או סימני הלם']);
      medications.addAll(['חוסם עורקים CAT', 'תחבושת המוסטטית / קומבאט גאז', 'שמיכת מילוט']);
    }

    // 14. Doctor referral / Administrative
    if (containsAny(['רופא', 'גימל', 'תור', 'מט"ב', 'מטב'])) {
      diagnoses.add('בקשה להפניה / בדיקת מט"ב');
      treatments.add('• מסדר מט"ב: ביצוע תשאול מסודר, מדידת מדדים חיוניים ושיבוץ לרשימת מסדר מט"ב בהתאם לדחיפות.');
      redFlags.add('תלונה חריפה המוסתרת כבקשה שגרתית');
    }

    // 15. Vital-sign driven clinical cues (even if notes were minimal)
    final vitalNotes = <String>[];
    if (temperature != null) {
      if (temperature >= 38.0) {
        vitalNotes.add('חום גבוה (${temperature.toStringAsFixed(1)}°C)');
        redFlags.add('חום גבוה מתועד (${temperature.toStringAsFixed(1)}°C) – דורש מעקב והערכת מט"ב');
      } else if (temperature < 35.0) {
        vitalNotes.add('תת-חום (${temperature.toStringAsFixed(1)}°C)');
        redFlags.add('חשד להיפותרמיה (${temperature.toStringAsFixed(1)}°C) – חימום אקטיבי ועדכון דחוף');
      }
    }
    if (heartRate != null && (heartRate > 100 || heartRate < 50)) {
      vitalNotes.add('דופק חריג ($heartRate BPM)');
      redFlags.add('דופק חריג ($heartRate BPM) – לחזור על המדידה במנוחה ולעדכן מט"ב');
    }
    if (spo2 != null && spo2 < 95) {
      vitalNotes.add('סטורציה נמוכה ($spo2%)');
      redFlags.add('סטורציה נמוכה ($spo2%) – חמצן/הערכה דחופה של מט"ב!');
    }
    if (bloodPressure != null && bloodPressure.contains('/')) {
      final sys = int.tryParse(bloodPressure.split('/').first.trim());
      if (sys != null && (sys < 90 || sys >= 140)) {
        vitalNotes.add('לחץ דם חריג ($bloodPressure)');
        redFlags.add('לחץ דם חריג ($bloodPressure) – מדידה חוזרת ועדכון מט"ב');
      }
    }
    if (vitalNotes.isNotEmpty) {
      treatments.add('• מדדים חריגים שהוזנו (${vitalNotes.join(', ')}): מומלץ לשבץ למסדר מט"ב ולתעד מדידה חוזרת.');
    }

    // 16. Duration / Night-waking modifier when present in free-text notes
    if (diagnoses.isNotEmpty && (hasProlongedDuration || hasNightWaking)) {
      final cues = <String>[
        if (hasProlongedDuration) 'תסמינים ממושכים',
        if (hasNightWaking) 'הפרעה לשינה / התעוררות בלילה',
      ].join(' + ');
      treatments.add('• דגש מההערות ($cues): מאפיינים אלו מעלים את הצורך בבדיקת רופא/מט"ב מסודרת ולא להסתפק בטיפול סימפטומטי בלבד.');
    }

    if (diagnoses.isEmpty) {
      diagnoses.add('דורש הערכת חופ"ל ומט"ב בסיסית');
      treatments.add(
        'ביצוע תשאול מפורט (מתי התחיל, מה מחמיר/מקל, תסמינים נלווים), מדידת סימנים חיוניים מלאים (חום, דופק, ל"ד, סטורציה) והתייעצות עם מט"ב במידת הצורך.',
      );
      redFlags.addAll(['כאב חריף ופתאומי', 'איבוד הכרה או בלבול', 'סימנים חיוניים לא תקינים']);
    }

    final allergyCheck = checkAllergyConflicts(
      allergies: trimmedAllergies,
      recommendedMedications: medications.toSet().toList(),
    );

    return {
      'diagnosis': diagnoses.toSet().join(' + '),
      'treatment': treatments.join('\n'),
      'redFlags': redFlags.toSet().toList(),
      'medications': allergyCheck.safeMedications,
      'allergyWarnings': allergyCheck.warnings,
      'followUpQuestions': <String>[],
      'source': 'local',
    };
  }

  /// Cross-checks recommended treatments against known soldier allergies/sensitivities.
  static AllergyCheckResult checkAllergyConflicts({
    required String? allergies,
    required List<String> recommendedMedications,
  }) {
    final cleanAllergies = (allergies ?? '').trim();
    if (cleanAllergies.isEmpty) {
      return AllergyCheckResult(
        safeMedications: List<String>.from(recommendedMedications),
        warnings: const [],
      );
    }

    final lowerAlg = cleanAllergies.toLowerCase();
    final warnings = <String>[];
    final safeMeds = <String>[];

    final hasG6pd = lowerAlg.contains('g6pd') || lowerAlg.contains('פול');
    final hasOptalgin = lowerAlg.contains('אופטלגין') ||
        lowerAlg.contains('דיפירון') ||
        lowerAlg.contains('optalgin') ||
        lowerAlg.contains('dipyrone') ||
        lowerAlg.contains('metamizole');
    final hasNsaid = lowerAlg.contains('nsaid') ||
        lowerAlg.contains('נורופן') ||
        lowerAlg.contains('אדוויל') ||
        lowerAlg.contains('איבופרופן') ||
        lowerAlg.contains('ibuprofen') ||
        lowerAlg.contains('וולטרן') ||
        lowerAlg.contains('voltaren') ||
        lowerAlg.contains('אספירין') ||
        lowerAlg.contains('aspirin');
    final hasPenicillin = lowerAlg.contains('פניצילין') ||
        lowerAlg.contains('penicillin') ||
        lowerAlg.contains('מוקסיפן') ||
        lowerAlg.contains('אוגמנטין');
    final hasParacetamol = lowerAlg.contains('אקמול') ||
        lowerAlg.contains('פראצטמול') ||
        lowerAlg.contains('פרצטמול') ||
        lowerAlg.contains('paracetamol') ||
        lowerAlg.contains('דקסמול');

    bool blockedOptalgin = false;
    bool blockedNsaid = false;
    bool blockedPenicillin = false;
    bool blockedParacetamol = false;

    for (final med in recommendedMedications) {
      final mLower = med.toLowerCase();

      if ((hasG6pd || hasOptalgin) &&
          (mLower.contains('אופטלגין') || mLower.contains('דיפירון') || mLower.contains('optalgin'))) {
        blockedOptalgin = true;
        continue;
      }

      if (hasNsaid &&
          (mLower.contains('איבופרופן') ||
              mLower.contains('נורופן') ||
              mLower.contains('אדוויל') ||
              mLower.contains('וולטרן'))) {
        blockedNsaid = true;
        continue;
      }

      if (hasPenicillin &&
          (mLower.contains('פניצילין') ||
              mLower.contains('מוקסיפן') ||
              mLower.contains('אוגמנטין') ||
              mLower.contains('אנטיביוטיקה'))) {
        blockedPenicillin = true;
        continue;
      }

      if (hasParacetamol &&
          (mLower.contains('אקמול') || mLower.contains('פראצטמול') || mLower.contains('paracetamol'))) {
        blockedParacetamol = true;
        continue;
      }

      safeMeds.add(med);
    }

    if (blockedOptalgin) {
      warnings.add(
        hasG6pd
            ? 'חסימת בטיחות (G6PD): אופטלגין הוסר מההמלצות — אסור במתן לרגישים לפול!'
            : 'חסימת בטיחות: אופטלגין הוסר מההמלצות עקב רגישות רשומה בתיק.',
      );
    }
    if (blockedNsaid) {
      warnings.add(
        'חסימת בטיחות (NSAID): איבופרופן/וולטרן הוסרו עקב רגישות רשומה לתרופות נוגדות דלקת.',
      );
    }
    if (blockedPenicillin) {
      warnings.add(
        'חסימת בטיחות (פניצילין): אנטיביוטיקות מקבוצת הפניצילין הוסרו — יש להיוועץ ברופא לחלופה.',
      );
    }
    if (blockedParacetamol) {
      warnings.add(
        'חסימת בטיחות (פראצטמול): אקמול הוסר מההמלצות עקב רגישות רשומה בתיק.',
      );
    }

    if (warnings.isEmpty) {
      warnings.add('רגישות מתועדת אצל החייל: $cleanAllergies — יש לוודא התאמה לפני כל מתן טיפול.');
    }

    return AllergyCheckResult(safeMedications: safeMeds, warnings: warnings);
  }
}

class AllergyCheckResult {
  final List<String> safeMedications;
  final List<String> warnings;

  const AllergyCheckResult({
    required this.safeMedications,
    required this.warnings,
  });
}
