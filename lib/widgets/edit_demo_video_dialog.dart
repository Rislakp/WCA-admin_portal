import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:homeopathy/core/theme/app_colors.dart';
import 'package:homeopathy/models/demo_video_model.dart';
import 'package:homeopathy/services/demo_video_api_service.dart';

class EditDemoVideoDialog extends StatefulWidget {
  final String demoVideoId;
  final String? courseId;
  final String? initialTitle;
  final String? initialDescription;
  final String? initialVideoUrl;
  final String? initialDuration;
  final String? initialThumbnailUrl;
  final String? initialThumbnail;
  final VoidCallback? onSuccess;

  const EditDemoVideoDialog({
    super.key,
    required this.demoVideoId,
    this.courseId,
    this.initialTitle,
    this.initialDescription,
    this.initialVideoUrl,
    this.initialDuration,
    this.initialThumbnailUrl,
    this.initialThumbnail,
    this.onSuccess,
  });

  static Future<bool?> show(
    BuildContext context, {
    required String demoVideoId,
    String? courseId,
    String? initialTitle,
    String? initialDescription,
    String? initialVideoUrl,
    String? initialDuration,
    String? initialThumbnailUrl,
    String? initialThumbnail,
    VoidCallback? onSuccess,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => EditDemoVideoDialog(
        demoVideoId: demoVideoId,
        courseId: courseId,
        initialTitle: initialTitle,
        initialDescription: initialDescription,
        initialVideoUrl: initialVideoUrl,
        initialDuration: initialDuration,
        initialThumbnailUrl: initialThumbnailUrl,
        initialThumbnail: initialThumbnail,
        onSuccess: onSuccess,
      ),
    );
  }

  @override
  State<EditDemoVideoDialog> createState() => _EditDemoVideoDialogState();
}

class _EditDemoVideoDialogState extends State<EditDemoVideoDialog> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _titleController;
  late TextEditingController _descriptionController;
  late TextEditingController _urlController;
  late TextEditingController _durationController;

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.initialTitle ?? "");
    _descriptionController = TextEditingController(text: widget.initialDescription ?? "");
    _urlController = TextEditingController(text: widget.initialVideoUrl ?? "");
    _durationController = TextEditingController(text: widget.initialDuration ?? "");
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _urlController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  Future<void> _submitDemoVideo() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final newUrl = _urlController.text.trim();
      final urlChanged = (widget.initialVideoUrl ?? '').trim() != newUrl;
      final String? thumbToSend = urlChanged
          ? generateCloudinaryThumbnail(newUrl)
          : (widget.initialThumbnailUrl ?? widget.initialThumbnail);

      final res = await DemoVideoApiService().updateDemoVideo(
        widget.demoVideoId,
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        videoUrl: newUrl,
        thumbnailUrl: thumbToSend,
        duration: _durationController.text.trim(),
        courseId: widget.courseId,
      );

      debugPrint("Demo Video Updated Successfully: ${res.id}");

      if (mounted) {
        final Map<String, dynamic> resultData = {
          'title': _titleController.text.trim(),
          'duration': _durationController.text.trim(),
          'description': _descriptionController.text.trim(),
          'videoUrl': _urlController.text.trim(),
          'id': res.id,
          ...res.toJson(),
        };
        Navigator.of(context).pop(resultData);
        widget.onSuccess?.call();

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "Demo Video '${_titleController.text.trim()}' updated successfully!",
              style: GoogleFonts.inter(),
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      debugPrint("Error updating demo video: $e");
      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "Failed to update demo video: ${e.toString().replaceAll('Exception: ', '')}",
              style: GoogleFonts.inter(),
            ),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dialogBg = isDark ? const Color(0xFF0F172A) : Colors.white;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;
    final inputBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC);
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1);

    return Dialog(
      backgroundColor: dialogBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width < 600 ? MediaQuery.of(context).size.width * 0.9 : 540),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header Title & Close Button
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.edit_rounded,
                        color: AppColors.primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        "Edit Demo Video",
                        style: GoogleFonts.inter(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, color: textColor.withValues(alpha: 0.6)),
                      onPressed: _isLoading ? null : () => Navigator.of(context).pop(false),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const Divider(),
                const SizedBox(height: 14),

                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 1. Title Input
                        _buildLabel("Video Title *", textColor),
                        TextFormField(
                          controller: _titleController,
                          enabled: !_isLoading,
                          style: GoogleFonts.inter(color: textColor, fontSize: 14),
                          decoration: _buildInputDecoration("e.g. Introduction to Materia Medica", inputBg, borderColor),
                          validator: (val) => (val == null || val.trim().isEmpty) ? "Title is required" : null,
                        ),
                        const SizedBox(height: 14),

                        // 2. Description Input
                        _buildLabel("Description", textColor),
                        TextFormField(
                          controller: _descriptionController,
                          enabled: !_isLoading,
                          maxLines: 3,
                          style: GoogleFonts.inter(color: textColor, fontSize: 14),
                          decoration: _buildInputDecoration("e.g. A quick look into our premium materia medica course.", inputBg, borderColor),
                        ),
                        const SizedBox(height: 14),

                        // 3. Video URL Input
                        _buildLabel("Video URL", textColor),
                        TextFormField(
                          controller: _urlController,
                          enabled: !_isLoading,
                          style: GoogleFonts.inter(color: textColor, fontSize: 14),
                          decoration: _buildInputDecoration("e.g. https://vimeo.com/123456789", inputBg, borderColor),
                        ),
                        const SizedBox(height: 14),

                        // 4. Duration Input
                        _buildLabel("Duration *", textColor),
                        TextFormField(
                          controller: _durationController,
                          enabled: !_isLoading,
                          style: GoogleFonts.inter(color: textColor, fontSize: 14),
                          decoration: _buildInputDecoration("e.g. 15:00", inputBg, borderColor),
                          validator: (val) => (val == null || val.trim().isEmpty) ? "Duration is required" : null,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 14),

                // Action Buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: _isLoading ? null : () => Navigator.of(context).pop(false),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: borderColor),
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: Text(
                        "Cancel",
                        style: GoogleFonts.inter(color: textColor, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      onPressed: _isLoading ? null : _submitDemoVideo,
                      icon: _isLoading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.save_outlined, size: 18),
                      label: Text(
                        _isLoading ? "Saving..." : "Update Demo Video",
                        style: GoogleFonts.inter(fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0F172A),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLabel(String text, Color textColor) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6.0),
      child: Text(
        text,
        style: GoogleFonts.inter(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
      ),
    );
  }

  InputDecoration _buildInputDecoration(String hint, Color bg, Color border) {
    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.inter(color: Colors.grey, fontSize: 13),
      filled: true,
      fillColor: bg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
    );
  }
}