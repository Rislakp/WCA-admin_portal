import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:homeopathy/models/unani_review_model.dart';
import 'package:homeopathy/services/unani_review_service.dart';

class UnaniAddEditReviewDialog extends StatefulWidget {
  final UnaniReview? review;
  final UnaniReviewService? serviceOverride;

  const UnaniAddEditReviewDialog({
    super.key,
    this.review,
    this.serviceOverride,
  });

  @override
  State<UnaniAddEditReviewDialog> createState() =>
      _UnaniAddEditReviewDialogState();
}

class _UnaniAddEditReviewDialogState extends State<UnaniAddEditReviewDialog> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _subtitleController;
  late TextEditingController _reviewController;
  late TextEditingController _displayOrderController;

  double _rating = 5.0;
  bool _isActive = true;

  PlatformFile? _pickedFile;
  String? _profileImageUrl;
  bool _isUploadingImage = false;
  String? _uploadError;

  bool get isEditing => widget.review != null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.review?.name ?? '');
    _subtitleController = TextEditingController(
      text: widget.review?.subtitle ?? '',
    );
    _reviewController = TextEditingController(
      text: widget.review?.review ?? '',
    );
    _displayOrderController = TextEditingController(
      text: (widget.review?.displayOrder ?? 0).toString(),
    );
    _rating = widget.review?.rating ?? 5.0;
    _isActive = widget.review?.isActive ?? true;
    _profileImageUrl = widget.review?.profileImage;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _subtitleController.dispose();
    _reviewController.dispose();
    _displayOrderController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    setState(() {
      _uploadError = null;
    });

    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: false,
        withData: true,
      );

      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;
        setState(() {
          _pickedFile = file;
          _uploadError = null;
        });
      }
    } catch (e) {
      setState(() {
        _uploadError = 'Failed to select image: $e';
      });
    }
  }

  void _removeImage() {
    setState(() {
      _pickedFile = null;
      _profileImageUrl = null;
      _uploadError = null;
    });
  }

  Future<String?> _uploadImageIfPicked() async {
    if (_pickedFile == null) return _profileImageUrl;

    setState(() {
      _isUploadingImage = true;
      _uploadError = null;
    });

    try {
      final service = widget.serviceOverride ?? UnaniReviewService();
      final uploadedUrl = await service.uploadProfileImage(_pickedFile!);
      setState(() {
        _profileImageUrl = uploadedUrl;
        _isUploadingImage = false;
      });
      return uploadedUrl;
    } catch (e) {
      setState(() {
        _uploadError = e.toString().replaceFirst('Exception: ', '');
        _isUploadingImage = false;
      });
      return null;
    }
  }

  void _onSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_rating < 1.0 || _rating > 5.0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Rating must be between 1 and 5 stars')),
      );
      return;
    }

    String? imageUrl = _profileImageUrl;
    if (_pickedFile != null) {
      imageUrl = await _uploadImageIfPicked();
      if (_uploadError != null) return;
    }

    final order = int.tryParse(_displayOrderController.text.trim()) ?? 0;

    final reviewData = UnaniReview(
      id: widget.review?.id ?? '',
      name: _nameController.text.trim(),
      subtitle: _subtitleController.text.trim(),
      review: _reviewController.text.trim(),
      rating: _rating,
      profileImage: imageUrl,
      displayOrder: order,
      isActive: _isActive,
      courseId: widget.review?.courseId ?? '',
    );

    if (mounted) {
      Navigator.of(context).pop(reviewData);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: theme.dialogBackgroundColor,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width < 620
              ? MediaQuery.of(context).size.width * 0.9
              : 560,
        ),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Dialog Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isEditing ? 'Edit Review' : 'Add Review',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const Divider(),
                  const SizedBox(height: 16),

                  // Student Name Field
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Student Name *',
                      hintText: 'e.g. Dr. Asif Mohammed',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'Student Name is required';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),

                  // Subtitle / Designation
                  TextFormField(
                    controller: _subtitleController,
                    decoration: const InputDecoration(
                      labelText: 'Subtitle / Designation',
                      hintText: 'e.g. AIAPGET Ranker · Kerala',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Review Text Field
                  TextFormField(
                    controller: _reviewController,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Review Text *',
                      hintText: 'Enter student testimonial experience...',
                      alignLabelWithHint: true,
                      prefixIcon: Icon(Icons.format_quote_outlined),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'Review text is required';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),

                  // Rating Selector
                  Text(
                    'Rating *',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(5, (index) {
                          final starRating = index + 1.0;
                          return IconButton(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            constraints: const BoxConstraints(),
                            icon: Icon(
                              index < _rating
                                  ? Icons.star_rounded
                                  : Icons.star_outline_rounded,
                              color: const Color(0xFFFFB800),
                              size: 30,
                            ),
                            onPressed: () {
                              setState(() {
                                _rating = starRating;
                              });
                            },
                          );
                        }),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '${_rating.toInt()} / 5 Stars',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: theme.textTheme.bodyMedium?.color,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Profile Image Picker
                  Text(
                    'Profile Image (Optional)',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildImagePicker(isDark),
                  if (_uploadError != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      _uploadError!,
                      style: const TextStyle(color: Colors.red, fontSize: 13),
                    ),
                  ],
                  const SizedBox(height: 16),

                  // Display Order & Status Row
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _displayOrderController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Display Order',
                            hintText: '0',
                            prefixIcon: Icon(Icons.format_list_numbered),
                          ),
                          validator: (val) {
                            if (val != null && val.isNotEmpty) {
                              if (int.tryParse(val) == null) {
                                return 'Must be numeric';
                              }
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(
                            children: [
                              Text(
                                'Status: ',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Switch(
                                value: _isActive,
                                onChanged: (val) {
                                  setState(() {
                                    _isActive = val;
                                  });
                                },
                              ),
                              Text(
                                _isActive ? 'Active' : 'Inactive',
                                style: TextStyle(
                                  fontWeight: FontWeight.w500,
                                  color: _isActive ? Colors.green : Colors.red,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Action Buttons
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: _isUploadingImage
                            ? null
                            : () => Navigator.of(context).pop(),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton.icon(
                        onPressed: _isUploadingImage ? null : _onSubmit,
                        icon: _isUploadingImage
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.check_rounded),
                        label: Text(
                          _isUploadingImage
                              ? 'Uploading...'
                              : (isEditing ? 'Save Review' : 'Add Review'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildImagePicker(bool isDark) {
    final hasImage =
        _pickedFile != null ||
        (_profileImageUrl != null && _profileImageUrl!.isNotEmpty);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? Colors.grey[850] : Colors.grey[100],
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          // Preview Widget
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: Colors.grey[300],
              shape: BoxShape.circle,
              image: _pickedFile?.bytes != null
                  ? DecorationImage(
                      image: MemoryImage(_pickedFile!.bytes!),
                      fit: BoxFit.cover,
                    )
                  : (_profileImageUrl != null && _profileImageUrl!.isNotEmpty
                        ? DecorationImage(
                            image: NetworkImage(_profileImageUrl!),
                            fit: BoxFit.cover,
                          )
                        : null),
            ),
            child: !hasImage
                ? const Icon(Icons.person, size: 36, color: Colors.grey)
                : null,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _pickedFile?.name ??
                      (_profileImageUrl != null && _profileImageUrl!.isNotEmpty
                          ? 'Image selected'
                          : 'No image selected'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 13,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: _isUploadingImage ? null : _pickImage,
                      icon: const Icon(Icons.upload_file, size: 16),
                      label: Text(hasImage ? 'Change' : 'Upload S3 Image'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                    if (hasImage) ...[
                      const SizedBox(width: 8),
                      TextButton.icon(
                        onPressed: _isUploadingImage ? null : _removeImage,
                        icon: const Icon(
                          Icons.delete_outline,
                          size: 16,
                          color: Colors.red,
                        ),
                        label: const Text(
                          'Remove',
                          style: TextStyle(color: Colors.red, fontSize: 12),
                        ),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
