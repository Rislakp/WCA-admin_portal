import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

const Color _primaryColor = Color(0xFF5F0515);
const Color _accentColor = Color(0xFFBD851E);
const Color _secondaryText = Color(0xFF4B5563);
const Color _goldBadge = Color(0xFFD97706);

class UnaniRankScreen extends StatefulWidget {
  const UnaniRankScreen({super.key});

  @override
  State<UnaniRankScreen> createState() => _UnaniRankScreenState();
}

class _UnaniRankScreenState extends State<UnaniRankScreen> {
  final ScrollController _horizontalScrollController = ScrollController();
  final ScrollController _verticalScrollController = ScrollController();

  String _searchQuery = '';
  String _selectedExamFilter = 'Unani Grand Mock 2026';

  final List<String> _examOptions = [
    'Unani Grand Mock 2026',
    'Unani Tashreeh-ul-Badan Module Test',
    'Unani Moalajat Mock Series 1',
  ];

  // Static Sample Leaderboard Data (UI ONLY)
  final List<Map<String, dynamic>> _rankings = [
    {
      'rank': 1,
      'studentName': 'Dr. Zaid Al-Mansoor',
      'regId': 'UNANI-2026-001',
      'score': 288,
      'totalMarks': 300,
      'percentage': 96.0,
      'timeTaken': '142 mins',
    },
    {
      'rank': 2,
      'studentName': 'Dr. Fatima Zahra',
      'regId': 'UNANI-2026-042',
      'score': 276,
      'totalMarks': 300,
      'percentage': 92.0,
      'timeTaken': '155 mins',
    },
    {
      'rank': 3,
      'studentName': 'Dr. Tariq Ibn Ziyad',
      'regId': 'UNANI-2026-089',
      'score': 264,
      'totalMarks': 300,
      'percentage': 88.0,
      'timeTaken': '160 mins',
    },
    {
      'rank': 4,
      'studentName': 'Dr. Ayesha Siddiqui',
      'regId': 'UNANI-2026-112',
      'score': 252,
      'totalMarks': 300,
      'percentage': 84.0,
      'timeTaken': '168 mins',
    },
    {
      'rank': 5,
      'studentName': 'Dr. Omar Khayyam',
      'regId': 'UNANI-2026-150',
      'score': 240,
      'totalMarks': 300,
      'percentage': 80.0,
      'timeTaken': '172 mins',
    },
  ];

