import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chopel_app/core/services/battalion_staff_service.dart';
import 'package:chopel_app/core/services/csv_export_service.dart';
import 'package:chopel_app/core/services/deployment_summary_service.dart';
import 'package:chopel_app/core/utils/default_equipment_catalog.dart';
import 'package:chopel_app/core/utils/equipment_photo_catalog.dart';
import 'package:chopel_app/core/utils/equipment_visual_helper.dart';
import 'package:chopel_app/core/utils/platoon_helper.dart';
import 'package:chopel_app/features/dashboard/providers.dart';
import 'package:chopel_app/features/learning/red_flags_guide_screen.dart';
import 'package:chopel_app/features/medical_cases/widgets/inventory_dispense_sheet.dart';
import 'package:chopel_app/models/equipment.dart';
import 'package:chopel_app/models/medical_case.dart';
import 'package:chopel_app/models/soldier.dart';
import 'package:chopel_app/theme/app_theme.dart';

void main() {
  group('BattalionStaffService - Rotating Matab & Hogad Staff', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('migrates legacy doctor and hogad preferences into staff contacts', () async {
      SharedPreferences.setMockInitialValues({
        'doctor_name': 'ד"ר אלון כהן',
        'doctor_phone_number': '054-1112233',
        'hogad_name': 'סמ"ר רועי לוי',
        'hogad_phone_number': '052-9998877',
      });

      final all = await BattalionStaffService.loadAll();
      expect(all.length, 2);

      final matab = await BattalionStaffService.getActiveContact(BattalionStaffService.groupMatab);
      expect(matab, isNotNull);
      expect(matab!.name, 'ד"ר אלון כהן');
      expect(matab.role, 'רופא');
      expect(matab.isOnDuty, isTrue);

      final hogad = await BattalionStaffService.getActiveContact(BattalionStaffService.groupHogad);
      expect(hogad, isNotNull);
      expect(hogad!.name, 'סמ"ר רועי לוי');
      expect(hogad.role, 'חוג"ד');
      expect(hogad.isOnDuty, isTrue);
    });

    test('supports multiple doctors & paramedics under Matab and switches on-duty cleanly', () async {
      final doc1 = StaffContact(
        id: 'm1',
        name: 'ד"ר יונתן ברק',
        phone: '0501111111',
        role: 'רופא',
        group: BattalionStaffService.groupMatab,
        isOnDuty: true,
        updatedAt: DateTime(2026, 5, 1, 10),
      );
      final doc2 = StaffContact(
        id: 'm2',
        name: 'ד"ר שירה גל',
        phone: '0502222222',
        role: 'רופא',
        group: BattalionStaffService.groupMatab,
        isOnDuty: false,
        updatedAt: DateTime(2026, 5, 1, 10),
      );
      final para1 = StaffContact(
        id: 'm3',
        name: 'עידו (פראמדיק)',
        phone: '0503333333',
        role: 'פראמדיק',
        group: BattalionStaffService.groupMatab,
        isOnDuty: false,
        updatedAt: DateTime(2026, 5, 1, 10),
      );
      final hogad1 = StaffContact(
        id: 'h1',
        name: 'אורי חוג"ד',
        phone: '0504444444',
        role: 'חוג"ד',
        group: BattalionStaffService.groupHogad,
        isOnDuty: true,
        updatedAt: DateTime(2026, 5, 1, 10),
      );
      final hogad2 = StaffContact(
        id: 'h2',
        name: 'נועם מחליף חוג"ד',
        phone: '0505555555',
        role: 'מחליף חוג"ד',
        group: BattalionStaffService.groupHogad,
        isOnDuty: false,
        updatedAt: DateTime(2026, 5, 1, 10),
      );

      await BattalionStaffService.upsertContact(doc1);
      await BattalionStaffService.upsertContact(doc2);
      await BattalionStaffService.upsertContact(para1);
      await BattalionStaffService.upsertContact(hogad1);
      await BattalionStaffService.upsertContact(hogad2);

      expect((await BattalionStaffService.loadGroup(BattalionStaffService.groupMatab)).length, 3);
      expect((await BattalionStaffService.loadGroup(BattalionStaffService.groupHogad)).length, 2);

      // Mark paramedic as ALSO on duty -> both doctor m1 and paramedic m3 are on duty simultaneously
      await BattalionStaffService.setOnDuty('m3', BattalionStaffService.groupMatab);
      final activeMatabs = await BattalionStaffService.getActiveContacts(BattalionStaffService.groupMatab);
      expect(activeMatabs.length, 2);
      expect(activeMatabs.map((c) => c.id), containsAll(['m1', 'm3']));

      // Toggle doctor m1 off duty -> only paramedic m3 remains on duty
      await BattalionStaffService.toggleOnDuty('m1', BattalionStaffService.groupMatab);
      final activeMatabsAfterToggle = await BattalionStaffService.getActiveContacts(BattalionStaffService.groupMatab);
      expect(activeMatabsAfterToggle.length, 1);
      expect(activeMatabsAfterToggle.first.id, 'm3');
      expect(activeMatabsAfterToggle.first.role, 'פראמדיק');

      // Ensure Hogad on-duty was not affected
      final activeHogad = await BattalionStaffService.getActiveContact(BattalionStaffService.groupHogad);
      expect(activeHogad!.id, 'h1');

      // Switch Hogad on-duty to backup hogad (single-active behavior preserved for Hogad)
      await BattalionStaffService.setOnDuty('h2', BattalionStaffService.groupHogad);
      final activeHogads = await BattalionStaffService.getActiveContacts(BattalionStaffService.groupHogad);
      expect(activeHogads.length, 1);
      expect(activeHogads.first.id, 'h2');
      expect(activeHogads.first.role, 'מחליף חוג"ד');
    });

    test('applies cloud config payload and merges contacts', () async {
      final payload = jsonEncode({
        'staff_contacts': [
          {
            'id': 'cloud_m1',
            'name': 'ד"ר ענן',
            'phone': '0547776655',
            'role': 'רופא',
            'group': 'matab',
            'is_on_duty': true,
            'updated_at': DateTime(2026, 6, 1).toIso8601String(),
          }
        ],
        'follow_up_reminders': [],
      });

      await BattalionStaffService.applyCloudConfigContent(
        '${BattalionStaffService.cloudConfigPrefix}$payload',
      );

      final active = await BattalionStaffService.getActiveContact(BattalionStaffService.groupMatab);
      expect(active, isNotNull);
      expect(active!.name, 'ד"ר ענן');
    });

    test('identifies Matab queue cases and builds WhatsApp report', () {
      final c1 = MedicalCase(
        id: '1',
        soldierId: 's1',
        status: 'REQUIRES_ATTENTION',
        category: BattalionStaffService.matabCategory,
        description: '[בדיקת מט"ב] [בקשת תור לרופא] כאבי אוזניים וחום',
        createdDate: DateTime(2026, 5, 10, 9).toIso8601String(),
      );
      final c2 = MedicalCase(
        id: '2',
        soldierId: 's2',
        status: 'COMPLETED',
        category: BattalionStaffService.matabCategory,
        description: '[בדיקת מט"ב] טופל ושוחרר',
        createdDate: DateTime(2026, 5, 10, 8).toIso8601String(),
      );

      expect(BattalionStaffService.isCaseInMatabQueue(c1), isTrue);
      expect(BattalionStaffService.isCaseInMatabQueue(c2), isFalse);

      final soldiers = [
        Soldier(
          id: 's1',
          name: 'דניאל לוי',
          personalNumber: '8123456',
          platoon: 'מחלקה 1',
          allergies: 'פניצילין',
        ),
      ];

      final report = BattalionStaffService.buildMatabQueueMessage(
        cases: [c1, c2],
        soldiers: soldiers,
        unitName: 'פלוגה ב',
      );

      expect(report, contains('מסדר מט"ב / רשימת חיילים לבדיקה'));
      expect(report, contains('דניאל לוי'));
      expect(report, contains('8123456'));
      expect(report, contains('רגישות:* פניצילין'));
      expect(report, contains('כאבי אוזניים וחום'));
    });
  });

  group('InventoryDispenseHelper & CsvExportService', () {
    test('formats dispensed summary cleanly for medical case description', () {
      final summary = InventoryDispenseHelper.formatDispensedSummary(const [
        DispensedItem(
          equipmentId: 'eq1',
          name: 'אקמול 500 מ"ג',
          sourceLabel: 'ארגז חופ"ל',
          quantity: 2,
        ),
        DispensedItem(
          equipmentId: 'eq2',
          name: 'תחבושת אישית',
          sourceLabel: 'הווסט שלי',
          quantity: 1,
        ),
      ]);

      expect(
        summary,
        '💊 נופק מהמלאי: אקמול 500 מ"ג (x2), תחבושת אישית (x1)',
      );
    });

    test('generates UTF-8 BOM CSV for soldiers and medical cases', () {
      final soldiers = [
        Soldier(
          id: 's1',
          name: 'ישראל ישראלי',
          personalNumber: '9001122',
          platoon: 'מחלקה א',
          phoneNumber: '050-1234567',
          allergies: 'G6PD, אופטלגין',
        ),
      ];
      final cases = [
        MedicalCase(
          id: 'c1',
          soldierId: 's1',
          status: 'REQUIRES_ATTENTION',
          category: 'בדיקת מט"ב',
          description: '[בדיקת מט"ב] כאב גרון, נופק סטרפסילס',
          createdDate: '2026-05-12T14:30:00.000',
        ),
      ];

      final soldiersCsv = CsvExportService.generateSoldiersCsv(soldiers);
      expect(soldiersCsv.startsWith('\uFEFF'), isTrue);
      expect(soldiersCsv, contains('ישראל ישראלי'));
      expect(soldiersCsv, contains('"G6PD, אופטלגין"'));

      final casesCsv = CsvExportService.generateMedicalCasesCsv(cases, soldiers);
      expect(casesCsv.startsWith('\uFEFF'), isTrue);
      expect(casesCsv, contains('בטיפול / מעקב'));
      expect(casesCsv, contains('"בדיקת מט""ב"'));
    });

    test('RedFlagsGuideScreen provides clinical pocket guide topics with red flags and actions', () {
      expect(RedFlagsGuideScreen.topics.length, greaterThanOrEqualTo(7));
      for (final topic in RedFlagsGuideScreen.topics) {
        expect(topic.title, isNotEmpty);
        expect(topic.redFlags, isNotEmpty);
        expect(topic.mandatoryChecks, isNotEmpty);
        expect(topic.immediateAction, isNotEmpty);
      }
    });

    test('PlatoonHelper supports מסופחים as a canonical company group', () {
      expect(PlatoonHelper.normalize('מסופחים'), 'מסופחים');
      expect(PlatoonHelper.normalize('מסופח'), 'מסופחים');
      expect(PlatoonHelper.normalize('מחלקה מסופחים'), 'מסופחים');
      expect(PlatoonHelper.quickSelectPlatoons, contains('מסופחים'));

      final extracted = PlatoonHelper.extractPlatoons<Soldier>(
        const [],
        (s) => s.platoon,
        alwaysIncludeAttached: true,
      );
      expect(extracted, contains('מסופחים'));
    });

    test('EquipmentVisualHelper resolves built-in medical illustrations for all standard IDF catalog items', () {
      expect(
        EquipmentVisualHelper.resolveType('חוסמי עורקים לעצירת דימום'),
        EquipmentVisualType.catTourniquet,
      );
      expect(
        EquipmentVisualHelper.resolveType('מזרק אפיפן'),
        EquipmentVisualType.epipenInjector,
      );
      expect(
        EquipmentVisualHelper.resolveType('שקיות נוזלים לעירוי (הרטמן 500 מל)'),
        EquipmentVisualType.ivFluidBag,
      );
      for (final item in DefaultEquipmentCatalog.items) {
        final name = item['name']?.toString() ?? '';
        expect(name, isNotEmpty);
        final visualType = EquipmentVisualHelper.resolveType(name);
        expect(visualType, isNotNull);
      }
    });

    test('DashboardMetrics serializes and deserializes for 0ms Cache-First startup', () {
      final original = DashboardMetrics(
        activeMedicalCases: 4,
        requiresAttentionCases: 2,
        missingEquipment: 3,
        totalEquipment: 49,
        expiringEquipment: 0,
        unverifiedMedics: 1,
        timelineEvents: [
          {'id': 't1', 'time': '08:00', 'title': 'מסדר בוקר', 'is_done': true},
        ],
        activeMedics: [
          {'id': 'm1', 'name': 'יגל', 'role': 'COMPANY_MEDIC', 'standby': true},
        ],
      );

      final restored = DashboardMetrics.fromMap(original.toMap());
      expect(restored.activeMedicalCases, 4);
      expect(restored.requiresAttentionCases, 2);
      expect(restored.missingEquipment, 3);
      expect(restored.totalEquipment, 49);
      expect(restored.timelineEvents.first['title'], 'מסדר בוקר');
      expect(restored.activeMedics.first['name'], 'יגל');
    });

    test('EquipmentPhotoCatalog maps all 15 real uploaded equipment photos accurately', () {
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('קומבאט גז (Combat Gauze) לעצירת דימומים'),
        'assets/images/eq_combat_gauze.jpg',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('תחבושת מיוחדת שעוצרת דימומים'),
        'assets/images/eq_combat_gauze.jpg',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('גזה דחוסה לספיגה ועצירת דימומים'),
        'assets/images/eq_compressed_gauze.jpg',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('תחבושת אישית First Care'),
        'assets/images/eq_first_care_bandage.jpg',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('פלסטר מיקרופור (Micropore)'),
        'assets/images/eq_micropore.png',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('משולשי בד לחבישה וקיבוע'),
        'assets/images/eq_triangular_bandage.png',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('פדים סטריליים מבד גזה'),
        'assets/images/eq_gauze_pad.png',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('פלסטרים קטנים לפצעים'),
        'assets/images/eq_plasters_box.png',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('שמיכת מילוט'),
        'assets/images/eq_thermal_blanket.png',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('תחבושת אלסטית 4 אינץ'),
        'assets/images/eq_elastic_bandage.png',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('אגד גזה'),
        'assets/images/eq_gauze_roll.png',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('כפפות רפואיות חד פעמיות'),
        'assets/images/eq_gloves.png',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('מדחום למדידת חום'),
        'assets/images/eq_thermometer.png',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('מד לחץ דם ידני עם סטטוסקופ'),
        'assets/images/eq_bp_cuff_stethoscope.png',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('מכשיר לחמצן בדם (מד סטורציה)'),
        'assets/images/eq_pulse_oximeter.png',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('צמרוני אוזניים / מקלוני צמר גפן'),
        'assets/images/eq_cotton_swabs.png',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('מספריים רפואיים חזקים (מלע"כ)'),
        'assets/images/eq_trauma_shears.png',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('צמר גפן לחיטוי וחבישה'),
        'assets/images/eq_cotton_wool.png',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('ונפלון ירוק 18G'),
        'assets/images/eq_venflon_green_18g.png',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('ונפלון כתום 14G'),
        'assets/images/eq_venflon_orange_14g.png',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('תחבושת בטן'),
        'assets/images/eq_abdominal_bandage.png',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('תמיסת הרטמן לעירוי'),
        'assets/images/eq_hartmann_solution.png',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('תכשיר דוחה יתושים'),
        'assets/images/eq_mosquito_repellent.png',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('סוכריית אקטיק (Actiq)'),
        'assets/images/eq_actiq.png',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('כדורי אקמול רגילים (500 מג)'),
        'assets/images/eq_dexamol.png',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('דקסמול 500 מ"ג'),
        'assets/images/eq_dexamol.png',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('כדורי אופטלגין'),
        'assets/images/eq_optalgin.jpg',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('משחת זובירקס'),
        'assets/images/eq_zovirax.png',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('פראצטמול / אקמול טבליות (500 מ"ג)'),
        'assets/images/eq_dexamol.png',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('דיפירון / אופטלגין טבליות (500 מ"ג)'),
        'assets/images/eq_optalgin.jpg',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('תחבושת המוסטטית לעצירת דימומים (10×10)'),
        'assets/images/eq_combat_gauze.jpg',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('תחבושת קרליקס / גזה דחוסה'),
        'assets/images/eq_compressed_gauze.jpg',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('מד חום (דיגיטלי / כספית)'),
        'assets/images/eq_thermometer.png',
      );
    });

    test('DefaultEquipmentCatalog matches official IDF SAP standards for company box and medic vest', () {
      final boxItems = DefaultEquipmentCatalog.items.where((i) => i['category'] == 'ארגז חופל').toList();
      final vestItems = DefaultEquipmentCatalog.items.where((i) => i['category'] == 'וסט חובש').toList();

      // 26 expendables + 7 durables in company box = 33 items
      expect(boxItems.length, 33);
      // 18 expendables + 14 durables in medic vest = 32 items
      expect(vestItems.length, 32);

      // Verify specific SAP standards & Build 82 refinements
      final boxAcamol = boxItems.firstWhere((i) => (i['name'] as String).contains('פראצטמול'));
      expect(boxAcamol['minimum_required'], 100);

      final boxImodium = boxItems.firstWhere((i) => (i['name'] as String).contains('אימודיום'));
      expect(boxImodium['minimum_required'], 30);

      final boxPuritabs = boxItems.firstWhere((i) => (i['name'] as String).contains('פיוריטבס'));
      expect(boxPuritabs['minimum_required'], 200);

      final boxSunscreen = boxItems.firstWhere((i) => i['name'] == 'קרם הגנה');
      expect(boxSunscreen['minimum_required'], 0);

      expect(boxItems.any((i) => i['name'] == 'סוכריית אקטיק (Actiq)'), isTrue);
      expect(vestItems.any((i) => i['name'] == 'סוכריית אקטיק (Actiq)'), isTrue);
      expect(vestItems.any((i) => i['name'] == 'חוסם עורקים CAT'), isTrue);
      expect(vestItems.any((i) => i['name'] == 'חוסם עורקים גומי סיליקון'), isTrue);
      expect(vestItems.any((i) => i['name'] == 'תחבושת אלסטית לבנה'), isTrue);
      expect(vestItems.any((i) => i['name'] == 'תחבושת נגד כוויה / תחבושת מטלין'), isTrue);
      expect(vestItems.any((i) => i['name'] == 'תחבושת המוסטטית לעצירת דימומים / קומבאט גאז (10×10)'), isTrue);
      expect(boxItems.any((i) => (i['name'] as String).contains('מיקרופור / לייקופלסט')), isTrue);
      expect(boxItems.any((i) => (i['name'] as String).contains('תחבושת גאזה / אגד')), isTrue);

      // Verify elastic white bandage maps to elastic bandage photo, NOT personal bandage!
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('תחבושת אלסטית לבנה'),
        'assets/images/eq_elastic_bandage.png',
      );
      // Verify silicone rubber tourniquet maps to its dedicated photo and CAT maps to CAT
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('חוסם עורקים גומי סיליקון'),
        'assets/images/eq_silicone_tourniquet.png',
      );
      expect(
        EquipmentPhotoCatalog.resolveBuiltInPhoto('חוסם עורקים CAT'),
        'assets/images/eq_cat_tourniquet.png',
      );

      final boxForm530 = boxItems.where((i) => (i['name'] as String).contains('טופס 530'));
      expect(boxForm530, isNotEmpty);
      expect(DefaultEquipmentCatalog.items.any((i) => (i['name'] as String).contains('טופס 135')), isFalse);
      expect(DefaultEquipmentCatalog.items.any((i) => (i['name'] as String).contains('22G')), isFalse);

      // Verify 100% photo coverage with zero exceptions: every SAP item has an existing photo on disk!
      for (final item in DefaultEquipmentCatalog.items) {
        final name = item['name'] as String;
        final photoPath = EquipmentPhotoCatalog.resolveBuiltInPhoto(name);
        expect(photoPath, isNotNull, reason: 'Missing built-in photo mapping for SAP item: $name');
        expect(File(photoPath!).existsSync(), isTrue, reason: 'Asset file missing on disk for $name: $photoPath');
      }
    });

    test('InventoryDispenseHelper blocks contraindicated medications based on soldier allergies', () {
      expect(
        InventoryDispenseHelper.getAllergyBlockReason('כדורי אופטלגין', 'חסר G6PD'),
        isNotNull,
      );
      expect(
        InventoryDispenseHelper.getAllergyBlockReason('כדורי אקמול רגילים (500 מג)', 'חסר G6PD'),
        isNull,
      );
      expect(
        InventoryDispenseHelper.getAllergyBlockReason('מוקסיפן 500 מ"ג', 'רגישות לפניצילין'),
        isNotNull,
      );
      expect(
        InventoryDispenseHelper.getAllergyBlockReason('נורופן / איבופרופן', 'NSAID'),
        isNotNull,
      );
      expect(
        InventoryDispenseHelper.getAllergyBlockReason('כדורי אקמול רגילים (500 מג)', 'אלרגיה לאקמול'),
        isNotNull,
      );
    });

    test('RedFlagsGuideScreen stays strictly within IDF field medic scope without hospital diagnoses', () {
      for (final topic in RedFlagsGuideScreen.topics) {
        final combined = [
          topic.title,
          topic.subtitle,
          ...topic.redFlags,
          ...topic.mandatoryChecks,
          topic.immediateAction,
        ].join(' ');
        expect(combined.contains('תסביב אשך'), isFalse);
      }
    });

    test('Equipment model supports vehicle, outpost, and patrol station categories cleanly', () {
      final cat = Equipment.stationCategoryFor('דוד סיור 1');
      expect(cat, 'עמדה/רכב::דוד סיור 1');

      final item = Equipment(
        id: 'eq_v1',
        name: 'חוסמי עורקים לעצירת דימום',
        category: cat,
        itemType: 'מתכלה',
        quantity: 2,
        minimumRequired: 2,
        status: 'IN_STOCK',
      );

      expect(item.isStationOrVehicle, isTrue);
      expect(item.stationName, 'דוד סיור 1');
      expect(item.isCompanyBox, isFalse);
      expect(item.isAnyMedicVest, isFalse);
    });

    test('AppTheme switches cleanly between Light Mode and Dark Mode without palette cross-contamination', () {
      AppTheme.setDarkMode();
      expect(AppTheme.isLight, isFalse);
      expect(AppTheme.backgroundPrimary, const Color(0xFF0D1210));

      AppTheme.setLightMode();
      expect(AppTheme.isLight, isTrue);
      expect(AppTheme.backgroundPrimary, const Color(0xFFF4F6F5));
      expect(AppTheme.backgroundSecondary, const Color(0xFFFFFFFF));
      expect(AppTheme.textPrimary, const Color(0xFF111827));

      // Reset to dark mode after test
      AppTheme.setDarkMode();
      expect(AppTheme.isLight, isFalse);
    });

    test('DeploymentSummaryService computes full post-deployment analytics and WhatsApp report', () {
      final soldiers = [
        {'id': 's1', 'name': 'נועם כהן', 'platoon': '1'},
        {'id': 's2', 'name': 'עומר לוי', 'platoon': 'מחלקה 2'},
      ];
      final cases = [
        {
          'id': 'c1',
          'soldier_id': 's1',
          'category': 'בדיקת מט"ב',
          'severity': 'דחוף',
          'description': 'חום גבוה 39.2\n💊 נופק מהמלאי: אקמול 500 מ"ג (x4), סטרפסילס (x6)',
          'created_date': '2026-11-05T10:00:00.000',
        },
        {
          'id': 'c2',
          'soldier_id': 's1',
          'category': 'שגרת מרפאה',
          'severity': 'שגרה',
          'description': 'כאב ראש קל\n💊 נופק מהמלאי: אקמול 500 מ"ג (x2)',
          'created_date': '2026-11-06T12:00:00.000',
        },
        {
          'id': 'c3',
          'soldier_id': 's2',
          'category': 'חבלה',
          'severity': 'שגרה',
          'description': 'שפשוף בברך\n💊 נופק מהמלאי: פדי גזה סטריליים (x3)',
          'created_date': '2026-11-07T15:00:00.000',
        },
      ];
      final equipment = [
        {'name': 'פראצטמול / אקמול טבליות (500 מ"ג)', 'quantity': 80, 'minimum_required': 100, 'status': 'LOW'},
        {'name': 'תחבושת אישית', 'quantity': 2, 'minimum_required': 2, 'status': 'IN_STOCK'},
        {'name': 'קרם הגנה', 'quantity': 0, 'minimum_required': 0, 'status': 'IN_STOCK'},
      ];

      final stats = DeploymentSummaryService.computeStats(
        cases: cases,
        soldiers: soldiers,
        equipment: equipment,
        startDate: DateTime(2026, 11, 1),
        endDate: DateTime(2026, 11, 30),
        lessonsLearned: 'להביא עוד חבילות אקמול וסטרפסילס מראש.',
      );

      expect(stats['totalCases'], 3);
      expect(stats['uniqueSoldiersTreated'], 2);
      expect(stats['matabReferrals'], 1);
      expect(stats['urgentCasesCount'], 1);
      expect(stats['durationDays'], 30);

      // Sunscreen (minimum_required == 0) is excluded from standardized equipment totals
      expect(stats['totalEquipment'], 2);
      expect(stats['missingEquipment'], 1);
      expect((stats['missingItems'] as List).first['deficit'], 20);

      // Platoons breakdown
      final platoons = stats['platoons'] as List;
      expect(platoons.first['name'], 'מחלקה 1');
      expect(platoons.first['count'], 2);

      // Dispensed items aggregation
      final dispensed = stats['dispensedItems'] as List;
      final acamolDispensed = dispensed.firstWhere((d) => d['name'] == 'אקמול 500 מ"ג');
      expect(acamolDispensed['quantity'], 6);

      // Commander-ready WhatsApp report
      final report = DeploymentSummaryService.buildWhatsAppSummaryReport(
        deploymentName: 'קו איו"ש',
        stats: stats,
        unitName: 'פלוגה ב',
      );
      expect(report, contains('דו"ח סיכום רפואי – סיום תעסוקה'));
      expect(report, contains('קו איו"ש'));
      expect(report, contains('מחלקה 1: 2'));
      expect(report, contains('אקמול 500 מ"ג: 6'));
      expect(report, contains('להביא עוד חבילות אקמול'));
      expect(report, contains('HOPEL'));
    });
  });
}
