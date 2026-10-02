import 'package:flutter/material.dart';

class RichQuestionContentView extends StatelessWidget {
  final String? passage;
  final String questionText;
  final String? imageUrl;
  final String? imageCaption;
  final List<String>? tableHeaders;
  final List<List<String>>? tableRows;

  const RichQuestionContentView({
    super.key,
    this.passage,
    required this.questionText,
    this.imageUrl,
    this.imageCaption,
    this.tableHeaders,
    this.tableRows,
  });

  bool get hasPassage => passage != null && passage!.trim().isNotEmpty;
  bool get hasImage => imageUrl != null && imageUrl!.trim().isNotEmpty;
  bool get hasTable =>
      tableHeaders != null &&
      tableHeaders!.isNotEmpty &&
      tableRows != null &&
      tableRows!.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    const Color textPrimary = Color(0xFF1E293B);
    const Color brandPrimary = Color(0xFF08A653);
    const Color passageBg = Color(0xFFF8FAFC);
    const Color passageBorder = Color(0xFF5F0515);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Reading Comprehension Passage Box
        if (hasPassage) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: passageBg,
              borderRadius: BorderRadius.circular(10),
              border: Border(
                left: BorderSide(color: passageBorder, width: 4),
                top: const BorderSide(color: Color(0xFFE2E8F0)),
                right: const BorderSide(color: Color(0xFFE2E8F0)),
                bottom: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: const [
                    Icon(
                      Icons.menu_book_rounded,
                      size: 16,
                      color: passageBorder,
                    ),
                    SizedBox(width: 6),
                    Text(
                      "PASSAGE / REFERENCE BLOCK",
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: passageBorder,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  passage!.trim(),
                  style: const TextStyle(
                    fontSize: 14.5,
                    color: textPrimary,
                    height: 1.6,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],

        // 2. Main Question Prompt Text
        Text(
          questionText.isEmpty ? "Question text prompt..." : questionText,
          style: const TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.bold,
            color: textPrimary,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 16),

        // 3. Diagram / Image Attachment Preview
        if (hasImage) ...[
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(12),
                  ),
                  child: Image.network(
                    imageUrl!.trim(),
                    fit: BoxFit.contain,
                    height: 220,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        padding: const EdgeInsets.all(32),
                        alignment: Alignment.center,
                        child: Column(
                          children: [
                            const Icon(
                              Icons.image_not_supported_outlined,
                              size: 36,
                              color: Color(0xFF94A3B8),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              "Attached Diagram (${imageUrl!.trim()})",
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                if (imageCaption != null &&
                    imageCaption!.trim().isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: const BoxDecoration(
                      color: Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.vertical(
                        bottom: Radius.circular(12),
                      ),
                    ),
                    child: Text(
                      imageCaption!.trim(),
                      style: const TextStyle(
                        fontSize: 13,
                        fontStyle: FontStyle.italic,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],

        // 4. Data Table Display
        if (hasTable) ...[
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: const BoxDecoration(
                    color: Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(10),
                    ),
                  ),
                  child: Row(
                    children: const [
                      Icon(
                        Icons.table_chart_outlined,
                        size: 16,
                        color: brandPrimary,
                      ),
                      SizedBox(width: 8),
                      Text(
                        "REFERENCE DATA TABLE",
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF334155),
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Table(
                    defaultColumnWidth: const IntrinsicColumnWidth(),
                    border: TableBorder.all(
                      color: const Color(0xFFE2E8F0),
                      width: 1,
                    ),
                    children: [
                      // Header Row
                      TableRow(
                        decoration: const BoxDecoration(
                          color: Color(0xFFF8FAFC),
                        ),
                        children: tableHeaders!.map((h) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            child: Text(
                              h,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      // Data Rows
                      ...tableRows!.asMap().entries.map((entry) {
                        final int index = entry.key;
                        final List<String> rowCells = entry.value;
                        final bool isEven = index % 2 == 0;

                        return TableRow(
                          decoration: BoxDecoration(
                            color: isEven
                                ? Colors.white
                                : const Color(0xFFFAFAFA),
                          ),
                          children: List.generate(tableHeaders!.length, (
                            colIdx,
                          ) {
                            final String text = (colIdx < rowCells.length)
                                ? rowCells[colIdx]
                                : "";
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              child: Text(
                                text,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  color: Color(0xFF334155),
                                ),
                              ),
                            );
                          }),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ],
    );
  }
}
