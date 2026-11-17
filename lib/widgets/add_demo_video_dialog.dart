import 'dart:async';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:homeopathy/core/theme/app_colors.dart';
import 'package:homeopathy/services/demo_video_api_service.dart';
import 'package:homeopathy/services/s3_media_upload_service.dart';

class AddDemoVideoDialog extends StatefulWidget {
  final String? courseId;
  final VoidCallback? onSuccess;

  const AddDemoVideoDialog({
    super.key,
    this.courseId,
    this.onSuccess,
  });

  static Future<bool?> show(
    BuildContext context, {
    String? courseId,
    VoidCallback? onSuccess,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AddDemoVideoDialog(
        courseId: courseId,
        onSuccess: onSuccess,
      ),
    );
  }

  @override
  State<AddDemoVideoDialog> createState() => _AddDemoVideoDialogState();
}

class _AddDemoVideoDialogState extends State<AddDemoVideoDialog> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _titleController;
  late TextEditingController _descriptionController;

  PlatformFile? _selectedVideoFile;
  String? _videoFileError;
  bool _isLoading = false;
  bool _isUploading = false;
  double _uploadPercent = 0.0;
  int _bytesUploaded = 0;
  double _uploadSpeedBytesPerSec = 0.0;
  double _etaSeconds = 0.0;
  String? _uploadStatusText;
  String? _uploadErrorMessage;
  CancelToken? _s3CancelToken;
  String? _uploadedVideoUrl;

  static const List<String> _supportedVideoExtensions = [
    'mp4',
    'webm',
    'mov',
    'avi',
    'mkv',
    'flv',
    'wmv',
  ];

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
    _descriptionController = TextEditingController();
  }

  @override
  void dispose() {
    _s3CancelToken?.cancel('Dialog disposed');
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickVideoFile() async {
    if (_isUploading || _isLoading) return;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: _supportedVideoExtensions,
        allowMultiple: false,
        withData: false,
        withReadStream: true,
      );

      if (result != null && result.files.isNotEmpty) {
        final picked = result.files.first;
        String ext = (picked.extension ?? '').trim().toLowerCase();
        if (ext.isEmpty && picked.name.contains('.')) {
          ext = picked.name.split('.').last.trim().toLowerCase();
        }

        if (!_supportedVideoExtensions.contains(ext)) {
          setState(() {
            _selectedVideoFile = null;
            _videoFileError =
                'Unsupported video format: "${picked.name}". Please select a supported format (${_supportedVideoExtensions.join(', ')}).';
          });
          return;
        }

        if (picked.size <= 0) {
          setState(() {
            _selectedVideoFile = null;
            _videoFileError = 'Selected video "${picked.name}" is empty (0 bytes).';
          });
          return;
        }

        setState(() {
          _selectedVideoFile = picked;
          _videoFileError = null;
          _uploadErrorMessage = null;
          _uploadPercent = 0.0;
          _bytesUploaded = 0;
          _uploadedVideoUrl = null;
        });
      }
    } catch (e) {
      debugPrint("Error picking video file: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "Error selecting video file: $e",
              style: GoogleFonts.inter(),
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  String _formatFileSize(int bytes) {
    if (bytes <= 0) return "0 B";
    if (bytes < 1024) return "$bytes B";
    if (bytes < 1024 * 1024) return "${(bytes / 1024).toStringAsFixed(1)} KB";
    if (bytes < 1024 * 1024 * 1024) return "${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB";
    return "${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB";
  }

  void _cancelUpload() {
    if (_s3CancelToken != null && !_s3CancelToken!.isCancelled) {
      _s3CancelToken!.cancel('Upload cancelled by user.');
    }
    setState(() {
      _isUploading = false;
      _isLoading = false;
      _uploadStatusText = 'Upload cancelled';
      _uploadErrorMessage = 'Upload cancelled by user.';
    });
  }

  void _retryUpload() {
    if (_isUploading) return;
    _submitDemoVideo();
  }

  Future<void> _submitDemoVideo() async {
    if (_isUploading) return;

    final isFormValid = _formKey.currentState!.validate();

    if (_selectedVideoFile == null) {
      setState(() {
        _videoFileError = "Please select a video file to upload";
      });
      return;
    } else {
      setState(() {
        _videoFileError = null;
      });
    }

    if (!isFormValid) return;

    if (widget.courseId == null || widget.courseId!.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "Course ID is missing. Cannot create demo video.",
            style: GoogleFonts.inter(),
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    // Step 1: Upload video to direct storage if not already uploaded
    String videoUrl = _uploadedVideoUrl ?? '';
    if (videoUrl.isEmpty) {
      setState(() {
        _isLoading = true;
        _isUploading = true;
        _uploadErrorMessage = null;
        _uploadPercent = 0.0;
        _bytesUploaded = 0;
        _uploadSpeedBytesPerSec = 0.0;
        _etaSeconds = 0.0;
        _uploadStatusText = 'Uploading video...';
      });

      _s3CancelToken = CancelToken();
      final startTime = DateTime.now();

      try {
        final s3Result = await S3MediaUploadService.instance.uploadVideo(
          file: _selectedVideoFile!,
          cancelToken: _s3CancelToken,
          onProgress: (progress) {
            if (mounted) {
              final elapsed =
                  DateTime.now().difference(startTime).inMilliseconds / 1000.0;
              final uploaded = (_selectedVideoFile!.size * progress).round();
              setState(() {
                _uploadPercent = progress * 100;
                _bytesUploaded = uploaded;
                if (elapsed > 0 && uploaded > 0) {
                  final speed = uploaded / elapsed;
                  _uploadSpeedBytesPerSec = speed;
                  final remaining = _selectedVideoFile!.size - uploaded;
                  _etaSeconds = speed > 0 ? (remaining / speed) : 0.0;
                }
              });
            }
          },
        );

        videoUrl = [s3Result['secureUrl'], s3Result['url'], s3Result['s3Key']]
            .map((v) => (v ?? '').toString().trim())
            .firstWhere((v) => v.isNotEmpty, orElse: () => '');
        if (videoUrl.isEmpty) {
          throw Exception('Upload finished but no video link was returned. Please retry.');
        }
        _uploadedVideoUrl = videoUrl;

        if (mounted) {
          setState(() {
            _uploadPercent = 100.0;
            _uploadStatusText = 'Creating demo video record...';
          });
        }
      } catch (e) {
        debugPrint('[AddDemoVideoDialog] Upload error: $e');
        if (mounted) {
          setState(() {
            _isUploading = false;
            _isLoading = false;
            if (_s3CancelToken?.isCancelled == true) {
              _uploadErrorMessage = 'Upload cancelled by user.';
            } else {
              final raw = e.toString().replaceAll('Exception: ', '');
              if (raw.contains('401') || raw.toLowerCase().contains('unauthorized')) {
                _uploadErrorMessage = 'Authorization failed. Please sign in again.';
              } else if (raw.contains('SocketException') ||
                  raw.toLowerCase().contains('network') ||
                  raw.toLowerCase().contains('connection')) {
                _uploadErrorMessage =
                    'Network connection interrupted. Please check your connection and retry.';
              } else if (raw.contains('413')) {
                _uploadErrorMessage = 'File size exceeds storage server limit.';
              } else {
                _uploadErrorMessage = raw;
              }
            }
          });
        }
        return;
      }
    }

    // Step 2: Register demo video record with backend
    try {
      setState(() {
        _isLoading = true;
        _uploadStatusText = 'Finalizing demo video...';
      });

      final res = await DemoVideoApiService().createDemoVideo(
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        videoUrl: videoUrl,
        courseId: widget.courseId!.trim(),
      );

      debugPrint("Demo Video Created Successfully: ${res.id}");

      if (mounted) {
        Navigator.of(context).pop(true);
        widget.onSuccess?.call();

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "Demo Video '${_titleController.text.trim()}' uploaded successfully!",
              style: GoogleFonts.inter(),
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      debugPrint("Error creating demo video: $e");
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isUploading = false;
          _uploadErrorMessage =
              'Failed to create demo video record: ${e.toString().replaceAll('Exception: ', '')}';
        });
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
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width < 580
              ? MediaQuery.of(context).size.width * 0.9
              : 520,
        ),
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
                        Icons.video_call_rounded,
                        color: AppColors.primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        "Add Demo Video",
                        style: GoogleFonts.inter(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, color: textColor.withValues(alpha: 0.6)),
                      onPressed: _isUploading
                          ? null
                          : () => Navigator.of(context).pop(false),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 16),

                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (widget.courseId != null &&
                            widget.courseId!.trim().isNotEmpty) ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primaryLight,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.primaryBorder),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.school_outlined,
                                  size: 18,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Course ID: ${widget.courseId!.trim()}',
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        // 1. Title Input
                        _buildLabel("Video Title *", textColor),
                        TextFormField(
                          controller: _titleController,
                          enabled: !_isUploading,
                          style: GoogleFonts.inter(color: textColor, fontSize: 14),
                          decoration: _buildInputDecoration(
                            "e.g. Introduction to Materia Medica",
                            inputBg,
                            borderColor,
                          ),
                          validator: (val) =>
                              (val == null || val.trim().isEmpty)
                                  ? "Title is required"
                                  : null,
                        ),
                        const SizedBox(height: 16),

                        // 2. Description Input
                        _buildLabel("Description", textColor),
                        TextFormField(
                          controller: _descriptionController,
                          enabled: !_isUploading,
                          maxLines: 3,
                          style: GoogleFonts.inter(color: textColor, fontSize: 14),
                          decoration: _buildInputDecoration(
                            "e.g. A quick look into our premium materia medica course.",
                            inputBg,
                            borderColor,
                          ),
                        ),
                        const SizedBox(height: 16),

                        // 3. Video File Picker Field
                        _buildLabel("Select Video File *", textColor),
                        const SizedBox(height: 4),
                        _buildFilePickerSection(inputBg, borderColor, isDark),
                        if (_videoFileError != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            _videoFileError!,
                            style: GoogleFonts.inter(
                              color: Colors.redAccent,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],

                        // 4. In-flight Upload Progress & Speed Widget
                        if (_isUploading) ...[
                          const SizedBox(height: 16),
                          _buildProgressSection(isDark),
                        ],

                        // 5. Error & Retry Widget
                        if (_uploadErrorMessage != null && !_isUploading) ...[
                          const SizedBox(height: 16),
                          _buildErrorSection(isDark),
                        ],
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 16),

                // Action Buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: _isUploading
                          ? _cancelUpload
                          : () => Navigator.of(context).pop(false),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: borderColor),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        _isUploading ? "Cancel Upload" : "Cancel",
                        style: GoogleFonts.inter(
                          color: _isUploading ? Colors.redAccent : textColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      onPressed: _isUploading ? null : _submitDemoVideo,
                      icon: _isUploading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.cloud_upload_rounded, size: 18),
                      label: Text(
                        _isUploading
                            ? "Uploading..."
                            : (_uploadErrorMessage != null ? "Retry Upload" : "Upload Demo Video"),
                        style: GoogleFonts.inter(fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0F172A),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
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

  Widget _buildProgressSection(bool isDark) {
    final double totalBytes = (_selectedVideoFile?.size ?? 0).toDouble();
    final double speedMb = _uploadSpeedBytesPerSec / (1024 * 1024);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: const Color(0xFF0284C7).withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF0284C7).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.cloud_upload_rounded,
                      size: 13,
                      color: Color(0xFF38BDF8),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'UPLOADING',
                      style: GoogleFonts.inter(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF38BDF8),
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _uploadStatusText ?? 'Uploading video...',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                '${_uploadPercent.toStringAsFixed(0)}%',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF38BDF8),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (_uploadPercent / 100.0).clamp(0.0, 1.0),
              backgroundColor: const Color(0xFF0F172A),
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.primary,
              ),
              minHeight: 6,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${_formatFileSize(_bytesUploaded)} / ${_formatFileSize(totalBytes.round())}',
                style: GoogleFonts.inter(fontSize: 11, color: Colors.white70),
              ),
              if (speedMb > 0)
                Text(
                  '${speedMb.toStringAsFixed(1)} MB/s • ${_etaSeconds.round()}s remaining',
                  style: GoogleFonts.inter(fontSize: 11, color: Colors.white70),
                ),
              TextButton(
                onPressed: _cancelUpload,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  'Cancel',
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: Colors.redAccent,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildErrorSection(bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFDC2626).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: const Color(0xFFDC2626).withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: Color(0xFFF87171),
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _uploadErrorMessage ?? 'Upload failed.',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: const Color(0xFFF87171),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            onPressed: _retryUpload,
            icon: const Icon(Icons.refresh_rounded, size: 14),
            label: const Text('Retry'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: Size.zero,
              textStyle: GoogleFonts.inter(
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilePickerSection(Color inputBg, Color borderColor, bool isDark) {
    if (_selectedVideoFile != null) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF10B981).withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: const Color(0xFF10B981).withValues(alpha: 0.4),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle_rounded,
                color: Color(0xFF059669),
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _selectedVideoFile!.name,
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: isDark ? Colors.white : AppColors.textPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _formatFileSize(_selectedVideoFile!.size),
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: _isUploading ? null : _pickVideoFile,
              icon: const Icon(Icons.swap_horiz_rounded, size: 16),
              label: Text(
                "Change",
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              ),
            ),
            IconButton(
              onPressed: _isUploading
                  ? null
                  : () {
                      setState(() {
                        _selectedVideoFile = null;
                        _uploadedVideoUrl = null;
                        _uploadErrorMessage = null;
                      });
                    },
              icon: const Icon(
                Icons.close_rounded,
                size: 18,
                color: Colors.redAccent,
              ),
              tooltip: "Remove file",
            ),
          ],
        ),
      );
    }

    return InkWell(
      onTap: _isUploading ? null : _pickVideoFile,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        decoration: BoxDecoration(
          color: inputBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: _videoFileError != null ? Colors.redAccent : borderColor,
            width: _videoFileError != null ? 1.5 : 1.0,
          ),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.file_upload_outlined,
                color: AppColors.primary,
                size: 28,
              ),
            ),
            const SizedBox(height: 10),
            RichText(
              textAlign: TextAlign.center,
              text: TextSpan(
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: isDark ? Colors.white : AppColors.textPrimary,
                ),
                children: [
                  const TextSpan(text: "Click to "),
                  TextSpan(
                    text: "browse video file",
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                  const TextSpan(text: " from device"),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              "Supports MP4, WebM, MOV, AVI, MKV (Large files supported)",
              style: GoogleFonts.inter(
                fontSize: 12,
                color: Colors.grey,
              ),
            ),
          ],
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
