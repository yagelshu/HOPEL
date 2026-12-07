import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';
import 'package:chopel_app/theme/app_theme.dart';
import 'package:chopel_app/theme/components/hopal_button.dart';
import 'package:chopel_app/theme/components/hopal_card.dart';
import 'package:chopel_app/theme/components/hopal_feedback.dart';
import 'package:chopel_app/theme/components/hopal_text_field.dart';
import 'package:chopel_app/core/services/csv_export_service.dart';
import 'package:chopel_app/core/services/deployment_summary_service.dart';
import 'package:chopel_app/core/utils/app_error_helper.dart';
import 'package:chopel_app/core/auth/auth_service.dart';
import 'package:chopel_app/features/onboarding/deployment_selection_screen.dart';
import 'package:chopel_app/features/dashboard/providers.dart';
import 'package:chopel_app/models/medical_case.dart';
import 'package:chopel_app/models/soldier.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';

class DeploymentSummaryScreen extends ConsumerStatefulWidget {
  final bool isReadOnly;
  final Map<String, dynamic>? summaryData;
  final String? deploymentId;
  final String? deploymentName;
  final String? startDate;
  final String? endDate;

  const DeploymentSummaryScreen({
    super.key,
    this.isReadOnly = false,
    this.summaryData,
    this.deploymentId,
    this.deploymentName,
    this.startDate,
    this.endDate,
  });

  @override
  ConsumerState<DeploymentSummaryScreen> createState() => _DeploymentSummaryScreenState();
}

class _DeploymentSummaryScreenState extends ConsumerState<DeploymentSummaryScreen> {
  bool _isLoading = true;
  bool _isArchiving = false;
  bool _isExportingCsv = false;
  bool _isSavingLessons = false;
  Map<String, dynamic> _stats = {};
  String _currentDeploymentName = '';
  String _currentDeploymentId = '';
  List<Map<String, dynamic>> _rawCases = [];
  List<Map<String, dynamic>> _rawSoldiers = [];
  final TextEditingController _lessonsController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _currentDeploymentId = widget.deploymentId ?? AuthService().currentUser?.activeDeploymentId ?? '';
    _currentDeploymentName = widget.deploymentName ?? AuthService().currentUser?.activeDeploymentName ?? 'תעסוקה';

