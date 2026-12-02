import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:chopel_app/core/auth/auth_service.dart';
import 'package:chopel_app/core/database/database_service.dart';
import 'package:chopel_app/core/network/unit_service.dart';
import 'package:chopel_app/core/utils/default_equipment_catalog.dart';
import 'package:chopel_app/core/utils/equipment_photo_catalog.dart';
import 'package:chopel_app/features/dashboard/providers.dart';
import 'package:chopel_app/models/equipment.dart';

final equipmentDatabaseProvider = Provider<DatabaseService>((ref) => DatabaseService());

class EquipmentNotifier extends AsyncNotifier<List<Equipment>> {
  final Set<String> _seedingMedicIds = {};

  @override
  FutureOr<List<Equipment>> build() async {
    final user = AuthService().currentUser;
    if (user?.unitId != null) {
      final unitId = user!.unitId!;
      final cacheKey = 'cached_equipment_$unitId';
      try {
        final prefs = await SharedPreferences.getInstance();
        final cachedStr = prefs.getString(cacheKey);
        if (cachedStr != null && cachedStr.isNotEmpty) {
          final decoded = jsonDecode(cachedStr) as List;
          var cachedItems = decoded
              .map((m) => _attachBuiltInPhotoIfNeeded(Equipment.fromMap(Map<String, dynamic>.from(m as Map))))
              .toList();
          if (cachedItems.isNotEmpty) {
            if (_needsSapCatalogMigration(cachedItems, prefs, unitId)) {
              final cachedImages = _readCachedImages(prefs, cacheKey);
              cachedItems = _buildSapMigratedItems(unitId, cachedItems, cachedImages);
              unawaited(_persistLocalCache(unitId, cachedItems));
            }
            unawaited(_refreshEquipmentInBackground());
            return cachedItems;
          }
        }
      } catch (_) {}
    }
    return _loadEquipment();
  }

  static String _sapMigrationFlagKey(String unitId) => 'sap_catalog_migrated_v82_$unitId';

  bool _needsSapCatalogMigration(List<Equipment> items, SharedPreferences prefs, String unitId) {
    if (items.isEmpty) return false;
    final hasLegacyItems = items.any((e) =>
        e.name.contains('טופס 135') ||
        e.name.contains('ונפלון כחול 22G') ||
        e.name == 'כדורי אימודיום' ||
        e.name.contains('בקבוקוני פולידין וסביעור') ||
        e.name.contains('ארגז עזרה ראשונה (הקופסה עצמה)') ||
        e.name.contains('תחבושת פולין') ||
        e.name.contains('תחבושת שדה גדולה') ||
        e.name.contains('גליל פלסטר / נייר דביק') ||
        e.name == 'חוסם עורקים (CAT / סיליקון)');
    if (hasLegacyItems) return true;
    // Once migrated to v82, respect intentional user edits/deletions!
    if (prefs.getBool(_sapMigrationFlagKey(unitId)) == true) return false;
    final hasV82Markers = items.any((e) => e.name.contains('חוסם עורקים גומי סיליקון')) &&
        items.any((e) => e.name.contains('אקטיק')) &&
        items.any((e) => e.name.contains('לייקופלסט')) &&
        items.any((e) => e.name.contains('תחבושת מטלין'));
    return !hasV82Markers;
  }

  List<Equipment> _buildSapMigratedItems(
    String unitId,
    List<Equipment> existingItems,
    Map<String, String> cachedImages,
  ) {
    final preservedStations = existingItems.where((e) => e.isStationOrVehicle).toList();
    final medicIds = <String>{
      for (final e in existingItems)
        if (e.vestOwnerId != null && e.vestOwnerId!.isNotEmpty) e.vestOwnerId!,
      if (AuthService().currentUser?.id != null && AuthService().currentUser!.id.isNotEmpty)
        AuthService().currentUser!.id,
    };

    final rawRows = <Map<String, dynamic>>[
      ...DefaultEquipmentCatalog.buildCompanyBoxRows(unitId),
      if (medicIds.isEmpty)
        ...DefaultEquipmentCatalog.buildRowsForUnit(
          unitId,
          catalogSource: DefaultEquipmentCatalog.items.where((i) => i['category'] == 'וסט חובש').toList(),
        )
      else
        for (final mId in medicIds) ...DefaultEquipmentCatalog.buildMedicVestRows(unitId, mId),
    ];

    final sapItems = rawRows.map((row) {
      var eq = _attachBuiltInPhotoIfNeeded(Equipment.fromMap(row));
      if (eq.imagePath == null || eq.imagePath!.isEmpty) {
        final customByName = cachedImages['name::${eq.name.trim()}'];
        if (customByName != null && customByName.isNotEmpty) {
          eq = eq.copyWith(imagePath: customByName);
        }
      }
      return eq;
    }).toList();

    return <Equipment>[...sapItems, ...preservedStations];
  }