  @override
  void dispose() {
    _horizontalScrollController.dispose();
    _verticalScrollController.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> get _filteredRankings {
    return _rankings.where((item) {
      if (_searchQuery.isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return item['studentName'].toString().toLowerCase().contains(q) ||
          item['regId'].toString().toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final displayRanks = _filteredRankings;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Metric Summary Cards
            _buildMetricCards(theme),
            const SizedBox(height: 24),

            // 2. Search & Exam Selector Header
            _buildHeaderControls(theme),
            const SizedBox(height: 20),

            // 3. Leaderboard Table
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.dividerColor),
                ),
                child: displayRanks.isEmpty
                    ? _buildEmptyState()
                    : Scrollbar(
                        controller: _horizontalScrollController,
                        thumbVisibility: true,
                        trackVisibility: true,
                        scrollbarOrientation: ScrollbarOrientation.bottom,
                        child: SingleChildScrollView(
                          controller: _horizontalScrollController,
                          scrollDirection: Axis.horizontal,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minWidth: 900),
                            child: Scrollbar(
                              controller: _verticalScrollController,
                              thumbVisibility: true,
                              trackVisibility: true,
                              scrollbarOrientation: ScrollbarOrientation.right,
                              child: SingleChildScrollView(
                                controller: _verticalScrollController,
                                scrollDirection: Axis.vertical,
                                child: DataTable(
                                  headingRowColor: WidgetStateProperty.all(
                                    _primaryColor.withValues(alpha: 0.05),
                                  ),
                                  columns: [
                                    _buildColumnHeader('RANK'),
                                    _buildColumnHeader('STUDENT NAME'),
                                    _buildColumnHeader('REGISTRATION ID'),
                                    _buildColumnHeader('SCORE'),
                                    _buildColumnHeader('PERCENTAGE'),
                                    _buildColumnHeader('TIME TAKEN'),
                                  ],
                                  rows: List.generate(displayRanks.length, (index) {
                                    final rankData = displayRanks[index];
                                    final rankNum = rankData['rank'] as int;

                                    return DataRow(
                                      cells: [
                                        DataCell(_buildRankBadge(rankNum)),
                                        DataCell(
                                          Text(
                                            rankData['studentName'],
                                            style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                                          ),
                                        ),
                                        DataCell(Text(rankData['regId'])),
                                        DataCell(
                                          Text(
                                            '${rankData['score']} / ${rankData['totalMarks']}',
                                            style: GoogleFonts.inter(fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                        DataCell(
                                          Text(
                                            '${rankData['percentage']}%',
                                            style: GoogleFonts.inter(
                                              fontWeight: FontWeight.bold,
                                              color: rankNum <= 3 ? _accentColor : _secondaryText,
                                            ),
                                          ),
                                        ),
                                        DataCell(Text(rankData['timeTaken'])),
                                      ],
                                    );
                                  }),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricCards(ThemeData theme) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            _buildMetricTile(theme, 'Top Ranker', 'Dr. Zaid Al-Mansoor', 'Score: 288/300', Icons.emoji_events_rounded, _goldBadge),
            _buildMetricTile(theme, 'Average Score', '244.5 / 300', '81.5% Average', Icons.analytics_outlined, _primaryColor),
            _buildMetricTile(theme, 'Total Candidates', '142 Students', 'Unani Leaderboard', Icons.groups_rounded, _accentColor),
          ],
        );
      },
    );
  }

  Widget _buildMetricTile(ThemeData theme, String title, String value, String subtitle, IconData icon, Color color) {
    return Container(
      width: 280,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: GoogleFonts.inter(fontSize: 12, color: _secondaryText, fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(value, style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(subtitle, style: GoogleFonts.inter(fontSize: 11.5, color: _secondaryText)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  DataColumn _buildColumnHeader(String label) {
    return DataColumn(
      label: Text(
        label,
        style: GoogleFonts.inter(
          fontWeight: FontWeight.bold,
          fontSize: 12,
          color: _primaryColor,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildRankBadge(int rank) {
    if (rank == 1) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF3C7),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _goldBadge),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.workspace_premium_rounded, size: 14, color: _goldBadge),
            const SizedBox(width: 4),
            Text('1st Rank', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: _goldBadge)),
          ],
        ),
      );
    }
    if (rank == 2) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF9CA3AF)),
        ),
        child: Text('2nd Rank', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFF4B5563))),
      );
    }
    if (rank == 3) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFFFEDD5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFD97706)),
        ),
        child: Text('3rd Rank', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFFB45309))),
      );
    }

    return Text('#$rank', style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: _secondaryText));
  }

  Widget _buildHeaderControls(ThemeData theme) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            onChanged: (val) => setState(() => _searchQuery = val),
            decoration: InputDecoration(
              hintText: 'Search student name or registration ID...',
              prefixIcon: const Icon(Icons.search_rounded, color: _secondaryText),
              filled: true,
              fillColor: theme.cardColor,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: theme.dividerColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: theme.dividerColor),
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: theme.dividerColor),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selectedExamFilter,
              items: _examOptions.map((e) {
                return DropdownMenuItem(value: e, child: Text(e));
              }).toList(),
              onChanged: (val) {
                if (val != null) setState(() => _selectedExamFilter = val);
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.person_search_rounded, size: 48, color: _secondaryText),
          const SizedBox(height: 12),
          Text(
            'No Unani Rank Records Found',
            style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'Try searching with a different candidate name or registration ID.',
            style: GoogleFonts.inter(fontSize: 13, color: _secondaryText),
          ),
        ],
      ),
    );
  }
}
