import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:homeopathy/admin/models/admin_menu_item.dart';
import 'package:homeopathy/admin/theme/admin_colors.dart';

class UnaniPlaceholderScreen extends StatefulWidget {
  final AdminMenuItem menuItem;

  const UnaniPlaceholderScreen({
    super.key,
    required this.menuItem,
  });

  @override
  State<UnaniPlaceholderScreen> createState() => _UnaniPlaceholderScreenState();
}

class _UnaniPlaceholderScreenState extends State<UnaniPlaceholderScreen> {
  String _searchQuery = '';
  String _selectedStatus = 'All';

  List<_MockRecord> _getMockRecords() {
    switch (widget.menuItem) {
      case AdminMenuItem.unaniCourses:
        return const [
          _MockRecord(
            title: 'Kulliyat Umoor-e-Tabiya',
            category: 'Foundations',
            code: 'UNA-101',
            date: '2026-03-01',
            status: 'Active',
            stats: '14 Modules • 48 Lessons',
          ),
          _MockRecord(
            title: 'Tahaffuzi wa Samaji Tibb',
            category: 'Preventive Medicine',
            code: 'UNA-204',
            date: '2026-02-15',
            status: 'Active',
            stats: '10 Modules • 32 Lessons',
          ),
          _MockRecord(
            title: 'Ilmul Advia (Unani Pharmacology)',
            category: 'Pharmacology',
            code: 'UNA-305',
            date: '2026-01-20',
            status: 'Active',
            stats: '18 Modules • 60 Lessons',
          ),
          _MockRecord(
            title: 'Moalajat (Medicine & Therapeutics)',
            category: 'Clinical Medicine',
            code: 'UNA-401',
            date: '2026-02-28',
            status: 'Draft',
            stats: '8 Modules • 24 Lessons',
          ),
        ];

      case AdminMenuItem.unaniLiveRecords:
        return const [
          _MockRecord(
            title: 'Kulliyat Clinical Case Discussion',
            category: 'Live Lecture',
            code: 'REC-901',
            date: '2026-03-10',
            status: 'Recorded',
            stats: '1h 45m • 1080p',
          ),
          _MockRecord(
            title: 'Moalajat Clinical Diagnosis Q&A',
            category: 'Interactive Session',
            code: 'REC-902',
            date: '2026-03-08',
            status: 'Recorded',
            stats: '2h 10m • 1080p',
          ),
          _MockRecord(
            title: 'Ilmul Advia Drug Identification',
            category: 'Practical Demo',
            code: 'REC-903',
            date: '2026-03-05',
            status: 'Recorded',
            stats: '55m • 720p',
          ),
        ];

      case AdminMenuItem.unaniExams:
        return const [
          _MockRecord(
            title: 'AIAPGET Unani Grand Mock Exam 1',
            category: 'Grand Mock',
            code: 'EXAM-601',
            date: '2026-03-15',
            status: 'Scheduled',
            stats: '120 Questions • 120 Mins',
          ),
          _MockRecord(
            title: 'Kulliyat Subject Assessment Test',
            category: 'Subject Test',
            code: 'EXAM-602',
            date: '2026-03-12',
            status: 'Active',
            stats: '60 Questions • 60 Mins',
          ),
          _MockRecord(
            title: 'Ilmul Advia Rapid Fire Quiz',
            category: 'Quiz Series',
            code: 'EXAM-603',
            date: '2026-03-02',
            status: 'Completed',
            stats: '40 Questions • 40 Mins',
          ),
        ];

      case AdminMenuItem.unaniTestHistory:
        return const [
          _MockRecord(
            title: 'AIAPGET Unani Batch Assessment',
            category: 'Full Mock',
            code: 'SUB-401',
            date: '2026-03-09',
            status: 'Evaluated',
            stats: '48 Submissions • Avg 76%',
          ),
          _MockRecord(
            title: 'Weekly Unani Clinical Quiz #4',
            category: 'Weekly Test',
            code: 'SUB-402',
            date: '2026-03-04',
            status: 'Evaluated',
            stats: '62 Submissions • Avg 82%',
          ),
          _MockRecord(
            title: 'Ilmul Advia Mid-Term Evaluation',
            category: 'Mid-Term',
            code: 'SUB-403',
            date: '2026-02-26',
            status: 'Evaluated',
            stats: '55 Submissions • Avg 69%',
          ),
        ];

      default:
        return const [];
    }
  }