  Future<void> _refreshEquipmentInBackground() async {
    try {
      final fresh = await _loadEquipment();
      if (fresh.isNotEmpty) {
        state = AsyncValue.data(fresh);
      }
    } catch (_) {}
  }

  Equipment _attachBuiltInPhotoIfNeeded(Equipment eq) {
    if (eq.imagePath != null && eq.imagePath!.isNotEmpty) return eq;
    final builtIn = EquipmentPhotoCatalog.resolveBuiltInPhoto(eq.name);
    if (builtIn != null) {
      return eq.copyWith(imagePath: builtIn);
    }
    return eq;
  }

  Future<void> _persistLocalCache(String unitId, List<Equipment> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = items.map((e) => e.toMap()).toList();
      await prefs.setString('cached_equipment_$unitId', jsonEncode(jsonList));
    } catch (_) {}
  }

  Map<String, String> _readCachedImages(SharedPreferences prefs, String cacheKey) {
    final result = <String, String>{};
    // Also read shared by-name photo map so real photos propagate to all vests
    final byNameRaw = prefs.getString('equipment_photos_by_name_v1');
    if (byNameRaw != null && byNameRaw.isNotEmpty) {
      try {
        final byNameMap = jsonDecode(byNameRaw) as Map;
        byNameMap.forEach((k, v) {
          if (k != null && v != null && v.toString().isNotEmpty) {
            result['name::${k.toString().trim()}'] = v.toString();
          }
        });
      } catch (_) {}
    }
    final cachedStr = prefs.getString(cacheKey);
    if (cachedStr == null || cachedStr.isEmpty) return result;
    try {
      final decoded = jsonDecode(cachedStr) as List;
      for (final raw in decoded) {
        if (raw is Map) {
          final id = raw['id']?.toString();
          final name = raw['name']?.toString().trim();
          final img = raw['image_path']?.toString();
          if (id != null && img != null && img.isNotEmpty) {
            result[id] = img;
          }
          if (name != null && name.isNotEmpty && img != null && img.isNotEmpty) {
            result['name::$name'] = img;
          }
        }
      }
    } catch (_) {}
    return result;
  }

  Future<List<Equipment>> _loadEquipment() async {
    final user = AuthService().currentUser;
    if (user?.unitId == null) return [];

    final unitId = user!.unitId!;
    final cacheKey = 'cached_equipment_$unitId';
    final seededKey = 'equipment_seeded_$unitId';
    final prefs = await SharedPreferences.getInstance();
    final cachedImages = _readCachedImages(prefs, cacheKey);

    try {
      final response = await Supabase.instance.client
          .from('equipment')
          .select()
          .eq('unit_id', unitId)
          .order('name')
          .timeout(const Duration(seconds: 5));

      var items = (response as List).map((map) {
        final eq = Equipment.fromMap(Map<String, dynamic>.from(map));
        if (eq.imagePath != null && eq.imagePath!.isNotEmpty) {
          cachedImages['name::${eq.name.trim()}'] = eq.imagePath!;
        }
        return eq;
      }).toList();

      // Propagate any real photo by item ID, by item name, or from built-in real photo catalog
      items = items.map((eq) {
        if (eq.imagePath == null || eq.imagePath!.isEmpty) {
          final byId = cachedImages[eq.id];
          final byName = cachedImages['name::${eq.name.trim()}'];
          final builtIn = EquipmentPhotoCatalog.resolveBuiltInPhoto(eq.name);
          final resolvedPhoto = byId ?? byName ?? builtIn;
          if (resolvedPhoto != null && resolvedPhoto.isNotEmpty) {
            return eq.copyWith(imagePath: resolvedPhoto);
          }
        }
        return eq;
      }).toList();

      // Auto-migrate any existing unit still holding the legacy pre-SAP equipment list to the official SAP standard!
      if (items.isNotEmpty && _needsSapCatalogMigration(items, prefs, unitId)) {
        final oldBoxAndVestIds = items
            .where((e) => !e.isStationOrVehicle)
            .map((e) => e.id)
            .toList();
        final migratedAll = _buildSapMigratedItems(unitId, items, cachedImages);
        final newBoxAndVestRows = migratedAll
            .where((e) => !e.isStationOrVehicle)
            .map((e) => e.toSupabaseMap())
            .toList();

        items = migratedAll;
        try {
          if (oldBoxAndVestIds.isNotEmpty) {
            await Supabase.instance.client
                .from('equipment')
                .delete()
                .inFilter('id', oldBoxAndVestIds);
          }
          if (newBoxAndVestRows.isNotEmpty) {
            await Supabase.instance.client
                .from('equipment')
                .insert(newBoxAndVestRows);
          }
          await prefs.setBool(_sapMigrationFlagKey(unitId), true);
        } catch (migErr) {
          debugPrint('SAP catalog cloud migration warning: $migErr');
        }
      } else if (items.isNotEmpty) {
        await prefs.setBool(_sapMigrationFlagKey(unitId), true);
      }

      // Auto-seed standard IDF equipment once for units that have 0 items yet
      if (items.isEmpty && !(prefs.getBool(seededKey) ?? false)) {
        try {
          final seededRows = await UnitService().seedUnitEquipment(unitId);
          items = seededRows.map((m) => Equipment.fromMap(m)).toList()
            ..sort((a, b) => a.name.compareTo(b.name));
          await prefs.setBool(seededKey, true);
          ref.invalidate(dashboardMetricsProvider);
        } catch (seedErr) {
          debugPrint('Cloud equipment seed failed, falling back to local standard kit: $seedErr');
          final fallbackRows = DefaultEquipmentCatalog.buildRowsForUnit(unitId);
          items = fallbackRows.map((m) => Equipment.fromMap(m)).toList()
            ..sort((a, b) => a.name.compareTo(b.name));
        }
      } else if (items.isNotEmpty) {
        await prefs.setBool(seededKey, true);
      }

      await _persistLocalCache(unitId, items);
      return items;
    } catch (e) {
      // Offline fallback: load from cached json
      final cachedStr = prefs.getString(cacheKey);
      if (cachedStr != null && cachedStr.isNotEmpty) {
        try {
          final decoded = jsonDecode(cachedStr) as List;
          final cachedItems = decoded
              .map((m) => Equipment.fromMap(Map<String, dynamic>.from(m)))
              .toList();
          if (cachedItems.isNotEmpty) return cachedItems;
        } catch (_) {}
      }

      // First-time offline fallback: provide standard IDF kit locally
      final fallbackRows = DefaultEquipmentCatalog.buildRowsForUnit(unitId);
      final fallbackItems = fallbackRows.map((m) => Equipment.fromMap(m)).toList()
        ..sort((a, b) => a.name.compareTo(b.name));
      await _persistLocalCache(unitId, fallbackItems);
      return fallbackItems;
    }
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _loadEquipment());
  }

  /// Explicitly loads the standard IDF equipment kit into the unit.
  Future<void> seedStandardCatalog() async {
    final user = AuthService().currentUser;
    if (user?.unitId == null) return;

    final unitId = user!.unitId!;
    state = const AsyncValue.loading();

    try {
      List<Map<String, dynamic>> rows;
      try {
        rows = await UnitService().seedUnitEquipment(unitId);
      } catch (e) {
        debugPrint('seedStandardCatalog cloud insert warning: $e');
        rows = DefaultEquipmentCatalog.buildRowsForUnit(unitId);
      }

      final items = rows.map((m) => Equipment.fromMap(m)).toList()
        ..sort((a, b) => a.name.compareTo(b.name));

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('equipment_seeded_$unitId', true);
      await _persistLocalCache(unitId, items);

      state = AsyncValue.data(items);
      ref.invalidate(dashboardMetricsProvider);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  /// Ensures that [medicId] has a personal standard IDF `וסט חובש` initialized.
  Future<void> ensureMedicVestSeeded(
    String medicId, {
    required bool includeLegacyUnassigned,
  }) async {
    if (medicId.isEmpty || _seedingMedicIds.contains(medicId)) return;
    final user = AuthService().currentUser;
    final unitId = user?.unitId;
    if (unitId == null) return;

    final currentList = state.value;
    if (currentList == null) return;

    final alreadyExists = currentList.any(
      (e) => e.belongsToMedicVest(medicId, includeLegacyUnassigned: includeLegacyUnassigned),
    );
    if (alreadyExists) return;

    _seedingMedicIds.add(medicId);
    try {
      final rows = DefaultEquipmentCatalog.buildMedicVestRows(unitId, medicId);
      final seededVestItems = rows.map((m) => Equipment.fromMap(m)).toList();
      final updatedList = <Equipment>[...currentList, ...seededVestItems]
        ..sort((a, b) => a.name.compareTo(b.name));

      // Instant 0ms optimistic state update
      state = AsyncValue.data(updatedList);
      await _persistLocalCache(unitId, updatedList);
      ref.invalidate(dashboardMetricsProvider);

      // Persist to Supabase in background (skip cloud insert for synthetic demo preview IDs if needed,
      // though `category` is plain text and unit_id is valid so cloud insert works for real & manual medics too!)
      if (!medicId.startsWith('demo_medic_')) {
        try {
          await Supabase.instance.client.from('equipment').insert(rows);
        } catch (e) {
          debugPrint('ensureMedicVestSeeded cloud insert warning: $e');
        }
      }
    } finally {
      _seedingMedicIds.remove(medicId);
    }
  }

  /// Optimistically inserts or updates an equipment item (including its base64 photo) in 0ms.
  /// If a real photo is set on [item], automatically propagates that photo to all items
  /// with the same name across the company box and all medics' vests!
  Future<void> upsertItem(Equipment item) async {
    final currentList = List<Equipment>.from(state.value ?? []);
    final existingIdx = currentList.indexWhere((e) => e.id == item.id);
    if (existingIdx != -1) {
      currentList[existingIdx] = item;
    } else {
      currentList.add(item);
      currentList.sort((a, b) => a.name.compareTo(b.name));
    }

    final cleanName = item.name.trim();
    final hasPhoto = item.imagePath != null && item.imagePath!.isNotEmpty;
    final siblingUpdates = <Equipment>[];

    if (hasPhoto && cleanName.isNotEmpty) {
      for (int i = 0; i < currentList.length; i++) {
        final other = currentList[i];
        if (other.id != item.id &&
            other.name.trim() == cleanName &&
            other.imagePath != item.imagePath) {
          final updatedSibling = other.copyWith(imagePath: item.imagePath);
          currentList[i] = updatedSibling;
          siblingUpdates.add(updatedSibling);
        }
      }
      // Persist by-name photo cache so newly seeded vests get it automatically
      try {
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString('equipment_photos_by_name_v1');
        final map = raw != null && raw.isNotEmpty
            ? Map<String, dynamic>.from(jsonDecode(raw) as Map)
            : <String, dynamic>{};
        map[cleanName] = item.imagePath;
        await prefs.setString('equipment_photos_by_name_v1', jsonEncode(map));
      } catch (_) {}
    }

    // 0ms optimistic update so UI & photo update immediately
    state = AsyncValue.data(currentList);

    final unitId = item.unitId ?? AuthService().currentUser?.unitId;
    if (unitId != null) {
      await _persistLocalCache(unitId, currentList);
    }
    ref.invalidate(dashboardMetricsProvider);

    if (unitId != null) {
      final rowsToUpsert = [
        item.toSupabaseMap(),
        ...siblingUpdates.map((s) => s.toSupabaseMap()),
      ];
      await Supabase.instance.client.from('equipment').upsert(rowsToUpsert);
    }

    try {
      final db = await DatabaseService().database;
      final localMap = item.toMap();
      if (existingIdx != -1) {
        await db.update('equipment', localMap, where: 'id = ?', whereArgs: [item.id]);
      } else {
        await db.insert('equipment', localMap);
      }
    } catch (_) {}
  }

  /// Optimistically removes an equipment item in 0ms.
  Future<void> deleteItem(String id) async {
    final currentList = List<Equipment>.from(state.value ?? []);
    currentList.removeWhere((e) => e.id == id);
    state = AsyncValue.data(currentList);

    final unitId = AuthService().currentUser?.unitId;
    if (unitId != null) {
      await _persistLocalCache(unitId, currentList);
    }
    ref.invalidate(dashboardMetricsProvider);

    await Supabase.instance.client.from('equipment').delete().eq('id', id);

    try {
      final db = await DatabaseService().database;
      await db.delete('equipment', where: 'id = ?', whereArgs: [id]);
    } catch (_) {}
  }

  /// Optimistically adjust quantity directly from the list (+1 / -1)
  Future<void> adjustQuantity(String id, int delta) async {
    final currentList = state.value ?? [];
    final index = currentList.indexWhere((e) => e.id == id);
    if (index == -1) return;

    final item = currentList[index];
    final newQty = (item.quantity + delta).clamp(0, 9999);
    if (newQty == item.quantity) return;

    final newStatus = newQty < item.minimumRequired
        ? 'MISSING'
        : (item.status == 'EXPIRING_SOON' ? 'EXPIRING_SOON' : 'IN_STOCK');

    final updatedItem = item.copyWith(quantity: newQty, status: newStatus);
    final updatedList = List<Equipment>.from(currentList);
    updatedList[index] = updatedItem;

    // 0ms optimistic UI update
    state = AsyncValue.data(updatedList);

    final user = AuthService().currentUser;
    if (user?.unitId != null) {
      await _persistLocalCache(user!.unitId!, updatedList);
    }

    ref.invalidate(dashboardMetricsProvider);

    // Sync to Supabase in background (preserves IMG: photo in expiration_date!)
    try {
      await Supabase.instance.client
          .from('equipment')
          .upsert(updatedItem.toSupabaseMap());
    } catch (_) {}

    try {
      final db = await DatabaseService().database;
      await db.update('equipment', {'quantity': newQty, 'status': newStatus}, where: 'id = ?', whereArgs: [id]);
    } catch (_) {}
  }

  /// Restocks all specified [itemIds] up to their `minimumRequired` standard in one 0ms operation.
  Future<int> restockItemsToMinimum(List<String> itemIds) async {
    if (itemIds.isEmpty) return 0;
    final idSet = itemIds.toSet();
    final currentList = state.value ?? [];
    final updatedList = List<Equipment>.from(currentList);
    final changedItems = <Equipment>[];

    for (int i = 0; i < updatedList.length; i++) {
      final item = updatedList[i];
      if (idSet.contains(item.id) && item.quantity < item.minimumRequired) {
        final restocked = item.copyWith(
          quantity: item.minimumRequired,
          status: item.status == 'EXPIRING_SOON' ? 'EXPIRING_SOON' : 'IN_STOCK',
        );
        updatedList[i] = restocked;
        changedItems.add(restocked);
      }
    }

    if (changedItems.isEmpty) return 0;

    state = AsyncValue.data(updatedList);
    final user = AuthService().currentUser;
    if (user?.unitId != null) {
      await _persistLocalCache(user!.unitId!, updatedList);
    }
    ref.invalidate(dashboardMetricsProvider);

    try {
      await Supabase.instance.client
          .from('equipment')
          .upsert(changedItems.map((e) => e.toSupabaseMap()).toList());
    } catch (_) {}

    return changedItems.length;
  }

  /// Transfers [transferQty] units from [sourceItemId] (e.g., Company Box) into [targetCategory] (e.g., Medic Vest).
  Future<bool> transferBetweenCategories({
    required String sourceItemId,
    required String targetCategory,
    required int transferQty,
  }) async {
    if (transferQty <= 0) return false;
    final currentList = state.value ?? [];
    final sourceIdx = currentList.indexWhere((e) => e.id == sourceItemId);
    if (sourceIdx == -1) return false;

    final sourceItem = currentList[sourceIdx];
    if (sourceItem.quantity < transferQty) return false;

    final updatedList = List<Equipment>.from(currentList);
    final newSourceQty = sourceItem.quantity - transferQty;
    final newSourceStatus = newSourceQty < sourceItem.minimumRequired
        ? 'MISSING'
        : (sourceItem.status == 'EXPIRING_SOON' ? 'EXPIRING_SOON' : 'IN_STOCK');

    final updatedSource = sourceItem.copyWith(
      quantity: newSourceQty,
      status: newSourceStatus,
    );
    updatedList[sourceIdx] = updatedSource;

    final targetIdx = updatedList.indexWhere(
      (e) => e.category == targetCategory && e.name.trim() == sourceItem.name.trim(),
    );

    Equipment updatedTarget;
    if (targetIdx != -1) {
      final existingTarget = updatedList[targetIdx];
      final newTargetQty = existingTarget.quantity + transferQty;
      final newTargetStatus = newTargetQty < existingTarget.minimumRequired
          ? 'MISSING'
          : (existingTarget.status == 'EXPIRING_SOON' ? 'EXPIRING_SOON' : 'IN_STOCK');
      updatedTarget = existingTarget.copyWith(
        quantity: newTargetQty,
        status: newTargetStatus,
      );
      updatedList[targetIdx] = updatedTarget;
    } else {
      updatedTarget = Equipment(
        id: const Uuid().v4(),
        unitId: sourceItem.unitId ?? AuthService().currentUser?.unitId,
        name: sourceItem.name,
        category: targetCategory,
        quantity: transferQty,
        minimumRequired: sourceItem.minimumRequired,
        status: 'IN_STOCK',
        itemType: sourceItem.itemType,
      );
      updatedList.add(updatedTarget);
      updatedList.sort((a, b) => a.name.compareTo(b.name));
    }

    state = AsyncValue.data(updatedList);
    final user = AuthService().currentUser;
    if (user?.unitId != null) {
      await _persistLocalCache(user!.unitId!, updatedList);
    }
    ref.invalidate(dashboardMetricsProvider);

    try {
      await Supabase.instance.client.from('equipment').upsert([
        updatedSource.toSupabaseMap(),
        updatedTarget.toSupabaseMap(),
      ]);
    } catch (_) {}

    return true;
  }

  /// Adds a new equipment item across multiple medic vest categories simultaneously in 0ms.
  Future<int> addItemToAllMedicVests(
    Equipment templateItem,
    List<String> targetVestCategories,
  ) async {
    final categories = targetVestCategories.toSet();
    categories.add(templateItem.category);
    final currentList = List<Equipment>.from(state.value ?? const []);
    final newItems = <Equipment>[];

    for (final cat in categories) {
      final alreadyHas = currentList.any(
        (e) => e.category == cat && e.name.trim() == templateItem.name.trim(),
      );
      if (alreadyHas) continue;
      final copy = Equipment(
        id: cat == templateItem.category ? templateItem.id : const Uuid().v4(),
        unitId: templateItem.unitId,
        name: templateItem.name,
        category: cat,
        itemType: templateItem.itemType,
        quantity: templateItem.quantity,
        minimumRequired: templateItem.minimumRequired,
        status: templateItem.status,
        imagePath: templateItem.imagePath,
      );
      currentList.add(copy);
      newItems.add(copy);
    }

    if (newItems.isEmpty) return 0;

    currentList.sort((a, b) => a.name.compareTo(b.name));
    state = AsyncValue.data(currentList);
    final unitId = templateItem.unitId ?? AuthService().currentUser?.unitId;
    if (unitId != null) {
      await _persistLocalCache(unitId, currentList);
    }
    ref.invalidate(dashboardMetricsProvider);

    try {
      await Supabase.instance.client
          .from('equipment')
          .upsert(newItems.map((e) => e.toSupabaseMap()).toList());
    } catch (_) {}

    return newItems.length;
  }

  /// Seeds a standard tactical vehicle/outpost medical kit under `עמדה/רכב::<stationName>`.
  Future<int> seedVehicleOrStationKit(String stationName) async {
    final cleanStation = stationName.trim();
    if (cleanStation.isEmpty) return 0;
    final targetCat = Equipment.stationCategoryFor(cleanStation);
    final unitId = AuthService().currentUser?.unitId;
    final currentList = List<Equipment>.from(state.value ?? const []);

    const baseVehicleItems = [
      {'name': 'חוסם עורקים CAT', 'item_type': 'קבוע', 'qty': 2},
      {'name': 'תחבושת אישית', 'item_type': 'מתכלה', 'qty': 4},
      {'name': 'תחבושת קרליקס / גזה דחוסה', 'item_type': 'קבוע', 'qty': 2},
      {'name': 'תחבושת המוסטטית לעצירת דימומים / קומבאט גאז (10×10)', 'item_type': 'קבוע', 'qty': 1},
      {'name': 'שמיכת הצלה (מילוט)', 'item_type': 'קבוע', 'qty': 2},
      {'name': 'משולשי בד', 'item_type': 'מתכלה', 'qty': 2},
      {'name': 'מספריים לחומר ע"ר (מלע"כ)', 'item_type': 'קבוע', 'qty': 1},
      {'name': 'כפפות רפואיות חד פעמיות (בינוני וגדול)', 'item_type': 'מתכלה', 'qty': 10},
    ];

    final newItems = <Equipment>[];
    for (final spec in baseVehicleItems) {
      final itemName = spec['name'] as String;
      final alreadyExists = currentList.any(
        (e) => e.category == targetCat && e.name.trim() == itemName,
      );
      if (alreadyExists) continue;
      final qty = spec['qty'] as int;
      final eq = _attachBuiltInPhotoIfNeeded(
        Equipment(
          id: const Uuid().v4(),
          unitId: unitId,
          name: itemName,
          category: targetCat,
          itemType: spec['item_type'] as String,
          quantity: qty,
          minimumRequired: qty,
          status: 'IN_STOCK',
        ),
      );
      currentList.add(eq);
      newItems.add(eq);
    }

    if (newItems.isEmpty) return 0;

    currentList.sort((a, b) => a.name.compareTo(b.name));
    state = AsyncValue.data(currentList);
    if (unitId != null) {
      await _persistLocalCache(unitId, currentList);
    }
    ref.invalidate(dashboardMetricsProvider);

    try {
      await Supabase.instance.client
          .from('equipment')
          .upsert(newItems.map((e) => e.toSupabaseMap()).toList());
    } catch (_) {}

    return newItems.length;
  }

  /// Removes all equipment items belonging to a vehicle/station category.
  Future<void> deleteStationCategory(String stationCategory) async {
    final currentList = List<Equipment>.from(state.value ?? const []);
    final idsToRemove = currentList
        .where((e) => e.category == stationCategory)
        .map((e) => e.id)
        .toList();
    if (idsToRemove.isEmpty) return;

    currentList.removeWhere((e) => e.category == stationCategory);
    state = AsyncValue.data(currentList);
    final unitId = AuthService().currentUser?.unitId;
    if (unitId != null) {
      await _persistLocalCache(unitId, currentList);
    }
    ref.invalidate(dashboardMetricsProvider);

    try {
      await Supabase.instance.client
          .from('equipment')
          .delete()
          .inFilter('id', idsToRemove);
    } catch (_) {}
  }
}

final equipmentProvider = AsyncNotifierProvider<EquipmentNotifier, List<Equipment>>(() {
  return EquipmentNotifier();
});

// For Combat Medic viewing their assigned equipment
final myAssignmentsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final user = AuthService().currentUser;
  if (user?.id == null) return [];

  final response = await Supabase.instance.client
      .from('equipment_assignments')
      .select('id, verification_status, equipment:equipment_id(name, expiration_date)')
      .eq('medic_id', user!.id);

  return response.map((row) {
    final eq = row['equipment'] as Map<String, dynamic>? ?? {};
    return {
      'assignment_id': row['id'],
      'verification_status': row['verification_status'],
      'name': eq['name'],
      'expiration_date': eq['expiration_date']
    };
  }).toList();
});
