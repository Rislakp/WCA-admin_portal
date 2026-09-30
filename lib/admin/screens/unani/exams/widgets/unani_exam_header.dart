import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../provider/unani_exam_provider.dart';

const Color unaniPrimaryColor = Color(0xFF5F0515);
const Color unaniAccentGold = Color(0xFFBD851E);
const Color unaniDarkText = Color(0xFF111827);
const Color unaniSecondaryText = Color(0xFF4B5563);
const Color unaniBorderColor = Color(0xFFE5E7EB);
const Color unaniLightBg = Color(0xFFF9EAEB);

class UnaniExamHeader extends StatelessWidget {
  const UnaniExamHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<UnaniExamProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      color: Theme.of(context).cardColor,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Radio button for "Grand Mock Test" (Unani has Grand Mock Test only)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildRadioOption(
                context,
                label: 'Grand Mock Test',
                value: 'grand_mock',
                groupValue: provider.testType,
                onChanged: (val) {
                  if (val != null) provider.setTestType(val);
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Builder Header
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
                Text(
                  provider.activeExamId != null
                      ? 'Edit Unani Grand Mock Test'
                      : 'Unani Grand Mock Test Builder',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.bold,
                    fontSize: 28,
                    letterSpacing: -0.4,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF5F0515)
                        : unaniPrimaryColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: unaniPrimaryColor.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: unaniAccentGold,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'UNANI',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        provider.activeExamId != null
                            ? 'Editing Existing Test'
                            : 'Unani Grand Mock Test',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? const Color(0xFFFCA5A5)
                              : unaniPrimaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
                if (provider.activeExamId != null) ...[
                  OutlinedButton.icon(
                    onPressed: () => provider.reset(),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Create New Instead'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: unaniPrimaryColor,
                      side: const BorderSide(color: unaniPrimaryColor),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRadioOption(
    BuildContext context, {
    required String label,
    required String value,
    required String groupValue,
    required ValueChanged<String?> onChanged,
  }) {
    final bool isSelected = value == groupValue;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: () => onChanged(value),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected
                      ? unaniPrimaryColor
                      : (isDark
                          ? const Color(0xFF64748B)
                          : const Color(0xFF9CA3AF)),
                  width: 2,
                ),
              ),
              child: isSelected
                  ? Center(
                      child: Container(
                        width: 9,
                        height: 9,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: unaniPrimaryColor,
                        ),
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: isSelected
                    ? Theme.of(context).colorScheme.onSurface
                    : (Theme.of(context).textTheme.bodyMedium?.color
                              ?.withValues(alpha: 0.7) ??
                          unaniSecondaryText),
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