  String _getSubtitle() {
    switch (widget.menuItem) {
      case AdminMenuItem.unaniCourses:
        return 'Manage and organize Unani curriculum, syllabi, and modules.';
      case AdminMenuItem.unaniLiveRecords:
        return 'Access and review recorded video lectures and live streaming archives.';
      case AdminMenuItem.unaniExams:
        return 'Configure and schedule mock tests, question banks, and assessments.';
      case AdminMenuItem.unaniTestHistory:
        return 'Review student submissions, attempt history, and scoring metrics.';
      default:
        return 'Unani medical sciences administration module.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = theme.cardColor;
    final borderColor = isDark ? (theme.dividerTheme.color ?? const Color(0xFF282E39)) : AppColors.border;
    final primaryTextColor = isDark ? const Color(0xFFF8FAFC) : AppColors.textPrimary;
    final secondaryTextColor = isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary;
    final mutedTextColor = isDark ? const Color(0xFF64748B) : AppColors.textMuted;

    final allRecords = _getMockRecords();
    final filteredRecords = allRecords.where((record) {
      final matchesSearch = _searchQuery.isEmpty ||
          record.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          record.code.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          record.category.toLowerCase().contains(_searchQuery.toLowerCase());
      final matchesStatus = _selectedStatus == 'All' || record.status == _selectedStatus;
      return matchesSearch && matchesStatus;
    }).toList();

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Banner Notice: UI-Only / Mock View (No live API calls)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E3A5F).withValues(alpha: 0.3) : const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: isDark ? const Color(0xFF2563EB).withValues(alpha: 0.4) : const Color(0xFFBFDBFE)),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded, color: isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB), size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Unani Module (UI Mode): Showing mock data with no backend API integration.',
                      style: GoogleFonts.inter(
                        color: isDark ? const Color(0xFF93C5FD) : const Color(0xFF1E40AF),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Header Section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(widget.menuItem.icon, color: isDark ? const Color(0xFFFB7185) : AppColors.primary, size: 28),
                          const SizedBox(width: 10),
                          Text(
                            'Unani ${widget.menuItem.label}',
                            style: GoogleFonts.inter(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: primaryTextColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _getSubtitle(),
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: secondaryTextColor,
                        ),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Add ${widget.menuItem.label} dialog (UI preview)'),
                        backgroundColor: AppColors.primary,
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                  icon: const Icon(Icons.add, size: 18),
                  label: Text('Add ${widget.menuItem.label}'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDark ? const Color(0xFF90CAF9) : AppColors.primary,
                    foregroundColor: isDark ? Colors.black : Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Stat Cards Row
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    title: 'Total ${widget.menuItem.label}',
                    value: '${allRecords.length}',
                    icon: widget.menuItem.icon,
                    color: const Color(0xFF3B82F6),
                    cardBg: cardBg,
                    borderColor: borderColor,
                    textColor: primaryTextColor,
                    mutedColor: mutedTextColor,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildStatCard(
                    title: 'Active / Published',
                    value: '${allRecords.where((r) => r.status == 'Active' || r.status == 'Recorded' || r.status == 'Evaluated').length}',
                    icon: Icons.check_circle_outline_rounded,
                    color: const Color(0xFF10B981),
                    cardBg: cardBg,
                    borderColor: borderColor,
                    textColor: primaryTextColor,
                    mutedColor: mutedTextColor,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildStatCard(
                    title: 'System Status',
                    value: 'UI Ready',
                    icon: Icons.verified_outlined,
                    color: const Color(0xFF8B5CF6),
                    cardBg: cardBg,
                    borderColor: borderColor,
                    textColor: primaryTextColor,
                    mutedColor: mutedTextColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Filter & Search Controls
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 40,
                      child: TextField(
                        onChanged: (val) => setState(() => _searchQuery = val),
                        style: TextStyle(color: primaryTextColor, fontSize: 14),
                        decoration: InputDecoration(
                          hintText: 'Search by title, code, or category...',
                          hintStyle: GoogleFonts.inter(fontSize: 13, color: mutedTextColor),
                          prefixIcon: Icon(Icons.search, size: 18, color: mutedTextColor),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: borderColor),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: borderColor),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: theme.colorScheme.primary),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: isDark ? theme.scaffoldBackgroundColor : Colors.white,
                      border: Border.all(color: borderColor),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedStatus,
                        dropdownColor: isDark ? theme.scaffoldBackgroundColor : Colors.white,
                        style: TextStyle(color: primaryTextColor, fontSize: 13),
                        icon: Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: secondaryTextColor),
                        items: const [
                          DropdownMenuItem(value: 'All', child: Text('All Statuses')),
                          DropdownMenuItem(value: 'Active', child: Text('Active')),
                          DropdownMenuItem(value: 'Draft', child: Text('Draft')),
                          DropdownMenuItem(value: 'Recorded', child: Text('Recorded')),
                          DropdownMenuItem(value: 'Scheduled', child: Text('Scheduled')),
                          DropdownMenuItem(value: 'Evaluated', child: Text('Evaluated')),
                        ],
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedStatus = val);
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Records Table / Cards
            Container(
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor),
              ),
              child: filteredRecords.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(48.0),
                      child: Center(
                        child: Column(
                          children: [
                            Icon(Icons.inbox_outlined, size: 48, color: mutedTextColor),
                            const SizedBox(height: 12),
                            Text(
                              'No matching Unani records found',
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: primaryTextColor,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Try adjusting your search or status filter.',
                              style: GoogleFonts.inter(fontSize: 13, color: mutedTextColor),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: filteredRecords.length,
                      separatorBuilder: (context, index) => Divider(height: 1, color: borderColor),
                      itemBuilder: (context, index) {
                        final record = filteredRecords[index];
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                          leading: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF1E3A5F) : AppColors.primaryLight,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(widget.menuItem.icon, color: isDark ? const Color(0xFF90CAF9) : AppColors.primary, size: 22),
                          ),
                          title: Text(
                            record.title,
                            style: GoogleFonts.inter(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: primaryTextColor,
                            ),
                          ),
                          subtitle: Text(
                            '${record.code} • ${record.category} • ${record.stats}',
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: mutedTextColor,
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: _getStatusBg(record.status, isDark),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  record.status,
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: _getStatusTextColor(record.status, isDark),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              IconButton(
                                icon: Icon(Icons.more_vert, size: 18, color: mutedTextColor),
                                onPressed: () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Selected: ${record.title} (Mock action)'),
                                      duration: const Duration(seconds: 1),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required Color cardBg,
    required Color borderColor,
    required Color textColor,
    required Color mutedColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.inter(fontSize: 12, color: mutedColor, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.bold, color: textColor),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color _getStatusBg(String status, bool isDark) {
    if (isDark) {
      switch (status) {
        case 'Active':
        case 'Recorded':
        case 'Evaluated':
          return const Color(0xFF064E3B).withValues(alpha: 0.4);
        case 'Scheduled':
          return const Color(0xFF1E3A5F).withValues(alpha: 0.4);
        case 'Draft':
          return const Color(0xFF78350F).withValues(alpha: 0.4);
        default:
          return const Color(0xFF334155);
      }
    }
    switch (status) {
      case 'Active':
      case 'Recorded':
      case 'Evaluated':
        return const Color(0xFFD1FAE5);
      case 'Scheduled':
        return const Color(0xFFDBEAFE);
      case 'Draft':
        return const Color(0xFFFEF3C7);
      default:
        return AppColors.borderLight;
    }
  }

  Color _getStatusTextColor(String status, bool isDark) {
    if (isDark) {
      switch (status) {
        case 'Active':
        case 'Recorded':
        case 'Evaluated':
          return const Color(0xFF34D399);
        case 'Scheduled':
          return const Color(0xFF93C5FD);
        case 'Draft':
          return const Color(0xFFFCD34D);
        default:
          return const Color(0xFF94A3B8);
      }
    }
    switch (status) {
      case 'Active':
      case 'Recorded':
      case 'Evaluated':
        return const Color(0xFF065F46);
      case 'Scheduled':
        return const Color(0xFF1E40AF);
      case 'Draft':
        return const Color(0xFF92400E);
      default:
        return AppColors.textSecondary;
    }
  }
}

class _MockRecord {
  final String title;
  final String category;
  final String code;
  final String date;
  final String status;
  final String stats;

  const _MockRecord({
    required this.title,
    required this.category,
    required this.code,
    required this.date,
    required this.status,
    required this.stats,
  });
}
