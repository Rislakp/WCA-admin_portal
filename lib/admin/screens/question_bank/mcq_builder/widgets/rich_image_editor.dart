import 'package:flutter/material.dart';

class RichImageEditor extends StatelessWidget {
  final bool enabled;
  final TextEditingController urlController;
  final TextEditingController captionController;
  final ValueChanged<bool> onToggle;
  final ValueChanged<String> onUrlChanged;
  final ValueChanged<String> onCaptionChanged;

  const RichImageEditor({
    super.key,
    required this.enabled,
    required this.urlController,
    required this.captionController,
    required this.onToggle,
    required this.onUrlChanged,
    required this.onCaptionChanged,
  });

  // Preset sample images for quick testing by admin
  static const Map<String, String> _sampleDiagrams = {
    "ECG Trace":
        "https://images.unsplash.com/photo-1576091160399-112ba8d25d1d?w=800&auto=format&fit=crop&q=60",
    "Heart Anatomy":
        "https://images.unsplash.com/photo-1530026405186-ed1f139313f8?w=800&auto=format&fit=crop&q=60",
    "Lab Chart":
        "https://images.unsplash.com/photo-1551288049-bebda4e38f71?w=800&auto=format&fit=crop&q=60",
  };

  @override
  Widget build(BuildContext context) {
    const Color cardBg = Color(0xFFF8FAFC);
    const Color borderCol = Color(0xFFE2E8F0);
    const Color brandGreen = Color(0xFF08A653);
    const Color labelColor = Color(0xFF475569);

    final String currentUrl = urlController.text.trim();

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
                      Icons.image_outlined,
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
                          "Diagram / Image Attachment",
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          enabled
                              ? "Attach ECG, X-Ray, chart, or anatomical diagram"
                              : "Optional: Enable to add an image or diagram to this question",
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
                  // Image URL Field
                  const Text(
                    "IMAGE URL / PATH",
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF64748B),
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: urlController,
                    onChanged: onUrlChanged,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF1E293B),
                    ),
                    decoration: InputDecoration(
                      hintText:
                          "https://example.com/diagram.jpg or paste image link...",
                      hintStyle: const TextStyle(
                        color: Color(0xFF94A3B8),
                        fontSize: 14,
                      ),
                      prefixIcon: const Icon(
                        Icons.link_rounded,
                        size: 18,
                        color: Color(0xFF64748B),
                      ),
                      suffixIcon: currentUrl.isNotEmpty
                          ? IconButton(
                              icon: const Icon(
                                Icons.clear,
                                size: 18,
                                color: Color(0xFFEF4444),
                              ),
                              onPressed: () {
                                urlController.clear();
                                onUrlChanged('');
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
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

                  const SizedBox(height: 12),
                  // Quick Preset Diagram Buttons
                  Row(
                    children: [
                      const Text(
                        "Sample Presets: ",
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: _sampleDiagrams.entries.map((entry) {
                              return Padding(
                                padding: const EdgeInsets.only(right: 8.0),
                                child: ActionChip(
                                  label: Text(
                                    entry.key,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  avatar: const Icon(
                                    Icons.add_photo_alternate_outlined,
                                    size: 14,
                                  ),
                                  backgroundColor: const Color(0xFFF1F5F9),
                                  side: BorderSide.none,
                                  onPressed: () {
                                    urlController.text = entry.value;
                                    onUrlChanged(entry.value);
                                  },
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),
                  // Caption Field
                  const Text(
                    "IMAGE CAPTION / LEGEND (OPTIONAL)",
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF64748B),
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: captionController,
                    onChanged: onCaptionChanged,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF1E293B),
                    ),
                    decoration: InputDecoration(
                      hintText:
                          "e.g. Figure 1: 12-lead ECG showing ST elevations in II, III, aVF",
                      hintStyle: const TextStyle(
                        color: Color(0xFF94A3B8),
                        fontSize: 14,
                      ),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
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

                  // Image Preview Thumbnail
                  if (currentUrl.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Container(
                      height: 160,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network(
                          currentUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.broken_image_outlined,
                                    size: 36,
                                    color: Color(0xFF94A3B8),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    "Could not load image from URL",
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.red.shade400,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
