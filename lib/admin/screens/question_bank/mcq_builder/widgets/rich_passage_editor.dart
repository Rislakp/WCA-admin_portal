import 'package:flutter/material.dart';

class RichPassageEditor extends StatelessWidget {
  final bool enabled;
  final TextEditingController controller;
  final ValueChanged<bool> onToggle;
  final ValueChanged<String> onChanged;

  const RichPassageEditor({
    super.key,
    required this.enabled,
    required this.controller,
    required this.onToggle,
    required this.onChanged,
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
                      Icons.article_outlined,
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
                          "Reading Comprehension / Passage Block",
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          enabled
                              ? "Add a reference passage, case study, or context box"
                              : "Optional: Enable to add reference text above the question",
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "PASSAGE TEXT",
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF64748B),
                          letterSpacing: 0.5,
                        ),
                      ),
                      if (controller.text.isNotEmpty)
                        TextButton.icon(
                          onPressed: () {
                            controller.clear();
                            onChanged('');
                          },
                          icon: const Icon(
                            Icons.clear,
                            size: 14,
                            color: Color(0xFFEF4444),
                          ),
                          label: const Text(
                            "Clear Passage",
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFFEF4444),
                            ),
                          ),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: controller,
                    onChanged: onChanged,
                    maxLines: 5,
                    minLines: 3,
                    style: const TextStyle(
                      fontSize: 14.5,
                      color: Color(0xFF1E293B),
                      height: 1.5,
                    ),
                    decoration: InputDecoration(
                      hintText:
                          "Enter clinical case vignette, medical story, or reading comprehension passage here...",
                      hintStyle: const TextStyle(
                        color: Color(0xFF94A3B8),
                        fontSize: 14,
                      ),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      contentPadding: const EdgeInsets.all(14),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(
                          color: brandGreen,
                          width: 1.5,
                        ),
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
