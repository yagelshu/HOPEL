import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:chopel_app/core/auth/auth_service.dart';
import 'package:chopel_app/core/utils/app_error_helper.dart';
import 'package:chopel_app/features/profile/deployment_summary_screen.dart';
import 'package:chopel_app/theme/app_theme.dart';
import 'package:chopel_app/theme/components/hopal_card.dart';
import 'package:chopel_app/theme/components/hopal_feedback.dart';

/// Displays all archived (and active) deployments for the company so the חופ"ל
/// can inspect historical morbidity breakdowns, equipment consumption, and lessons learned.
class DeploymentArchiveScreen extends StatefulWidget {
  const DeploymentArchiveScreen({super.key});

  @override
  State<DeploymentArchiveScreen> createState() => _DeploymentArchiveScreenState();
}

class _DeploymentArchiveScreenState extends State<DeploymentArchiveScreen> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _deployments = [];

  @override
  void initState() {
    super.initState();
    _loadDeployments();
  }

  Future<void> _loadDeployments() async {
    final user = AuthService().currentUser;
    if (user == null || user.unitId == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    setState(() => _isLoading = true);
    try {
      final res = await Supabase.instance.client
          .from('deployments')
          .select('id, name, start_date, end_date, is_active, summary_data')
          .eq('unit_id', user.unitId!)
          .order('start_date', ascending: false);

      if (mounted) {
        setState(() {
          _deployments = List<Map<String, dynamic>>.from(res as List);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        HopalFeedback.showError(
          context,
          AppErrorHelper.toHebrew(e, fallback: 'לא ניתן לטעון את ארכיון התעסוקות. בדוק חיבור אינטרנט.'),
        );
      }
    }
  }

  String _formatDateRange(String? startIso, String? endIso, bool isActive) {
    final fmt = DateFormat('dd/MM/yy');
    final start = DateTime.tryParse(startIso ?? '');
    final end = DateTime.tryParse(endIso ?? '');
    if (start == null) return isActive ? 'פעילה כעת' : 'תאריך לא מתועד';
    final endStr = isActive ? 'פעילה כעת' : (end != null ? fmt.format(end) : 'נסגרה');
    return '${fmt.format(start)} – $endStr';
  }

  @override
  Widget build(BuildContext context) {
    final activeDeployments = _deployments.where((d) => d['is_active'] == true).toList();
    final archivedDeployments = _deployments.where((d) => d['is_active'] != true).toList();

    return Scaffold(
      backgroundColor: AppTheme.backgroundPrimary,
      appBar: AppBar(
        backgroundColor: AppTheme.backgroundPrimary,
        elevation: 0,
        centerTitle: true,
        title: Text(
          'ארכיון תעסוקות ולקחים',
          style: TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.bold, fontSize: 17),
        ),
        leading: IconButton(
          icon: Icon(LucideIcons.arrowRight, color: AppTheme.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: Icon(LucideIcons.refreshCw, color: AppTheme.textSecondary, size: 19),
            onPressed: _loadDeployments,
            tooltip: 'רענן ארכיון',
          ),
        ],
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: AppTheme.primaryGreen))
          : RefreshIndicator(
              onRefresh: _loadDeployments,
              color: AppTheme.primaryGreen,
              child: ListView(
                padding: const EdgeInsets.all(AppTheme.spacing16),
                children: [
                  if (activeDeployments.isNotEmpty) ...[
                    Text(
                      'תעסוקה פעילה כעת',
                      style: TextStyle(color: AppTheme.textSecondary, fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    ...activeDeployments.map((d) => _buildDeploymentCard(d, isActive: true)),
                    const SizedBox(height: AppTheme.spacing24),
                  ],
                  Text(
                    'תעסוקות קודמות בארכיון (${archivedDeployments.length})',
                    style: TextStyle(color: AppTheme.textSecondary, fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  if (archivedDeployments.isEmpty)
                    HopalCard(
                      padding: const EdgeInsets.all(AppTheme.spacing24),
                      child: Column(
                        children: [
                          Icon(LucideIcons.archive, size: 42, color: AppTheme.textSecondary.withValues(alpha: 0.6)),
                          const SizedBox(height: AppTheme.spacing12),
                          Text(
                            'עדיין אין תעסוקות בארכיון',
                            style: TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'בסיום התעסוקה, לאחר לחיצה על "סיום תעסוקה מבצעית", דו"ח הסיכום, הפניות והלקחים שלך יישמרו כאן אוטומטית.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppTheme.textSecondary, fontSize: 13, height: 1.45),
                          ),
                        ],
                      ),
                    )
                  else
                    ...archivedDeployments.map((d) => _buildDeploymentCard(d, isActive: false)),
                  const SizedBox(height: AppTheme.spacing40),
                ],
              ),
            ),
    );
  }

  Widget _buildDeploymentCard(Map<String, dynamic> dep, {required bool isActive}) {
    final name = dep['name']?.toString() ?? 'תעסוקה ללא שם';
    final summary = dep['summary_data'] as Map<String, dynamic>?;
    final totalCases = (summary?['totalCases'] as num?)?.toInt();
    final totalEq = (summary?['totalEquipment'] as num?)?.toInt();
    final missingEq = (summary?['missingEquipment'] as num?)?.toInt();
    final lessons = (summary?['lessonsLearned']?.toString() ?? '').trim();
    final readyPct = (totalEq != null && totalEq > 0 && missingEq != null)
        ? (((totalEq - missingEq) / totalEq) * 100).round()
        : null;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.spacing12),
      child: HopalCard(
        padding: const EdgeInsets.all(AppTheme.spacing16),
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => DeploymentSummaryScreen(
                isReadOnly: !isActive,
                deploymentId: dep['id']?.toString(),
                deploymentName: name,
                summaryData: isActive ? null : summary,
                startDate: dep['start_date']?.toString(),
                endDate: dep['end_date']?.toString(),
              ),
            ),
          );
          if (mounted) _loadDeployments();
        },
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: (isActive ? AppTheme.primaryGreen : AppTheme.infoBlue).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                isActive ? LucideIcons.mapPin : LucideIcons.archive,
                color: isActive ? AppTheme.primaryGreen : AppTheme.infoBlue,
                size: 22,
              ),
            ),
            const SizedBox(width: AppTheme.spacing12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          style: TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.bold, fontSize: 15),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isActive)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryGreen.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'פעילה',
                            style: TextStyle(color: AppTheme.primaryGreen, fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _formatDateRange(dep['start_date']?.toString(), dep['end_date']?.toString(), isActive),
                    style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                  ),
                  if (!isActive && (totalCases != null || readyPct != null || lessons.isNotEmpty)) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (totalCases != null)
                          _miniBadge('$totalCases פניות', AppTheme.primaryGreen),
                        if (readyPct != null)
                          _miniBadge('כשירות ציוד $readyPct%', readyPct >= 85 ? AppTheme.successGreen : AppTheme.warningAmber),
                        if (lessons.isNotEmpty)
                          _miniBadge('כולל לקחים 📝', AppTheme.infoBlue),
                      ],
                    ),
                  ] else if (isActive) ...[
                    const SizedBox(height: 4),
                    Text(
                      'לחץ לתצוגת דו"ח ביניים או סגירת תעסוקה',
                      style: TextStyle(color: AppTheme.primaryGreen, fontSize: 12, fontWeight: FontWeight.w500),
                    ),
                  ],
                ],
              ),
            ),
            Icon(LucideIcons.chevronLeft, color: AppTheme.textSecondary, size: 18),
          ],
        ),
      ),
    );
  }

  Widget _miniBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold),
      ),
    );
  }
}