    if (widget.isReadOnly && widget.summaryData != null && widget.summaryData!.isNotEmpty) {
      _stats = Map<String, dynamic>.from(widget.summaryData!);
      if (_stats['startDate'] == null && widget.startDate != null) {
        _stats['startDate'] = widget.startDate;
      }
      if (_stats['endDate'] == null && widget.endDate != null) {
        _stats['endDate'] = widget.endDate;
      }
      _lessonsController.text = (_stats['lessonsLearned']?.toString() ?? '').trim();
      _isLoading = false;
    } else {
      _loadDeploymentData();
    }
  }

  @override
  void dispose() {
    _lessonsController.dispose();
    super.dispose();
  }

  Future<void> _loadDeploymentData() async {
    final user = AuthService().currentUser;
    if (user == null || user.unitId == null || _currentDeploymentId.isEmpty) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final sb = Supabase.instance.client;

      final results = await Future.wait<dynamic>([
        sb.from('deployments').select('name, start_date, end_date, summary_data').eq('id', _currentDeploymentId).maybeSingle(),
        sb.from('medical_cases').select().eq('deployment_id', _currentDeploymentId),
        sb.from('soldiers').select().eq('unit_id', user.unitId!),
        sb.from('equipment').select().eq('unit_id', user.unitId!),
      ]);

      final depRes = results[0] as Map<String, dynamic>?;
      final casesRes = List<Map<String, dynamic>>.from(results[1] as List);
      final soldiersRes = List<Map<String, dynamic>>.from(results[2] as List);
      final eqRes = List<Map<String, dynamic>>.from(results[3] as List);

      _rawCases = casesRes;
      _rawSoldiers = soldiersRes;

      if (depRes != null && depRes['name'] != null) {
        _currentDeploymentName = depRes['name'].toString();
      }

      final startDate = DateTime.tryParse(depRes?['start_date']?.toString() ?? widget.startDate ?? '');
      final endDate = DateTime.tryParse(depRes?['end_date']?.toString() ?? widget.endDate ?? '');
      final existingSummary = depRes?['summary_data'] as Map<String, dynamic>?;
      final existingLessons = existingSummary?['lessonsLearned']?.toString() ?? '';

      final computed = DeploymentSummaryService.computeStats(
        cases: casesRes,
        soldiers: soldiersRes,
        equipment: eqRes,
        startDate: startDate,
        endDate: endDate,
        lessonsLearned: existingLessons,
      );

      if (mounted) {
        setState(() {
          _stats = computed;
          _lessonsController.text = existingLessons;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        HopalFeedback.showError(context, AppErrorHelper.toHebrew(e, fallback: 'שגיאה בטעינת נתוני התעסוקה'));
        setState(() => _isLoading = false);
      }
    }
  }

  Map<String, dynamic> _statsWithCurrentLessons() {
    final copy = Map<String, dynamic>.from(_stats);
    copy['lessonsLearned'] = _lessonsController.text.trim();
    return copy;
  }

  Future<void> _shareWhatsAppSummary() async {
    final user = AuthService().currentUser;
    final report = DeploymentSummaryService.buildWhatsAppSummaryReport(
      deploymentName: _currentDeploymentName,
      stats: _statsWithCurrentLessons(),
      unitName: user?.unitName,
    );
    await SharePlus.instance.share(
      ShareParams(
        text: report,
        subject: 'דו"ח סיכום תעסוקה – $_currentDeploymentName',
      ),
    );
  }

  Future<void> _exportDeploymentCasesCsv() async {
    final user = AuthService().currentUser;
    if (user == null || user.unitId == null || _currentDeploymentId.isEmpty) return;

    setState(() => _isExportingCsv = true);
    try {
      List<Map<String, dynamic>> rawCases = _rawCases;
      List<Map<String, dynamic>> rawSoldiers = _rawSoldiers;

      if (rawCases.isEmpty || rawSoldiers.isEmpty) {
        final sb = Supabase.instance.client;
        final res = await Future.wait<dynamic>([
          sb.from('medical_cases').select().eq('deployment_id', _currentDeploymentId),
          sb.from('soldiers').select().eq('unit_id', user.unitId!),
        ]);
        rawCases = List<Map<String, dynamic>>.from(res[0] as List);
        rawSoldiers = List<Map<String, dynamic>>.from(res[1] as List);
        _rawCases = rawCases;
        _rawSoldiers = rawSoldiers;
      }

      if (rawCases.isEmpty) {
        if (mounted) HopalFeedback.showInfo(context, 'אין פניות רפואיות לייצוא בתעסוקה זו.');
        return;
      }

      final cases = rawCases.map((m) => MedicalCase.fromMap(m)).toList();
      final soldiers = rawSoldiers.map((m) => Soldier.fromMap(m)).toList();
      final csv = CsvExportService.generateMedicalCasesCsv(cases, soldiers);

      final safeName = _currentDeploymentName.replaceAll(RegExp(r'[^\w\u0590-\u05FF]+'), '_');
      await CsvExportService.shareCsv(
        csvContent: csv,
        fileName: 'hopel_cases_$safeName.csv',
        title: 'ייצוא פניות רפואיות – $_currentDeploymentName',
      );
    } catch (e) {
      if (mounted) {
        HopalFeedback.showError(context, AppErrorHelper.toHebrew(e, fallback: 'שגיאה בייצוא נתוני התעסוקה'));
      }
    } finally {
      if (mounted) setState(() => _isExportingCsv = false);
    }
  }

  Future<void> _saveArchivedLessons() async {
    if (_currentDeploymentId.isEmpty) return;
    setState(() => _isSavingLessons = true);
    try {
      final updatedStats = _statsWithCurrentLessons();
      await Supabase.instance.client
          .from('deployments')
          .update({'summary_data': updatedStats})
          .eq('id', _currentDeploymentId);

      if (mounted) {
        setState(() {
          _stats = updatedStats;
          _isSavingLessons = false;
        });
        HopalFeedback.showSuccess(context, 'הלקחים נשמרו בהצלחה בארכיון התעסוקה');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSavingLessons = false);
        HopalFeedback.showError(context, AppErrorHelper.toHebrew(e, fallback: 'שגיאה בשמירת הלקחים'));
      }
    }
  }

  Future<void> _confirmAndArchiveDeployment() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.backgroundSecondary,
        title: Row(
          children: [
            Icon(LucideIcons.flag, color: AppTheme.criticalRed, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'אישור סגירת תעסוקה',
                style: TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.bold, fontSize: 18),
              ),
            ),
          ],
        ),
        content: Text(
          'האם לסגור ולארכב את "$_currentDeploymentName"?\n\n'
          '• כל הפניות הרפואיות, החיילים ודו"ח הסיכום יישמרו לצמיתות בארכיון התעסוקות.\n'
          '• הפניות הפתוחות ייסגרו והלו"ז היומי יתאפס לקראת התעסוקה הבאה.',
          style: TextStyle(color: AppTheme.textSecondary, fontSize: 14, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('ביטול', style: TextStyle(color: AppTheme.textSecondary)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.criticalRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('כן, סגור וארכב', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _archiveDeployment();
    }
  }

  Future<void> _archiveDeployment() async {
    setState(() => _isArchiving = true);
    final user = AuthService().currentUser;

    try {
      final sb = Supabase.instance.client;
      final finalStats = _statsWithCurrentLessons();

      // 1. Close all cases in this deployment (never deletes historical records)
      await sb
          .from('medical_cases')
          .update({'status': 'CLOSED'})
          .eq('deployment_id', _currentDeploymentId)
          .not('status', 'eq', 'CLOSED');

      // 2. Clear daily schedule
      await sb.from('daily_schedule').delete().eq('unit_id', user!.unitId!);

      // 3. Archive deployment with rich summary_data + lessons learned
      await sb.from('deployments').update({
        'is_active': false,
        'end_date': DateTime.now().toIso8601String(),
        'summary_data': finalStats,
      }).eq('id', _currentDeploymentId);

      // 4. Detach active deployment from unit users so they are prompted for next deployment
      await sb.from('users').update({'active_deployment_id': null}).eq('unit_id', user.unitId!);

      AuthService().updateCurrentUserDeployment(null, null);
      ref.invalidate(dashboardMetricsProvider);

      if (mounted) {
        HopalFeedback.showSuccess(context, 'התעסוקה אורכבה ונשמרה בארכיון בהצלחה!');
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const DeploymentSelectionScreen()),
          (route) => false,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isArchiving = false);
        HopalFeedback.showError(
          context,
          AppErrorHelper.toHebrew(e, fallback: 'שגיאה בארכוב התעסוקה. בדוק קליטה ונסה שוב.'),
        );
      }
    }
  }

  String _formatDateRangeLabel() {
    final start = DateTime.tryParse(_stats['startDate']?.toString() ?? widget.startDate ?? '');
    final end = DateTime.tryParse(_stats['endDate']?.toString() ?? widget.endDate ?? '');
    if (start == null) return widget.isReadOnly ? 'תעסוקה בארכיון' : 'תעסוקה פעילה';
    final fmt = DateFormat('dd/MM/yy');
    final endText = end != null ? fmt.format(end) : 'היום';
    final days = _stats['durationDays'];
    final daysPart = days != null ? ' • $days ימים' : '';
    return '${fmt.format(start)} – $endText$daysPart';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundPrimary,
      appBar: AppBar(
        backgroundColor: AppTheme.backgroundPrimary,
        elevation: 0,
        centerTitle: true,
        title: Text(
          widget.isReadOnly ? 'ארכיון: $_currentDeploymentName' : 'סיכום תעסוקה: $_currentDeploymentName',
          style: TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.bold, fontSize: 16),
        ),
        leading: IconButton(
          icon: Icon(LucideIcons.arrowRight, color: AppTheme.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (!_isLoading)
            IconButton(
              icon: Icon(LucideIcons.share2, color: AppTheme.primaryGreen),
              tooltip: 'שתף דו"ח סיכום',
              onPressed: _shareWhatsAppSummary,
            ),
        ],
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: AppTheme.primaryGreen))
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(AppTheme.spacing20),
                children: [
                  _buildHeader(),
                  const SizedBox(height: AppTheme.spacing16),
                  _buildExportActionsRow(),
                  const SizedBox(height: AppTheme.spacing24),

                  _buildKpiGrid(),
                  const SizedBox(height: AppTheme.spacing24),

                  _buildCategoriesSection(),
                  const SizedBox(height: AppTheme.spacing24),

                  if (((_stats['platoons'] as List?) ?? const []).isNotEmpty) ...[
                    _buildPlatoonsSection(),
                    const SizedBox(height: AppTheme.spacing24),
                  ],

                  if (((_stats['dispensedItems'] as List?) ?? const []).isNotEmpty) ...[
                    _buildDispensedSection(),
                    const SizedBox(height: AppTheme.spacing24),
                  ],

                  _buildExceptionalCasesSection(),
                  const SizedBox(height: AppTheme.spacing24),

                  _buildLogisticsSection(),
                  const SizedBox(height: AppTheme.spacing24),

                  _buildLessonsLearnedSection(),
                  const SizedBox(height: AppTheme.spacing24),

                  if (!widget.isReadOnly) ...[
                    Divider(color: AppTheme.borderSubtle),
                    const SizedBox(height: AppTheme.spacing16),
                    Container(
                      padding: const EdgeInsets.all(AppTheme.spacing16),
                      decoration: BoxDecoration(
                        color: AppTheme.criticalRed.withValues(alpha: 0.1),
                        borderRadius: AppTheme.radiusMd,
                        border: Border.all(color: AppTheme.criticalRed.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(LucideIcons.alertTriangle, color: AppTheme.criticalRed, size: 20),
                          const SizedBox(width: AppTheme.spacing12),
                          Expanded(
                            child: Text(
                              'סגירת התעסוקה תשמור את כל הפניות, החיילים ודו"ח הסיכום בארכיון התעסוקות לצפייה והפקת לקחים בעתיד, תסגור פניות פתוחות ותאפס את הלו"ז היומי.',
                              style: TextStyle(color: AppTheme.criticalRed, fontSize: 13, height: 1.4),
                            ),
                          ),
                        ],
                      ),
                    ).animate().fadeIn(delay: 350.ms),
                    const SizedBox(height: AppTheme.spacing20),
                    HopalButton(
                      label: 'סגור וארכב תעסוקה',
                      icon: LucideIcons.archive,
                      onPressed: _isArchiving ? null : _confirmAndArchiveDeployment,
                      isLoading: _isArchiving,
                      isExpanded: true,
                      variant: HopalButtonVariant.destructive,
                    ).animate().fadeIn(delay: 400.ms),
                  ],
                  const SizedBox(height: AppTheme.spacing40),
                ],
              ),
            ),
    );
  }

  Widget _buildHeader() {
    final unitName = AuthService().currentUser?.unitName;
    return HopalCard(
      padding: const EdgeInsets.all(AppTheme.spacing16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.primaryGreen.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(
              widget.isReadOnly ? LucideIcons.archive : LucideIcons.clipboardCheck,
              color: AppTheme.primaryGreen,
              size: 28,
            ),
          ),
          const SizedBox(width: AppTheme.spacing16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _currentDeploymentName,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                ),
                if (unitName != null && unitName.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(unitName, style: TextStyle(fontSize: 13, color: AppTheme.militaryOlive, fontWeight: FontWeight.w600)),
                ],
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(LucideIcons.calendar, size: 13, color: AppTheme.textSecondary),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        _formatDateRangeLabel(),
                        style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn().slideY(begin: -0.05);
  }

  Widget _buildExportActionsRow() {
    return Row(
      children: [
        Expanded(
          child: HopalButton(
            label: 'שתף דו"ח (WhatsApp)',
            icon: LucideIcons.messageCircle,
            onPressed: _shareWhatsAppSummary,
          ),
        ),
        const SizedBox(width: AppTheme.spacing8),
        Expanded(
          child: HopalButton(
            label: 'ייצוא לאקסל (CSV)',
            icon: LucideIcons.fileSpreadsheet,
            variant: HopalButtonVariant.secondary,
            isLoading: _isExportingCsv,
            onPressed: _isExportingCsv ? null : _exportDeploymentCasesCsv,
          ),
        ),
      ],
    );
  }

  Widget _buildKpiGrid() {
    final totalCases = (_stats['totalCases'] as num?)?.toInt() ?? 0;
    final uniqueSoldiers = (_stats['uniqueSoldiersTreated'] as num?)?.toInt();
    final matabReferrals = (_stats['matabReferrals'] as num?)?.toInt() ?? 0;
    final exceptionalCount = ((_stats['exceptionalCases'] as List?) ?? const []).length;

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: AppTheme.spacing12,
      crossAxisSpacing: AppTheme.spacing12,
      childAspectRatio: 1.75,
      children: [
        _kpiCard('סה"כ פניות', '$totalCases', LucideIcons.activity, AppTheme.primaryGreen),
        _kpiCard(
          'חיילים שטופלו',
          uniqueSoldiers != null ? '$uniqueSoldiers' : '—',
          LucideIcons.users,
          AppTheme.infoBlue,
        ),
        _kpiCard('הפניות למט"ב', '$matabReferrals', LucideIcons.stethoscope, AppTheme.militaryOlive),
        _kpiCard(
          'דחוף / חירום',
          '$exceptionalCount',
          LucideIcons.alertTriangle,
          exceptionalCount > 0 ? AppTheme.criticalRed : AppTheme.successGreen,
        ),
      ],
    ).animate().fadeIn(delay: 80.ms);
  }

  Widget _kpiCard(String label, String value, IconData icon, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.backgroundSecondary,
        borderRadius: AppTheme.radiusLg,
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 12, fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          Text(
            value,
            style: TextStyle(color: AppTheme.textPrimary, fontSize: 24, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoriesSection() {
    final categories = (_stats['categories'] as List?) ?? const [];
    int total = (_stats['totalCases'] as num?)?.toInt() ?? 1;
    if (total <= 0) total = 1;

    return _buildBarBreakdownSection(
      title: 'פילוח תחלואה גזרתי',
      emptyMessage: 'אין פניות מתועדות בתעסוקה זו',
      items: categories,
      total: total,
      barColor: AppTheme.primaryGreen,
    );
  }

  Widget _buildPlatoonsSection() {
    final platoons = (_stats['platoons'] as List?) ?? const [];
    int total = (_stats['totalCases'] as num?)?.toInt() ?? 1;
    if (total <= 0) total = 1;

    return _buildBarBreakdownSection(
      title: 'פילוח עומס רפואי לפי מחלקות',
      emptyMessage: 'אין פילוח מחלקתי זמין',
      items: platoons,
      total: total,
      barColor: AppTheme.infoBlue,
    );
  }

  Widget _buildBarBreakdownSection({
    required String title,
    required String emptyMessage,
    required List<dynamic> items,
    required int total,
    required Color barColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
        const SizedBox(height: AppTheme.spacing12),
        Container(
          padding: const EdgeInsets.all(AppTheme.spacing16),
          decoration: BoxDecoration(
            color: AppTheme.backgroundSecondary,
            borderRadius: AppTheme.radiusLg,
            border: Border.all(color: AppTheme.borderSubtle),
          ),
          child: Column(
            children: items.isEmpty
                ? [Center(child: Text(emptyMessage, style: TextStyle(color: AppTheme.textSecondary)))]
                : items.map((item) {
                    final count = (item['count'] as num?)?.toInt() ?? 0;
                    final percentage = (count / total).clamp(0.0, 1.0);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppTheme.spacing12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  item['name']?.toString() ?? '',
                                  style: TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.w600, fontSize: 13),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text(
                                '${(percentage * 100).round()}% ($count)',
                                style: TextStyle(color: AppTheme.textSecondary, fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          LinearProgressIndicator(
                            value: percentage,
                            backgroundColor: AppTheme.backgroundTertiary,
                            valueColor: AlwaysStoppedAnimation<Color>(barColor),
                            minHeight: 8,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
          ),
        ),
      ],
    ).animate().fadeIn(delay: 120.ms);
  }

  Widget _buildDispensedSection() {
    final dispensed = (_stats['dispensedItems'] as List?) ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'צריכת תרופות וציוד מתכלה בתעסוקה',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
        ),
        const SizedBox(height: 4),
        Text(
          'מחושב אוטומטית מהניפוקים שתועדו בפניות – עוזר לתכנן הצטיידות לתעסוקה הבאה:',
          style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
        ),
        const SizedBox(height: AppTheme.spacing12),
        Container(
          padding: const EdgeInsets.all(AppTheme.spacing16),
          decoration: BoxDecoration(
            color: AppTheme.backgroundSecondary,
            borderRadius: AppTheme.radiusLg,
            border: Border.all(color: AppTheme.borderSubtle),
          ),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: dispensed.take(12).map((item) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: AppTheme.primaryGreen.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.primaryGreen.withValues(alpha: 0.35)),
                ),
                child: Text(
                  '${item['name']} × ${item['quantity']}',
                  style: TextStyle(color: AppTheme.textPrimary, fontSize: 12, fontWeight: FontWeight.bold),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    ).animate().fadeIn(delay: 160.ms);
  }

  Widget _buildExceptionalCasesSection() {
    final exceptional = (_stats['exceptionalCases'] as List?) ?? const [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('אירועים דחופים וחירום', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: (exceptional.isNotEmpty ? AppTheme.criticalRed : AppTheme.successGreen).withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${exceptional.length}',
                style: TextStyle(
                  color: exceptional.isNotEmpty ? AppTheme.criticalRed : AppTheme.successGreen,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppTheme.spacing12),
        if (exceptional.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppTheme.spacing16),
            decoration: BoxDecoration(
              color: AppTheme.backgroundSecondary,
              borderRadius: AppTheme.radiusLg,
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: Text('לא נרשמו אירועי טראומה או חירום חריגים בתעסוקה זו.', style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
          )
        else
          ...exceptional.map((e) {
            final parsedDate = DateTime.tryParse(e['date']?.toString() ?? '');
            final dateStr = parsedDate != null ? DateFormat('dd/MM/yy').format(parsedDate) : '';
            final soldierName = e['soldierName']?.toString().trim() ?? '';
            final platoon = e['platoon']?.toString().trim() ?? '';
            final severity = e['severity']?.toString() ?? 'דחוף';
            final isCritical = severity == 'חירום' || severity == 'קריטי';

            return Container(
              margin: const EdgeInsets.only(bottom: AppTheme.spacing8),
              padding: const EdgeInsets.all(AppTheme.spacing12),
              decoration: BoxDecoration(
                color: AppTheme.backgroundSecondary,
                border: Border(
                  right: BorderSide(color: isCritical ? AppTheme.criticalRed : AppTheme.warningAmber, width: 4),
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          soldierName.isNotEmpty
                              ? '$soldierName${platoon.isNotEmpty ? ' • $platoon' : ''}'
                              : (e['category']?.toString() ?? 'אירוע חריג'),
                          style: TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.bold, fontSize: 13),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(dateStr, style: TextStyle(color: AppTheme.textSecondary, fontSize: 11)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    e['description']?.toString() ?? 'ללא תיאור',
                    style: TextStyle(color: AppTheme.textSecondary, fontSize: 13, height: 1.35),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            );
          }),
      ],
    ).animate().fadeIn(delay: 200.ms);
  }

  Widget _buildLogisticsSection() {
    final totalEq = (_stats['totalEquipment'] as num?)?.toInt() ?? 0;
    final missingEq = (_stats['missingEquipment'] as num?)?.toInt() ?? 0;
    final missingItems = (_stats['missingItems'] as List?) ?? const [];
    final legacyCriticalMissing = (_stats['criticalMissing'] as List?) ?? const [];

    final readyPercent = totalEq == 0 ? 1.0 : ((totalEq - missingEq) / totalEq).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('כשירות לוגיסטית וחוסרים בסיום', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
        const SizedBox(height: AppTheme.spacing12),
        Container(
          padding: const EdgeInsets.all(AppTheme.spacing16),
          decoration: BoxDecoration(
            color: AppTheme.backgroundSecondary,
            borderRadius: AppTheme.radiusLg,
            border: Border.all(color: AppTheme.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('מוכנות ציוד רפואי (תקן SAP)', style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
                  Text(
                    '${(readyPercent * 100).round()}%',
                    style: TextStyle(
                      color: readyPercent >= 0.85 ? AppTheme.successGreen : AppTheme.warningAmber,
                      fontWeight: FontWeight.bold,
                      fontSize: 20,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppTheme.spacing12),
              if (missingItems.isNotEmpty) ...[
                Text('חוסרים להשלמה מול החוג"ד (${missingItems.length}):', style: TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: missingItems.map((item) {
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppTheme.backgroundTertiary,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppTheme.borderSubtle),
                      ),
                      child: Text(
                        '${item['name']} (חסר ${item['deficit']})',
                        style: TextStyle(color: AppTheme.textPrimary, fontSize: 12),
                      ),
                    );
                  }).toList(),
                ),
              ] else if (legacyCriticalMissing.isNotEmpty) ...[
                Text('חוסרים בולטים:', style: TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: legacyCriticalMissing.map((item) {
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppTheme.backgroundTertiary,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppTheme.borderSubtle),
                      ),
                      child: Text(item.toString(), style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                    );
                  }).toList(),
                ),
              ] else ...[
                Row(
                  children: [
                    Icon(LucideIcons.checkCircle2, color: AppTheme.successGreen, size: 18),
                    const SizedBox(width: 8),
                    Text('כל הציוד התקני מלא – אין חוסרים.', style: TextStyle(color: AppTheme.successGreen, fontWeight: FontWeight.w600, fontSize: 13)),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    ).animate().fadeIn(delay: 240.ms);
  }

  Widget _buildLessonsLearnedSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('לקחים והמלצות לתעסוקה הבאה', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
        const SizedBox(height: 4),
        Text(
          'יישמר בארכיון התעסוקות ויופיע גם בדו"ח הסיכום לוואטסאפ (לדוגמה: ציוד שאזל מהר, דגשים לגזרה, חפיפה למחליף):',
          style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
        ),
        const SizedBox(height: AppTheme.spacing12),
        HopalTextField(
          controller: _lessonsController,
          hint: 'כתוב כאן לקחים ומסקנות מהתעסוקה...',
          maxLines: 4,
        ),
        if (widget.isReadOnly && _currentDeploymentId.isNotEmpty) ...[
          const SizedBox(height: AppTheme.spacing8),
          Align(
            alignment: Alignment.centerLeft,
            child: HopalButton(
              label: 'שמור לקחים בארכיון',
              icon: LucideIcons.save,
              variant: HopalButtonVariant.secondary,
              isLoading: _isSavingLessons,
              onPressed: _isSavingLessons ? null : _saveArchivedLessons,
            ),
          ),
        ],
      ],
    ).animate().fadeIn(delay: 280.ms);
  }
}
