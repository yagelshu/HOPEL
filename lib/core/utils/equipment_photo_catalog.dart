/// Maps standard IDF SAP medical equipment names (including legacy & updated variations)
/// to their built-in real product photos under `assets/images/`.
class EquipmentPhotoCatalog {
  static String? resolveBuiltInPhoto(String rawName) {
    final name = rawName.trim().toLowerCase();
    if (name.isEmpty) return null;

    // 1. QuikClot Combat Gauze / Hemostatic Bandage (תחבושת המוסטטית לעצירת דימומים / קומבאט גז)
    if (name.contains('המוסטטית') ||
        name.contains('קומבאט') ||
        name.contains('combat') ||
        name.contains('שעוצרת דימומים')) {
      return 'assets/images/eq_combat_gauze.jpg';
    }

    // 2. Burn Dressing Metalline (תחבושת נגד כוויה / תחבושת פולין / מטלין)
    if (name.contains('כוויה') || name.contains('פולין') || name.contains('מטלין')) {
      return 'assets/images/eq_burn_dressing.png';
    }

    // 3. H&H Compressed Gauze / Kerlix (תחבושת קרליקס / גזה דחוסה)
    if (name.contains('גזה דחוסה') ||
        name.contains('קרליקס') ||
        name.contains('compressed')) {
      return 'assets/images/eq_compressed_gauze.jpg';
    }

    // 4. Abdominal Bandage (תחבושת בטן)
    if (name.contains('תחבושת בטן') || name.contains('לבטן')) {
      return 'assets/images/eq_abdominal_bandage.png';
    }

    // 5. First Care Israeli Emergency Bandage (תחבושת אישית / תחבושת שדה קטנה)
    if (name.contains('תחבושת אישית') ||
        name.contains('תחבושות אישיות') ||
        name.contains('תחבושת שדה קטנה') ||
        name.contains('first care')) {
      return 'assets/images/eq_first_care_bandage.jpg';
    }

    // 6. Micropore / Leukoplast Surgical Tape Roll (מיקרופור / לייקופלסט / גליל פלסטר / נייר דביק)
    if (name.contains('מיקרופור') ||
        name.contains('לייקופלסט') ||
        name.contains('גליל פלסטר') ||
        name.contains('נייר דביק') ||
        name.contains('גלילי פלסטר')) {
      return 'assets/images/eq_micropore.png';
    }

    // 7. Triangular Bandage (משולשי בד)
    if (name.contains('משולש בד') || name.contains('משולשי בד')) {
      return 'assets/images/eq_triangular_bandage.png';
    }

    // 8. Sterile Alcohol Skin Prep Pads (פדים סטריליים לחיטוי עור / פד אלכוהול)
    if (name.contains('לחיטוי עור') || name.contains('אלכוהול')) {
      return 'assets/images/eq_alcohol_pads.png';
    }

    // 9. Sterile Gauze Pad (פדי גזה סטריליים 3×3 / פד גזה)
    if (name.contains('פדי גזה') ||
        name.contains('פד גזה') ||
        (name.contains('פדים סטריליים') && name.contains('גזה'))) {
      return 'assets/images/eq_gauze_pad.png';
    }

    // 10. Adhesive Plasters Box (פלסטרים / פלסטרים קטנים לפצעים)
    if (name.contains('פלסטרים קטנים') || name == 'פלסטר' || name == 'פלסטרים') {
      return 'assets/images/eq_plasters_box.png';
    }

    // 11. Thermal Rescue Blanket (שמיכת הצלה (מילוט) / שמיכת מילוט)
    if (name.contains('שמיכת הצלה') ||
        name.contains('שמיכת מילוט') ||
        name.contains('מילוט') ||
        name.contains('היפותרמיה')) {
      return 'assets/images/eq_thermal_blanket.png';
    }

    // 12. Elastic Bandage 4 inch (אגד אלסטי 4 אינץ' / תחבושת אלסטית 4 אינץ')
    if (name.contains('אגד אלסטי') || name.contains('תחבושת אלסטית')) {
      return 'assets/images/eq_elastic_bandage.png';
    }

    // 13. Gauze Bandage Roll (תחבושת גאזה 3 אינץ' / אגד גזה)
    if (name.contains('תחבושת גאזה') ||
        name.contains('תחבושת גזה') ||
        name.contains('אגד גזה')) {
      return 'assets/images/eq_gauze_roll.png';
    }

    // 14. Disposable Nitrile Gloves (כפפות רפואיות חד פעמיות)
    if (name.contains('כפפות')) {
      return 'assets/images/eq_gloves.png';
    }

    // 15. Digital Thermometer (מד חום / מדחום)
    if (name.contains('מד חום') || name.contains('מדחום')) {
      return 'assets/images/eq_thermometer.png';
    }

    // 16. Manual Blood Pressure Cuff & Stethoscope (מד לחץ דם ידני / סטטוסקופ)
    if (name.contains('לחץ דם') || name.contains('סטטוסקופ')) {
      return 'assets/images/eq_bp_cuff_stethoscope.png';
    }

    // 17. Fingertip Pulse Oximeter (מד סטורציה לאצבע MD300)
    if (name.contains('סטורציה') || name.contains('חמצן בדם') || name.contains('md300')) {
      return 'assets/images/eq_pulse_oximeter.png';
    }

    // 18. Cotton Swabs / Q-Tips (מקלות עץ עם צמר גפן 6 אינץ' / צמרוני אוזניים)
    if (name.contains('מקלות עץ') ||
        name.contains('מקלוני עץ') ||
        name.contains('צמרוני') ||
        (name.contains('מקלוני') && name.contains('צמר גפן'))) {
      return 'assets/images/eq_cotton_swabs.png';
    }

    // 19. Cotton Wool Bag (צמר גפן 100 גרם בשקית)
    if (name.contains('צמר גפן')) {
      return 'assets/images/eq_cotton_wool.png';
    }

    // 20. Trauma Shears (מספריים לחומר ע"ר (מלע"כ) / מספרי חובשים)
    if (name.contains('מלע"כ') ||
        name.contains('מלעכ') ||
        name.contains('מספריים') ||
        name.contains('מספרי חובשים')) {
      return 'assets/images/eq_trauma_shears.png';
    }

    // 21. IV Infusion Giving Set (סט עירוי נוזלים)
    if (name.contains('סט עירוי')) {
      return 'assets/images/eq_iv_set.png';
    }

    // 22. Saline Ampoules 10ml (אמפולות סליין 10 מ"ל)
    if (name.contains('אמפולות סליין') || name.contains('סליין 10')) {
      return 'assets/images/eq_saline_ampoules.png';
    }

    // 23. Hartmann's / IV Fluid Bag (שקית נוזלים לעירוי הרטמן / תמיסת הרטמן)
    if (name.contains('הרטמן') ||
        name.contains('שקית נוזלים לעירוי') ||
        name.contains('שקיות נוזלים לעירוי')) {
      return 'assets/images/eq_hartmann_solution.png';
    }

    // 24. Oropharyngeal Airway AW #3 (מעביר אוויר AW פלסטי מס' 3 / נתבי אוויר)
    if (name.contains('מעביר אוויר') ||
        name.contains('נתבי אוויר') ||
        name.contains('aw פלסטי')) {
      return 'assets/images/eq_airway_aw.png';
    }

    // 25. Orange Venflon 14G (ונפלון כתום 14G)
    if (name.contains('14g') ||
        name.contains('ונפלון כתום') ||
        name.contains('נקז אוויר')) {
      return 'assets/images/eq_venflon_orange_14g.png';
    }

    // 26. Green Venflon 18G (ונפלון ירוק 18G)
    if (name.contains('18g') ||
        name.contains('ונפלון ירוק') ||
        (name.contains('ונפלון') && !name.contains('22g') && !name.contains('כחול'))) {
      return 'assets/images/eq_venflon_green_18g.png';
    }

    // 27. Luer Needle 21G (מחט לואר 21G / מחטים למזרקים)
    if (name.contains('מחט לואר') || name.contains('21g') || name.contains('מחטים למזרקים')) {
      return 'assets/images/eq_luer_needle_21g.png';
    }

    // 28. EpiPen Auto-Injector (מזרק אפי-פן / אפיפן)
    if (name.contains('אפי-פן') || name.contains('אפיפן') || name.contains('epipen')) {
      return 'assets/images/eq_epipen.png';
    }

    // 29. Syringe 5ml (מזרק 5 סמ"ק / מזרקי פלסטיק)
    if (name.contains('מזרק')) {
      return 'assets/images/eq_syringe_5ml.png';
    }

    // 30a. Silicone Rubber Arterial Tourniquet (חוסם עורקים גומי סיליקון)
    if (name.contains('חוסם עורקים') && (name.contains('גומי') || name.contains('סיליקון'))) {
      return 'assets/images/eq_silicone_tourniquet.png';
    }

    // 30b. CAT Tourniquet (חוסם עורקים CAT)
    if (name.contains('חוסם עורקים') || name.contains('חוסמי עורקים') || name.contains('cat')) {
      return 'assets/images/eq_cat_tourniquet.png';
    }

    // 31. Venous Tourniquet (חוסם ורידים)
    if (name.contains('חוסם ורידים')) {
      return 'assets/images/eq_venous_tourniquet.png';
    }

    // 32. Tactical Headlamp / Penlight (פנס מצח / פנס רפואי)
    if (name.contains('פנס')) {
      return 'assets/images/eq_headlamp.png';
    }

    // 33. Mosquito Repellent (תכשיר דוחה יתושים)
    if (name.contains('יתושים') || name.contains('באזז') || name.contains('buzz')) {
      return 'assets/images/eq_mosquito_repellent.png';
    }

    // 34. Sunscreen SPF 50 (קרם הגנה)
    if (name.contains('קרם הגנה') || name.contains('אולטרסול')) {
      return 'assets/images/eq_sunscreen.png';
    }

    // 35. Otrivin Nasal Drops 10ml (טיפות אף)
    if (name.contains('טיפות אף') || name.contains('אוטריווין') || name.contains('otrivin')) {
      return 'assets/images/eq_nasal_drops.png';
    }

    // 36. White Soft Paraffin / Vaseline (משחת וזלין לבן)
    if (name.contains('וזלין') || name.contains('פראפין')) {
      return 'assets/images/eq_vaseline.png';
    }

    // 37. Water Purification Tablets (טבליות לטיהור מים / פיוריטבס / טהרמים)
    if (name.contains('טיהור מים') || name.contains('פיוריטבס') || name.contains('טהרמים')) {
      return 'assets/images/eq_water_purification.png';
    }

    // 38. Throat Lozenges Kalgaron (טבליות מציצה לחיטוי/כאב גרון / קלגרון)
    if (name.contains('כאב גרון') || name.contains('טבליות מציצה') || name.contains('קלגרון')) {
      return 'assets/images/eq_throat_lozenges.png';
    }

    // 39. Imodium 2mg (אימודיום)
    if (name.contains('אימודיום') || name.contains('imodium') || name.contains('loperamide')) {
      return 'assets/images/eq_imodium.png';
    }

    // 40. Rennie Antacid Chewable Tablets (טבליות לעיסה לצרבת / רני)
    if (name.contains('צרבת') || name.contains('רני') || name.contains('rennie')) {
      return 'assets/images/eq_antacid_rennie.png';
    }

    // 41. Chlorhexidine Septal Scrub (תמיסת כלורהקסידין / כלורקסידין / ספטל סקרב)
    if (name.contains('כלורהקסידין') || name.contains('כלורקסידין') || name.contains('ספטל')) {
      return 'assets/images/eq_chlorhexidine.png';
    }

    // 42. Povidone-Iodine Polydine 20ml (תמיסת יודין / פולידין / יודיפלור)
    if (name.contains('פולידין') || name.contains('יודין') || name.contains('יודיפלור')) {
      return 'assets/images/eq_polydine.png';
    }

    // 43. Antifungal Cream Clotrimazole (קרם נגד פטריות / ביפונאזול / קלוטרימזול)
    if (name.contains('פטריות') || name.contains('קלוטרימזול') || name.contains('ביפונאזול')) {
      return 'assets/images/eq_antifungal_cream.png';
    }

    // 44. Foot Powder / Fungimon (פונגימון אבקה / טלק)
    if (name.contains('פונגימון') || name.contains('טלק')) {
      return 'assets/images/eq_fungimon_powder.png';
    }

    // 45. Calamine Lotion (קלמין / גירויי עור / שפשפות)
    if (name.contains('קלמין') || name.contains('גירויים') || name.contains('שפשפות')) {
      return 'assets/images/eq_calamine.png';
    }

    // 46. Clinic Forms 102 & 530 (פנקס הפניות רופא טופס 102 / פנקס רישום טיפולים טופס 530)
    if (name.contains('טופס 102') || name.contains('טופס 530') || name.contains('פנקס')) {
      return 'assets/images/eq_form_102.png';
    }

    // 47. Company Medical Box (ארגז עץ / ארגז עזרה ראשונה)
    if (name.contains('ארגז עץ') || name.contains('ארגז עזרה ראשונה') || name.contains('הקופסה עצמה')) {
      return 'assets/images/eq_company_box.png';
    }

    // 48. Actiq Fentanyl Lozenge (סוכריית אקטיק / actiq)
    if (name.contains('אקטיק') || name.contains('actiq') || name.contains('פנטניל')) {
      return 'assets/images/eq_actiq.png';
    }

    // 49. Dexamol / Acamol Paracetamol 500mg (פראצטמול / אקמול טבליות / אקמול קפליות / דקסמול)
    if (name.contains('דקסמול') ||
        name.contains('אקמול') ||
        name.contains('פראצטמול') ||
        name.contains('paracetamol')) {
      return 'assets/images/eq_dexamol.png';
    }

    // 50. Optalgin Dipyrone 500mg (דיפירון / אופטלגין טבליות)
    if (name.contains('אופטלגין') || name.contains('דיפירון') || name.contains('dipyrone')) {
      return 'assets/images/eq_optalgin.jpg';
    }

    // 51. Zovirax Aciclovir Cream (קרם זובירקס 2 גרם / משחת זובירקס)
    if (name.contains('זובירקס') || name.contains('zovirax') || name.contains('אציקלוביר')) {
      return 'assets/images/eq_zovirax.png';
    }

    return null;
  }
}
