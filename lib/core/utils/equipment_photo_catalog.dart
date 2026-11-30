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

    // 2. H&H Compressed Gauze / Kerlix (תחבושת קרליקס / גזה דחוסה)
    if (name.contains('גזה דחוסה') ||
        name.contains('קרליקס') ||
        name.contains('compressed')) {
      return 'assets/images/eq_compressed_gauze.jpg';
    }

    // 3. Abdominal / Large Field Bandage (תחבושת אלסטית לבנה / תחבושת שדה גדולה / תחבושת בטן)
    if (name.contains('תחבושת בטן') ||
        name.contains('תחבושת שדה גדולה') ||
        name.contains('לבטן')) {
      return 'assets/images/eq_abdominal_bandage.png';
    }

    // 4. First Care Israeli Emergency Bandage (תחבושת אישית / תחבושת שדה קטנה)
    if (name.contains('תחבושת אישית') ||
        name.contains('תחבושות אישיות') ||
        name.contains('תחבושת שדה קטנה') ||
        name.contains('first care')) {
      return 'assets/images/eq_first_care_bandage.jpg';
    }

    // 5. Micropore Surgical Tape Roll (גליל פלסטר / נייר דביק / מיקרופור)
    if (name.contains('מיקרופור') ||
        name.contains('גליל פלסטר') ||
        name.contains('נייר דביק') ||
        name.contains('גלילי פלסטר')) {
      return 'assets/images/eq_micropore.png';
    }

    // 6. Triangular Bandage (משולשי בד)
    if (name.contains('משולש בד') || name.contains('משולשי בד')) {
      return 'assets/images/eq_triangular_bandage.png';
    }

    // 7. Sterile Gauze Pad (פדי גזה סטריליים 3×3 / פד גזה)
    if (name.contains('פדי גזה') ||
        name.contains('פד גזה') ||
        (name.contains('פדים סטריליים') && name.contains('גזה'))) {
      return 'assets/images/eq_gauze_pad.png';
    }

    // 8. Adhesive Plasters Box (פלסטרים / פלסטרים קטנים לפצעים)
    if (name.contains('פלסטרים קטנים') || name == 'פלסטר' || name == 'פלסטרים') {
      return 'assets/images/eq_plasters_box.png';
    }

    // 9. Thermal Rescue Blanket (שמיכת הצלה (מילוט) / שמיכת מילוט)
    if (name.contains('שמיכת הצלה') ||
        name.contains('שמיכת מילוט') ||
        name.contains('מילוט') ||
        name.contains('היפותרמיה')) {
      return 'assets/images/eq_thermal_blanket.png';
    }

    // 10. Elastic Bandage 4 inch (אגד אלסטי 4 אינץ' / תחבושת אלסטית 4 אינץ')
    if (name.contains('אגד אלסטי') || name.contains('תחבושת אלסטית')) {
      return 'assets/images/eq_elastic_bandage.png';
    }

    // 11. Gauze Bandage Roll (תחבושת גאזה 3 אינץ' / אגד גזה)
    if (name.contains('תחבושת גאזה') ||
        name.contains('תחבושת גזה') ||
        name.contains('אגד גזה')) {
      return 'assets/images/eq_gauze_roll.png';
    }

    // 12. Disposable Nitrile Gloves (כפפות רפואיות חד פעמיות)
    if (name.contains('כפפות')) {
      return 'assets/images/eq_gloves.png';
    }

    // 13. Digital Thermometer (מד חום / מדחום)
    if (name.contains('מד חום') || name.contains('מדחום')) {
      return 'assets/images/eq_thermometer.png';
    }

    // 14. Manual Blood Pressure Cuff & Stethoscope (מד לחץ דם ידני / סטטוסקופ)
    if (name.contains('לחץ דם') || name.contains('סטטוסקופ')) {
      return 'assets/images/eq_bp_cuff_stethoscope.png';
    }

    // 15. Fingertip Pulse Oximeter (מד סטורציה לאצבע MD300)
    if (name.contains('סטורציה') || name.contains('חמצן בדם') || name.contains('md300')) {
      return 'assets/images/eq_pulse_oximeter.png';
    }

    // 16. Cotton Swabs / Q-Tips (מקלות עץ עם צמר גפן 6 אינץ' / צמרוני אוזניים)
    if (name.contains('מקלות עץ') ||
        name.contains('מקלוני עץ') ||
        name.contains('צמרוני') ||
        (name.contains('מקלוני') && name.contains('צמר גפן'))) {
      return 'assets/images/eq_cotton_swabs.png';
    }

    // 17. Cotton Wool Bag (צמר גפן 100 גרם בשקית)
    if (name.contains('צמר גפן')) {
      return 'assets/images/eq_cotton_wool.png';
    }

    // 18. Trauma Shears (מספריים לחומר ע"ר (מלע"כ) / מספרי חובשים)
    if (name.contains('מלע"כ') ||
        name.contains('מלעכ') ||
        name.contains('מספריים') ||
        name.contains('מספרי חובשים')) {
      return 'assets/images/eq_trauma_shears.png';
    }

    // 19. Hartmann's / IV Fluid Bag (שקית נוזלים לעירוי הרטמן / תמיסת הרטמן)
    if (name.contains('הרטמן') ||
        name.contains('שקית נוזלים לעירוי') ||
        name.contains('שקיות נוזלים לעירוי')) {
      return 'assets/images/eq_hartmann_solution.png';
    }

    // 20. Orange Venflon 14G (ונפלון כתום 14G)
    if (name.contains('14g') ||
        name.contains('ונפלון כתום') ||
        name.contains('נקז אוויר')) {
      return 'assets/images/eq_venflon_orange_14g.png';
    }

    // 21. Green Venflon 18G (ונפלון ירוק 18G)
    if (name.contains('18g') ||
        name.contains('ונפלון ירוק') ||
        (name.contains('ונפלון') && !name.contains('22g') && !name.contains('כחול'))) {
      return 'assets/images/eq_venflon_green_18g.png';
    }

    // 22. Mosquito Repellent (תכשיר דוחה יתושים)
    if (name.contains('יתושים') || name.contains('באזז') || name.contains('buzz')) {
      return 'assets/images/eq_mosquito_repellent.png';
    }

    // 23. Actiq Fentanyl Lozenge (סוכריית אקטיק / actiq)
    if (name.contains('אקטיק') || name.contains('actiq') || name.contains('פנטניל')) {
      return 'assets/images/eq_actiq.png';
    }

    // 24. Dexamol / Acamol Paracetamol 500mg (פראצטמול / אקמול טבליות / אקמול קפליות / דקסמול)
    if (name.contains('דקסמול') ||
        name.contains('אקמול') ||
        name.contains('פראצטמול') ||
        name.contains('paracetamol')) {
      return 'assets/images/eq_dexamol.png';
    }

    // 25. Optalgin Dipyrone 500mg (דיפירון / אופטלגין טבליות)
    if (name.contains('אופטלגין') || name.contains('דיפירון') || name.contains('dipyrone')) {
      return 'assets/images/eq_optalgin.jpg';
    }

    // 26. Zovirax Aciclovir Cream (קרם זובירקס 2 גרם / משחת זובירקס)
    if (name.contains('זובירקס') || name.contains('zovirax') || name.contains('אציקלוביר')) {
      return 'assets/images/eq_zovirax.png';
    }

    return null;
  }
}
