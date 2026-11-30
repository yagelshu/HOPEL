import 'package:supabase_flutter/supabase_flutter.dart' as supa;
import 'package:local_auth/local_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:chopel_app/core/database/database_service.dart';
import 'package:chopel_app/core/auth/web_biometrics.dart';

class User {
  final String id;
  final String name;
  final String role;
  final String? phoneNumber;
  final String? platoon;
  final String? unitId;
  final String? unitName;
  final String? unitJoinCode;
  final String? activeDeploymentId;
  final String? activeDeploymentName;
  final int competencePoints;

  User({
    required this.id,
    required this.name,
    required this.role,
    this.phoneNumber,
    this.platoon,
    this.unitId,
    this.unitName,
    this.unitJoinCode,
    this.activeDeploymentId,
    this.activeDeploymentName,
    this.competencePoints = 0,
  });

  factory User.fromMap(Map<String, dynamic> map) {
    final rawPhone = map['phone_number']?.toString().trim();
    final rawPlatoon = map['platoon']?.toString().trim();
    return User(
      id: map['id'],
      name: map['name'] ?? 'משתמש',
      role: map['role'] ?? 'COMBAT_MEDIC',
      phoneNumber: (rawPhone != null && rawPhone.isNotEmpty) ? rawPhone : null,
      platoon: (rawPlatoon != null && rawPlatoon.isNotEmpty) ? rawPlatoon : null,
      unitId: map['unit_id'],
      unitName: map['unit_name'],
      unitJoinCode: map['unit_join_code'],
      activeDeploymentId: map['active_deployment_id'],
      activeDeploymentName: map['active_deployment_name'],
      competencePoints: map['competence_points'] ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'role': role,
      'phone_number': phoneNumber,
      'platoon': platoon,
      'unit_id': unitId,
      'unit_name': unitName,
      'unit_join_code': unitJoinCode,
      'active_deployment_id': activeDeploymentId,
      'active_deployment_name': activeDeploymentName,
      'competence_points': competencePoints,
    };
  }
}

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;

  AuthService._internal();

  static const String defaultWebRedirectUrl = 'https://yagelshu.github.io/HOPEL/';

  User? _currentUser;
  User? get currentUser => _currentUser;

  /// Allows a COMPANY_MEDIC (חופ"ל) to preview the exact UI and permissions of a specific COMBAT_MEDIC.
  final ValueNotifier<bool> previewAsCombatMedicNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<int> previewRevisionNotifier = ValueNotifier<int>(0);
  Map<String, String>? _previewMedicProfile;

  bool get isActualCompanyMedic => _currentUser?.role == 'COMPANY_MEDIC';
  bool get isPreviewingAsCombatMedic => isActualCompanyMedic && previewAsCombatMedicNotifier.value;
  String get effectiveRole =>
      isPreviewingAsCombatMedic ? 'COMBAT_MEDIC' : (_currentUser?.role ?? 'COMBAT_MEDIC');
  bool get isCompanyMedic => effectiveRole == 'COMPANY_MEDIC';

  Map<String, String>? get previewMedicProfile =>
      isPreviewingAsCombatMedic ? _previewMedicProfile : null;

  String? get effectiveUserId =>
      isPreviewingAsCombatMedic ? (_previewMedicProfile?['id'] ?? _currentUser?.id) : _currentUser?.id;

  String get effectiveUserName =>
      isPreviewingAsCombatMedic
          ? (_previewMedicProfile?['name'] ?? 'חובש בפלוגה')
          : (_currentUser?.name ?? 'חופ"ל');

  String? get effectiveUserPlatoon {
    if (isPreviewingAsCombatMedic) {
      return _previewMedicProfile?['platoon'];
    }
    return _currentUser?.platoon;
  }

  String? get effectiveUserPhone {
    if (isPreviewingAsCombatMedic) {
      return _previewMedicProfile?['phone'];
    }
    return _currentUser?.phoneNumber;
  }

  void startCombatMedicPreview({
    required String id,
    required String name,
    String? platoon,
    String? phone,
    bool isManual = false,
  }) {
    if (!isActualCompanyMedic) return;
    _previewMedicProfile = {
      'id': id,
      'name': name.trim().isEmpty ? 'חובש בפלוגה' : name.trim(),
      if (platoon != null && platoon.trim().isNotEmpty) 'platoon': platoon.trim(),
      if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      'is_manual': isManual ? 'true' : 'false',
    };
    previewAsCombatMedicNotifier.value = true;
    previewRevisionNotifier.value++;
  }

  void updatePreviewMedicDetails({
    required String name,
    String? phoneNumber,
    String? platoon,
  }) {
    if (!isPreviewingAsCombatMedic) return;
    final currentId = _previewMedicProfile?['id'] ?? 'demo_medic_${_currentUser?.unitId ?? 'unit'}';
    final isManual = _previewMedicProfile?['is_manual'] == 'true';
    startCombatMedicPreview(
      id: currentId,
      name: name,
      platoon: platoon,
      phone: phoneNumber,
      isManual: isManual,
    );
  }

  void setCombatMedicPreview(bool enabled) {
    final active = enabled && isActualCompanyMedic;
    if (!active) {
      _previewMedicProfile = null;
    } else {
      _previewMedicProfile ??= {
        'id': 'demo_medic_${_currentUser?.unitId ?? 'unit'}',
        'name': 'חובש לדוגמה',
      };
    }
    previewAsCombatMedicNotifier.value = active;
    previewRevisionNotifier.value++;
  }

  /// True when the app was opened from a password recovery link
  bool isPasswordRecovery = false;

  /// Optional auth error message captured from redirect URL hash/query (e.g. expired recovery link)
  String? pendingAuthErrorMessage;

  String? _extractRecoveryAmrTimestamp() {
    final session = _supabase.auth.currentSession;
    if (session == null) return null;
    try {
      final parts = session.accessToken.split('.');
      if (parts.length != 3) return null;
      final payloadStr = utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
      final payload = jsonDecode(payloadStr) as Map<String, dynamic>;
      final amr = payload['amr'];
      if (amr is List) {
        for (final entry in amr) {
          if (entry is Map && entry['method'] == 'recovery') {
            return entry['timestamp']?.toString() ?? 'recovery';
          }
        }
      }
    } catch (_) {}
    return null;
  }

  /// Inspects the active Supabase JWT `amr` claim to detect a recovery session
  /// even when URL fragments were stripped or PKCE `?code=` was used.
  Future<void> checkInitialRecoverySession() async {
    final ts = _extractRecoveryAmrTimestamp();
    if (ts == null) return;

    final prefs = await SharedPreferences.getInstance();
    final handledTs = prefs.getString('handled_recovery_amr_ts');
    if (ts == handledTs) return;

    final parsedSeconds = int.tryParse(ts);
    if (parsedSeconds != null) {
      final nowSeconds = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      if ((nowSeconds - parsedSeconds).abs() > 3600) {
        return;
      }
    }

    isPasswordRecovery = true;
  }

  /// Marks the current recovery session as completed so it doesn't prompt again.
  Future<void> markRecoveryHandled() async {
    isPasswordRecovery = false;
    final ts = _extractRecoveryAmrTimestamp();
    if (ts != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('handled_recovery_amr_ts', ts);
    }
  }

  void updateCurrentUserDeployment(String? deploymentId, String? deploymentName) {
    if (_currentUser != null) {
      _currentUser = User(
        id: _currentUser!.id,
        name: _currentUser!.name,
        role: _currentUser!.role,
        phoneNumber: _currentUser!.phoneNumber,
        platoon: _currentUser!.platoon,
        unitId: _currentUser!.unitId,
        unitName: _currentUser!.unitName,
        unitJoinCode: _currentUser!.unitJoinCode,
        activeDeploymentId: deploymentId,
        activeDeploymentName: deploymentName,
        competencePoints: _currentUser!.competencePoints,
      );
      _saveLocalProfile(_currentUser!.toMap());
    }
  }

  void updateCurrentUserUnit(String unitId, String unitName, String joinCode, {String? role}) {
    if (_currentUser != null) {
      _currentUser = User(
        id: _currentUser!.id,
        name: _currentUser!.name,
        role: role ?? _currentUser!.role,
        phoneNumber: _currentUser!.phoneNumber,
        platoon: _currentUser!.platoon,
        unitId: unitId,
        unitName: unitName,
        unitJoinCode: joinCode,
        activeDeploymentId: _currentUser!.activeDeploymentId,
        activeDeploymentName: _currentUser!.activeDeploymentName,
        competencePoints: _currentUser!.competencePoints,
      );
      _saveLocalProfile(_currentUser!.toMap());
    }
  }

  static String pendingPointsKeyFor(String userId) => 'pending_competence_points_$userId';

  void updateCompetencePoints(int additionalPoints) {
    if (_currentUser != null) {
      final newPoints = _currentUser!.competencePoints + additionalPoints;
      _currentUser = User(
        id: _currentUser!.id,
        name: _currentUser!.name,
        role: _currentUser!.role,
        phoneNumber: _currentUser!.phoneNumber,
        platoon: _currentUser!.platoon,
        unitId: _currentUser!.unitId,
        unitName: _currentUser!.unitName,
        unitJoinCode: _currentUser!.unitJoinCode,
        activeDeploymentId: _currentUser!.activeDeploymentId,
        activeDeploymentName: _currentUser!.activeDeploymentName,
        competencePoints: newPoints,
      );
      _saveLocalProfile(_currentUser!.toMap());
    }
  }

  /// Awards [additionalPoints] immediately in local state/cache and syncs to Supabase,
  /// queuing any unsynced delta safely if the device is currently offline.
  Future<void> awardCompetencePoints(int additionalPoints) async {
    if (additionalPoints <= 0) return;
    final user = _currentUser;
    if (user == null) return;

    updateCompetencePoints(additionalPoints);

    final prefs = await SharedPreferences.getInstance();
    final key = pendingPointsKeyFor(user.id);
    final currentPending = prefs.getInt(key) ?? 0;
    await prefs.setInt(key, currentPending + additionalPoints);

    await _flushPendingCompetencePointsForUser(user.id);
  }

  Future<int?> _flushPendingCompetencePointsForUser(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final key = pendingPointsKeyFor(userId);
    final pending = prefs.getInt(key) ?? 0;
    if (pending <= 0) return null;

    try {
      final row = await _supabase
          .from('users')
          .select('competence_points')
          .eq('id', userId)
          .maybeSingle();
      if (row == null) return null;
      final serverPoints = (row['competence_points'] as num?)?.toInt() ?? 0;
      final mergedTotal = serverPoints + pending;

      await _supabase.from('users').update({
        'competence_points': mergedTotal,
      }).eq('id', userId);

      await prefs.remove(key);
      if (_currentUser?.id == userId) {
        _currentUser = User(
          id: _currentUser!.id,
          name: _currentUser!.name,
          role: _currentUser!.role,
          phoneNumber: _currentUser!.phoneNumber,
          platoon: _currentUser!.platoon,
          unitId: _currentUser!.unitId,
          unitName: _currentUser!.unitName,
          unitJoinCode: _currentUser!.unitJoinCode,
          activeDeploymentId: _currentUser!.activeDeploymentId,
          activeDeploymentName: _currentUser!.activeDeploymentName,
          competencePoints: mergedTotal,
        );
        await _saveLocalProfile(_currentUser!.toMap());
      }
      return mergedTotal;
    } catch (_) {
      // Remain queued offline; will retry next sync/loadProfile.
      return null;
    }
  }

  Future<void> updatePersonalDetails({
    required String name,
    String? phoneNumber,
    String? platoon,
  }) async {
    final user = _currentUser;
    if (user == null) return;

    final cleanName = name.trim();
    final cleanPhone = (phoneNumber != null && phoneNumber.trim().isNotEmpty) ? phoneNumber.trim() : null;
    final cleanPlatoon = (platoon != null && platoon.trim().isNotEmpty) ? platoon.trim() : null;

    try {
      await _supabase.from('users').update({
        'name': cleanName,
        'phone_number': cleanPhone,
        'platoon': cleanPlatoon,
      }).eq('id', user.id);
    } on supa.PostgrestException catch (_) {
      await _supabase.from('users').update({
        'name': cleanName,
      }).eq('id', user.id);
    }

    _currentUser = User(
      id: user.id,
      name: cleanName,
      role: user.role,
      phoneNumber: cleanPhone,
      platoon: cleanPlatoon,
      unitId: user.unitId,
      unitName: user.unitName,
      unitJoinCode: user.unitJoinCode,
      activeDeploymentId: user.activeDeploymentId,
      activeDeploymentName: user.activeDeploymentName,
      competencePoints: user.competencePoints,
    );
    await _saveLocalProfile(_currentUser!.toMap());
  }

  supa.SupabaseClient get _supabase => supa.Supabase.instance.client;

  bool get isAuthenticated {
    try {
      if (_supabase.auth.currentUser != null) return true;
    } catch (_) {}
    return _currentUser != null;
  }

  /// Loads the locally cached user profile in 0ms if available so SplashScreen
  /// never blocks when cellular signal or VPN is slow or congested.
  Future<User?> loadCachedProfileInstant() async {
    if (_currentUser != null) return _currentUser;
    supa.User? supaUser;
    try {
      supaUser = _supabase.auth.currentUser;
    } catch (_) {}

    if (supaUser != null) {
      final cached = await _loadLocalProfile(supaUser.id);
      if (cached != null) {
        _currentUser = cached;
        return _currentUser;
      }
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final lastRaw = prefs.getString('last_active_user_profile');
      if (lastRaw != null && lastRaw.isNotEmpty) {
        final lastUser = User.fromMap(jsonDecode(lastRaw));
        if (supaUser == null || lastUser.id == supaUser.id) {
          _currentUser = lastUser;
          return _currentUser;
        }
      }
    } catch (_) {}

    return _currentUser;
  }

  /// Fetch user profile from the `users` table based on Auth ID
  Future<void> loadProfile() async {
    final supaUser = _supabase.auth.currentUser;
    if (supaUser == null) {
      _currentUser = null;
      _previewMedicProfile = null;
      previewAsCombatMedicNotifier.value = false;
      previewRevisionNotifier.value++;
      return;
    }

    // Seed from local cache immediately so currentUser is never null while network is slow
    _currentUser ??= await _loadLocalProfile(supaUser.id);

    try {
      Map<String, dynamic>? data;
      try {
        data = await _supabase
            .from('users')
            .select('id, name, role, phone_number, platoon, unit_id, active_deployment_id, competence_points, units(name, join_code), deployments(name)')
            .eq('id', supaUser.id)
            .maybeSingle()
            .timeout(const Duration(seconds: 4));
      } on supa.PostgrestException catch (_) {
        data = await _supabase
            .from('users')
            .select('id, name, role, unit_id, active_deployment_id, competence_points, units(name, join_code), deployments(name)')
            .eq('id', supaUser.id)
            .maybeSingle()
            .timeout(const Duration(seconds: 4));
      }

      if (data == null) {
        final fallback = await _loadLocalProfile(supaUser.id) ??
            User(
              id: supaUser.id,
              name: supaUser.email?.split('@').first ?? 'חופ"ל',
              role: 'COMBAT_MEDIC',
            );
        _currentUser = fallback;
        try {
          await _supabase.from('users').upsert({
            'id': fallback.id,
            'name': fallback.name,
            'role': fallback.role,
            'unit_id': fallback.unitId,
            'active_deployment_id': fallback.activeDeploymentId,
          });
        } catch (_) {}
        return;
      }

      final localCached = await _loadLocalProfile(supaUser.id);
      final map = Map<String, dynamic>.from(data);
      map['phone_number'] ??= localCached?.phoneNumber;
      map['platoon'] ??= localCached?.platoon;
      if (map['units'] != null) {
        map['unit_name'] = map['units']['name'];
        map['unit_join_code'] = map['units']['join_code'];
      }
      if (map['deployments'] != null) {
        map['active_deployment_name'] = map['deployments']['name'];
      }
      _currentUser = User.fromMap(map);

      final flushedPoints = await _flushPendingCompetencePointsForUser(supaUser.id);
      if (flushedPoints != null) {
        map['competence_points'] = flushedPoints;
      }

      // Self-heal if a unit founder's role was previously overwritten to COMBAT_MEDIC
      // leaving the unit without any COMPANY_MEDIC.
      if (_currentUser != null &&
          _currentUser!.unitId != null &&
          _currentUser!.role != 'COMPANY_MEDIC') {
        try {
          final existingChiefs = await _supabase
              .from('users')
              .select('id')
              .eq('unit_id', _currentUser!.unitId!)
              .eq('role', 'COMPANY_MEDIC')
              .limit(1);
          if ((existingChiefs as List).isEmpty) {
            await _supabase
                .from('users')
                .update({'role': 'COMPANY_MEDIC'})
                .eq('id', _currentUser!.id);
            map['role'] = 'COMPANY_MEDIC';
            _currentUser = User.fromMap(map);
          }
        } catch (_) {}
      }

      if (!isActualCompanyMedic) {
        _previewMedicProfile = null;
        previewAsCombatMedicNotifier.value = false;
      }
      await _saveLocalProfile(map);
    } catch (e) {
      debugPrint('AuthService.loadProfile error: $e');
      _currentUser = await _loadLocalProfile(supaUser.id) ?? User(id: supaUser.id, name: 'משתמש חדש', role: 'COMBAT_MEDIC');
    }
  }

  Future<void> _saveLocalProfile(Map<String, dynamic> profileMap) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(profileMap);
    await prefs.setString('user_profile_${profileMap['id']}', encoded);
    await prefs.setString('last_active_user_profile', encoded);
  }

  Future<User?> _loadLocalProfile(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getString('user_profile_$userId');
    if (data != null) {
      try {
        return User.fromMap(jsonDecode(data));
      } catch (e) {
        return null;
      }
    }
    return null;
  }

  /// Translates technical Supabase / network exceptions into clean, user-friendly Hebrew.
  static String localizeAuthError(Object error) {
    String code = '';
    String message = '';
    String? statusCode;

    if (error is supa.AuthException) {
      code = (error.code ?? '').toLowerCase();
      message = error.message.toLowerCase();
      statusCode = error.statusCode;
    } else {
      message = error.toString().toLowerCase();
    }

    if (code == 'user_already_exists' ||
        code == 'email_exists' ||
        message.contains('user already registered') ||
        message.contains('already registered') ||
        message.contains('already been registered') ||
        message.contains('user_already_exists')) {
      return 'משתמש עם כתובת אימייל זו כבר קיים במערכת. עבור להתחברות או אפס סיסמה.';
    }

    if (code == 'invalid_credentials' ||
        message.contains('invalid login credentials') ||
        message.contains('invalid_credentials')) {
      return 'האימייל או הסיסמה שגויים. בדוק את הפרטים ונסה שוב.';
    }

    if (code == 'email_not_confirmed' ||
        message.contains('email not confirmed')) {
      return 'כתובת האימייל טרם אומתה. בדוק את תיבת הדואר שלך (כולל ספאם).';
    }

    if (code == 'weak_password' ||
        message.contains('password should be at least') ||
        message.contains('weak_password')) {
      return 'הסיסמה קצרה או חלשה מדי – יש לבחור סיסמה בת 6 תווים לפחות.';
    }

    if (code == 'same_password' ||
        message.contains('different from the old password') ||
        message.contains('same_password')) {
      return 'הסיסמה החדשה חייבת להיות שונה מהסיסמה הנוכחית.';
    }

    if (code == 'validation_failed' ||
        code == 'invalid_email' ||
        message.contains('unable to validate email') ||
        message.contains('invalid format') ||
        message.contains('validate email address')) {
      return 'כתובת האימייל שהוזנה אינה תקינה.';
    }

    if (statusCode == '429' ||
        code.contains('rate_limit') ||
        message.contains('rate limit') ||
        message.contains('only request this after') ||
        message.contains('too many requests')) {
      return 'נשלחו יותר מדי בקשות בזמן קצר. אנא המתן כדקה ונסה שוב.';
    }

    if (code == 'otp_expired' ||
        code == 'flow_state_expired' ||
        message.contains('invalid or has expired') ||
        message.contains('token has expired')) {
      return 'פג תוקף הקישור לאיפוס הסיסמה. בקש קישור חדש במסך ההתחברות.';
    }

    if (code == 'user_not_found' || message.contains('user not found')) {
      return 'לא נמצא משתמש עם כתובת אימייל זו.';
    }

    if (message.contains('socketexception') ||
        message.contains('failed host lookup') ||
        message.contains('failed to fetch') ||
        message.contains('clientexception') ||
        message.contains('xmlhttprequest') ||
        message.contains('network')) {
      return 'אין חיבור לאינטרנט. בדוק את הקליטה ונסה שוב.';
    }

    debugPrint('Unhandled Auth Error: $error');
    return 'אירעה שגיאה בתקשורת מול השרת. אנא נסה שוב בעוד רגע.';
  }

  String _resolvePasswordResetRedirectUrl() {
    if (kIsWeb) {
      final host = Uri.base.host;
      final isLocal = host == 'localhost' || host == '127.0.0.1';
      if (!isLocal && Uri.base.origin.startsWith('http')) {
        return '${Uri.base.origin}${Uri.base.path}';
      }
    }
    return defaultWebRedirectUrl;
  }

  Future<String?> login(String email, String password) async {
    try {
      await _supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );
      await loadProfile();
      return null;
    } catch (e) {
      return localizeAuthError(e);
    }
  }

  Future<String?> register(String email, String password, String name) async {
    try {
      final response = await _supabase.auth.signUp(
        email: email,
        password: password,
      );

      if (response.user != null &&
          response.user!.identities != null &&
          response.user!.identities!.isEmpty) {
        return 'משתמש עם כתובת אימייל זו כבר קיים במערכת. עבור להתחברות או אפס סיסמה.';
      }

      if (response.user != null) {
        try {
          await _supabase.from('users').insert({
            'id': response.user!.id,
            'name': name,
            'role': 'COMBAT_MEDIC',
            'unit_id': null,
          });
        } catch (dbError) {
          debugPrint('DB Insert error (probably RLS or Email Confirmation): $dbError');
          _currentUser = User(id: response.user!.id, name: name, role: 'COMBAT_MEDIC');
        }
        await loadProfile();

        if (_currentUser?.name == 'משתמש חדש' && name.isNotEmpty) {
          _currentUser = User(id: response.user!.id, name: name, role: 'COMBAT_MEDIC');
          await _saveLocalProfile(_currentUser!.toMap());
        }

        return null;
      }
      return 'לא ניתן היה להשלים את ההרשמה כרגע. נסה שוב.';
    } catch (e) {
      return localizeAuthError(e);
    }
  }

  Future<void> logout() async {
    isPasswordRecovery = false;
    _previewMedicProfile = null;
    previewAsCombatMedicNotifier.value = false;
    previewRevisionNotifier.value++;
    try {
      await _supabase.auth.signOut().timeout(const Duration(seconds: 2));
    } catch (_) {}
    _currentUser = null;

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('saved_password');
    await prefs.remove('last_active_user_profile');

    final db = await DatabaseService().database;
    await db.clear();
  }

  Future<String?> resetPassword(String email) async {
    try {
      await _supabase.auth.resetPasswordForEmail(
        email,
        redirectTo: _resolvePasswordResetRedirectUrl(),
      );
      return null;
    } catch (e) {
      return localizeAuthError(e);
    }
  }

  void updateUnitAndDeploymentNames({String? unitName, String? deploymentName}) {
    if (_currentUser != null) {
      _currentUser = User(
        id: _currentUser!.id,
        name: _currentUser!.name,
        role: _currentUser!.role,
        phoneNumber: _currentUser!.phoneNumber,
        platoon: _currentUser!.platoon,
        unitId: _currentUser!.unitId,
        unitName: unitName ?? _currentUser!.unitName,
        unitJoinCode: _currentUser!.unitJoinCode,
        activeDeploymentId: _currentUser!.activeDeploymentId,
        activeDeploymentName: deploymentName ?? _currentUser!.activeDeploymentName,
        competencePoints: _currentUser!.competencePoints,
      );
      _saveLocalProfile(_currentUser!.toMap());
    }
  }

  Future<void> detachFromCurrentUnit() async {
    final user = _currentUser;
    if (user == null) return;

    _previewMedicProfile = null;
    previewAsCombatMedicNotifier.value = false;
    previewRevisionNotifier.value++;

    await _supabase.from('users').update({
      'unit_id': null,
      'active_deployment_id': null,
    }).eq('id', user.id);

    _currentUser = User(
      id: user.id,
      name: user.name,
      role: user.role,
      phoneNumber: user.phoneNumber,
      platoon: user.platoon,
      unitId: null,
      unitName: null,
      unitJoinCode: null,
      activeDeploymentId: null,
      activeDeploymentName: null,
      competencePoints: user.competencePoints,
    );
    await _saveLocalProfile(_currentUser!.toMap());

    try {
      final db = await DatabaseService().database;
      await db.clear();
    } catch (_) {}
  }

  Future<bool> canUseBiometrics() async {
    if (kIsWeb) {
      return await WebBiometrics.isAvailable();
    }
    final LocalAuthentication auth = LocalAuthentication();
    try {
      return await auth.canCheckBiometrics || await auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  /// Enables biometric lock. Returns `null` on success, or a clear Hebrew error string.
  Future<String?> enableBiometrics() async {
    final prefs = await SharedPreferences.getInstance();
    if (kIsWeb) {
      final result = await WebBiometrics.register(
        userId: _currentUser?.id ?? 'hopal-user',
        userName: _currentUser?.name ?? 'חופ"ל',
      );
      if (result.startsWith('OK:')) {
        final credId = result.substring(3);
        await prefs.setString('webauthn_credential_id', credId);
        await prefs.setBool('use_biometrics', true);
        return null;
      }
      if (result.contains('NotAllowedError')) {
        return 'הסריקה הביומטרית בוטלה או שלא מוגדרת נעילת מסך/טביעת אצבע במכשיר.';
      }
      if (result.contains('SecurityError') || result.contains('UNSUPPORTED')) {
        return 'דפדפן פנימי זה חוסם גישה לחיישן הביומטרי – פתח את הקישור ישירות בדפדפן Chrome / Safari.';
      }
      return 'לא ניתן היה להפעיל זיהוי ביומטרי בדפדפן זה. ודא שהאתר פתוח ב-Chrome או Safari.';
    }

    final verified = await authenticateWithBiometrics();
    if (!verified) {
      return 'האימות הביומטרי לא הושלם. ודא שמוגדרת טביעת אצבע או זיהוי פנים במכשיר.';
    }
    await prefs.setBool('use_biometrics', true);
    return null;
  }

  Future<void> disableBiometrics() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('use_biometrics', false);
    await prefs.remove('saved_password');
  }

  Future<bool> authenticateWithBiometrics() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      final credId = prefs.getString('webauthn_credential_id');
      return await WebBiometrics.authenticate(credId);
    }

    final LocalAuthentication auth = LocalAuthentication();
    try {
      final bool canAuthenticateWithBiometrics = await auth.canCheckBiometrics;
      final bool canAuthenticate = canAuthenticateWithBiometrics || await auth.isDeviceSupported();

      if (!canAuthenticate) {
        return false;
      }

      return await auth.authenticate(
        localizedReason: 'הזדהה על מנת להתחבר למערכת חופ"ל',
      );
    } catch (e) {
      return false;
    }
  }
}
