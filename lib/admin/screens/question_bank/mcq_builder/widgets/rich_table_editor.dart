import 'package:flutter/material.dart';

class RichTableEditor extends StatelessWidget {
  final bool enabled;
  final List<String> headers;
  final List<List<String>> rows;
  final ValueChanged<bool> onToggle;
  final VoidCallback onAddColumn;
  final ValueChanged<int> onRemoveColumn;
  final void Function(int colIndex, String value) onHeaderChanged;
  final VoidCallback onAddRow;
  final ValueChanged<int> onRemoveRow;
  final void Function(int rowIndex, int colIndex, String value) onCellChanged;
  final VoidCallback onApplyLabPreset;
  final VoidCallback onApplyVitalsPreset;
  final VoidCallback onClearTable;

  const RichTableEditor({
    super.key,
    required this.enabled,
    required this.headers,
    required this.rows,
    required this.onToggle,
    required this.onAddColumn,
    required this.onRemoveColumn,
    required this.onHeaderChanged,
    required this.onAddRow,
    required this.onRemoveRow,
    required this.onCellChanged,
    required this.onApplyLabPreset,
    required this.onApplyVitalsPreset,
    required this.onClearTable,
  });

  @override
  Widget build(BuildContext context) {
    const Color cardBg = Color(0xFFF8FAFC);
    const Color borderCol = Color(0xFFE2E8F0);
    const Color brandGreen = Color(0xFF08A653);
    const Color labelColor = Color(0xFF475569);

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: enabled ? Colors.white : cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: enabled ? brandGreen.withValues(alpha: 0.5) : borderCol,
          width: enabled ? 1.5 : 1,
        ),
        boxShadow: enabled
            ? [
                BoxShadow(
                  color: brandGreen.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ]
            : [],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Switch Row
          InkWell(
            onTap: () => onToggle(!enabled),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: enabled
                          ? brandGreen.withValues(alpha: 0.1)
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.table_chart_outlined,
                      size: 20,
                      color: enabled ? brandGreen : const Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Data Table Input Builder",
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          enabled
                              ? "Create structured lab values, parameters, or comparison tables"
                              : "Optional: Enable to add a structured data table to this question",
                          style: TextStyle(fontSize: 13, color: labelColor),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: enabled,
                    onChanged: onToggle,
                    activeColor: brandGreen,
                  ),
                ],
              ),
            ),
          ),

          if (enabled) ...[
            const Divider(height: 1, color: borderCol),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Action Tool Bar (Presets + Add Column / Row)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: onAddColumn,
                        icon: const Icon(Icons.view_column_outlined, size: 16),
                        label: const Text(
                          "Add Column",
                          style: TextStyle(fontSize: 12.5),
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: onAddRow,
                        icon: const Icon(Icons.table_rows_outlined, size: 16),
                        label: const Text(
                          "Add Row",
                          style: TextStyle(fontSize: 12.5),
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ActionChip(
                        label: const Text(
                          "Lab Results Preset",
                          style: TextStyle(fontSize: 12),
                        ),
                        avatar: const Icon(Icons.science_outlined, size: 14),
                        onPressed: onApplyLabPreset,
                        backgroundColor: const Color(0xFFF1F5F9),
                        side: BorderSide.none,
                      ),
                      ActionChip(
                        label: const Text(
                          "Vitals Preset",
                          style: TextStyle(fontSize: 12),
                        ),
                        avatar: const Icon(
                          Icons.monitor_heart_outlined,
                          size: 14,
                        ),
                        onPressed: onApplyVitalsPreset,
                        backgroundColor: const Color(0xFFF1F5F9),
                        side: BorderSide.none,
                      ),
                      TextButton.icon(
                        onPressed: onClearTable,
                        icon: const Icon(
                          Icons.delete_outline,
                          size: 16,
                          color: Color(0xFFEF4444),
                        ),
                        label: const Text(
                          "Clear Table",
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFFEF4444),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Table Grid Editor
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Column Headers Row
                          Container(
                            color: const Color(0xFFF1F5F9),
                            child: Row(
                              children: [
                                // Left action cell indicator
                                Container(
                                  width: 40,
                                  height: 44,
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    Icons.tag,
                                    size: 16,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                                ...List.generate(headers.length, (colIdx) {
                                  return Container(
                                    width: 150,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 4,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: TextFormField(
                                            initialValue: headers[colIdx],
                                            key: ValueKey(
                                              "header_${colIdx}_${headers[colIdx]}",
                                            ),
                                            onChanged: (val) =>
                                                onHeaderChanged(colIdx, val),
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF1E293B),
                                            ),
                                            decoration: InputDecoration(
                                              isDense: true,
                                              contentPadding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 8,
                                                  ),
                                              filled: true,
                                              fillColor: Colors.white,
                                              border: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                                borderSide: const BorderSide(
                                                  color: Color(0xFFCBD5E1),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        if (headers.length > 1)
                                          IconButton(
                                            icon: const Icon(
                                              Icons.close,
                                              size: 14,
                                              color: Color(0xFF94A3B8),
                                            ),
                                            onPressed: () =>
                                                onRemoveColumn(colIdx),
                                            tooltip: "Delete column",
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(
                                              minWidth: 20,
                                              minHeight: 20,
                                            ),
                                          ),
                                      ],
                                    ),
                                  );
                                }),
                              ],
                            ),
                          ),
                          const Divider(height: 1, color: Color(0xFFCBD5E1)),

                          // Table Rows
                          ...List.generate(rows.length, (rowIdx) {
                            final rowData = rows[rowIdx];
                            return Container(
                              decoration: const BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: Color(0xFFF1F5F9)),
                                ),
                              ),
                              child: Row(
                                children: [
                                  // Row Delete Action Button
                                  Container(
                                    width: 40,
                                    height: 40,
                                    alignment: Alignment.center,
                                    child: IconButton(
                                      icon: const Icon(
                                        Icons.remove_circle_outline,
                                        size: 16,
                                        color: Color(0xFFEF4444),
                                      ),
                                      onPressed: () => onRemoveRow(rowIdx),
                                      tooltip: "Delete row ${rowIdx + 1}",
                                      padding: EdgeInsets.zero,
                                    ),
                                  ),
                                  // Cells
                                  ...List.generate(headers.length, (colIdx) {
                                    final cellVal = (colIdx < rowData.length)
                                        ? rowData[colIdx]
                                        : "";
                                    return Container(
                                      width: 150,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 4,
                                      ),
                                      child: TextFormField(
                                        initialValue: cellVal,
                                        key: ValueKey(
                                          "cell_${rowIdx}_${colIdx}_$cellVal",
                                        ),
                                        onChanged: (val) =>
                                            onCellChanged(rowIdx, colIdx, val),
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: Color(0xFF334155),
                                        ),
                                        decoration: InputDecoration(
                                          isDense: true,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 8,
                                              ),
                                          filled: true,
                                          fillColor: const Color(0xFFFAFAFA),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                            borderSide: const BorderSide(
                                              color: Color(0xFFE2E8F0),
                                            ),
                                          ),
                                          focusedBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                            borderSide: const BorderSide(
                                              color: brandGreen,
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
