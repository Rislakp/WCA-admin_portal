import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:homeopathy/admin/screens/unani/subscriptions/models/unani_subscription_model.dart';
import 'package:homeopathy/admin/screens/unani/subscriptions/provider/unani_subscription_provider.dart';
import 'package:homeopathy/core/theme/app_colors.dart';
import 'package:provider/provider.dart';
import 'package:homeopathy/utils/validators.dart';

class UnaniAddSubscriptionDialog extends StatefulWidget {
  final Function(UnaniSubscriptionModel) onSave;

  const UnaniAddSubscriptionDialog({super.key, required this.onSave});

  @override
  State<UnaniAddSubscriptionDialog> createState() =>
      _UnaniAddSubscriptionDialogState();
}

class _UnaniAddSubscriptionDialogState
    extends State<UnaniAddSubscriptionDialog> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  final _billingSuffixController = TextEditingController(text: '/month');
  final _descriptionController = TextEditingController();
  final _featureInputController = TextEditingController();

  String _selectedFrequency = 'Monthly';
  bool _isPopular = false;
  final bool _isActive = true;
  bool _isSubmitting = false;

  final List<String> _features = [
    'Access to all Materia Medica courses',
    'Live Q&A & case study sessions',
    'Downloadable PDF notes & worksheets',
  ];

  final List<String> _frequencyOptions = [
    'Monthly',
    'Quarterly',
    'Half Yearly',
    'Yearly',
    'Lifetime',
    'Custom',
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _billingSuffixController.dispose();
    _descriptionController.dispose();
    _featureInputController.dispose();
    super.dispose();
  }

  void _onFrequencyChanged(String? newFrequency) {
    if (newFrequency == null) return;
    setState(() {
      _selectedFrequency = newFrequency;
      switch (newFrequency) {
        case 'Monthly':
          _billingSuffixController.text = '/month';
          break;
        case 'Quarterly':
          _billingSuffixController.text = '/quarter';
          break;
        case 'Half Yearly':
          _billingSuffixController.text = '/6-months';
          break;
        case 'Yearly':
          _billingSuffixController.text = '/year';
          break;
        case 'Lifetime':
          _billingSuffixController.text = 'one-time';
          break;
        case 'Custom':
          if (_billingSuffixController.text == '/month') {
            _billingSuffixController.clear();
          }
          break;
      }
    });
  }

  int? _editingFeatureIndex;

  void _startEditingFeature(int index) {
    setState(() {
      _editingFeatureIndex = index;
      _featureInputController.text = _features[index];
    });
  }

  void _addOrUpdateFeature() {
    final text = _featureInputController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      if (_editingFeatureIndex != null &&
          _editingFeatureIndex! < _features.length) {
        _features[_editingFeatureIndex!] = text;
        _editingFeatureIndex = null;
      } else {
        _features.add(text);
      }
      _featureInputController.clear();
    });
  }

  void _removeFeature(int index) {
    setState(() {
      if (_editingFeatureIndex == index) {
        _editingFeatureIndex = null;
        _featureInputController.clear();
      } else if (_editingFeatureIndex != null &&
          _editingFeatureIndex! > index) {
        _editingFeatureIndex = _editingFeatureIndex! - 1;
      }
      _features.removeAt(index);
    });
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    if (_formKey.currentState!.validate()) {
      if (_features.isEmpty) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Please add at least one feature for this plan.',
              style: GoogleFonts.inter(),
            ),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }

      setState(() {
        _isSubmitting = true;
      });

      final provider = context.read<UnaniSubscriptionProvider>();

      final title = _nameController.text.trim();
      final frequency = _selectedFrequency;
      final billingSuffix = _billingSuffixController.text.trim();
      final price = double.tryParse(_priceController.text.trim()) ?? 0.0;
      final description = _descriptionController.text.trim();
      final isMostPopular = _isPopular;
      final status = _isActive ? 'Active' : 'Inactive';

      try {
        final createdPlan = await provider.createPlan(
          title: title,
          frequency: frequency,
          billingSuffix: billingSuffix,
          price: price,
          description: description,
          isMostPopular: isMostPopular,
          status: status,
          features: List.from(_features),
        );

        if (!mounted) return;

        widget.onSave(createdPlan);
        navigator.pop();
      } catch (e) {
        if (mounted) {
          setState(() {
            _isSubmitting = false;
          });
          final errorMsg = e.toString().replaceAll('Exception: ', '');
          messenger.showSnackBar(
            SnackBar(
              content: Text(
                'Failed to create plan: $errorMsg',
                style: GoogleFonts.inter(),
              ),
              backgroundColor: const Color(0xFFEF4444),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Dialog(
      backgroundColor: theme.cardColor,
      surfaceTintColor: Colors.transparent,
      elevation: 12,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: 600,
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // =================================================================
              // HEADER SECTION
              // =================================================================
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF90CAF9).withValues(alpha: 0.15)
                              : AppColors.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.add_card_rounded,
                          color: isDark
                              ? const Color(0xFF90CAF9)
                              : AppColors.primary,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Add New Subscription Plan',
                        style: GoogleFonts.inter(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: isDark
                              ? const Color(0xFF90CAF9)
                              : AppColors.primary,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, size: 20),
                    color:
                        theme.textTheme.bodyMedium?.color?.withValues(
                          alpha: 0.8,
                        ) ??
                        const Color(0xFF64748B),
                    padding: const EdgeInsets.all(6),
                    constraints: const BoxConstraints(),
                    tooltip: 'Close',
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Divider(height: 1, color: theme.dividerColor),
              const SizedBox(height: 20),

              // =================================================================
              // FORM BODY (Scrollable)
              // =================================================================
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Plan Title Field
                      _buildFieldLabel(theme, 'Plan Title'),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _nameController,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: theme.colorScheme.onSurface,
                        ),
                        decoration: _inputDecoration(
                          theme: theme,
                          hint: 'e.g. Quarterly Explorer / Lifetime Scholar',
                          icon: Icons.title_rounded,
                        ),
                        validator: (value) =>
                            Validators.required(value, 'Plan Title'),
                      ),
                      const SizedBox(height: 18),

                      // 2. Frequency & Billing Interval Suffix Row
                      Row(
                        children: [
                          // Frequency Dropdown
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildFieldLabel(theme, 'Frequency / Cycle'),
                                const SizedBox(height: 6),
                                DropdownButtonFormField<String>(
                                  initialValue: _selectedFrequency,
                                  dropdownColor: theme.cardColor,
                                  items: _frequencyOptions.map((freq) {
                                    return DropdownMenuItem(
                                      value: freq,
                                      child: Text(
                                        freq,
                                        style: GoogleFonts.inter(
                                          fontSize: 14,
                                          color: theme.colorScheme.onSurface,
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                  onChanged: _onFrequencyChanged,
                                  decoration: _inputDecoration(
                                    theme: theme,
                                    hint: 'Select frequency',
                                    icon: Icons.repeat_rounded,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 14),

                          // Billing Interval Label / Suffix
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildFieldLabel(theme, 'Billing Suffix'),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: _billingSuffixController,
                                  style: GoogleFonts.inter(
                                    fontSize: 14,
                                    color: theme.colorScheme.onSurface,
                                  ),
                                  decoration: _inputDecoration(
                                    theme: theme,
                                    hint: 'e.g. /month, /year, one-time',
                                    icon: Icons.label_outlined,
                                  ),
                                  validator: (value) => Validators.required(
                                    value,
                                    'Billing Suffix',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // 3. Price Field (with Currency Symbol ₹)
                      _buildFieldLabel(theme, 'Price (₹)'),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _priceController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: theme.colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                        decoration: _inputDecoration(
                          theme: theme,
                          hint: 'e.g. 2999',
                          prefixText: '₹ ',
                          icon: Icons.currency_rupee_rounded,
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter a valid price';
                          }
                          if (double.tryParse(value.trim()) == null) {
                            return 'Price must be a number';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 18),

                      // 4. Description Field
                      _buildFieldLabel(theme, 'Description'),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _descriptionController,
                        maxLines: 2,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: theme.colorScheme.onSurface,
                        ),
                        decoration: _inputDecoration(
                          theme: theme,
                          hint:
                              'Brief summary of target students or course benefits...',
                          icon: Icons.description_outlined,
                        ),
                        validator: (value) =>
                            Validators.required(value, 'Description'),
                      ),
                      const SizedBox(height: 20),

                      // 5. Badge Selection ("Most Popular" Highlight Badge)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: _isPopular
                              ? AppColors.accent.withValues(alpha: 0.08)
                              : (isDark
                                    ? theme.scaffoldBackgroundColor
                                    : const Color(0xFFF8FAFC)),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _isPopular
                                ? AppColors.accent
                                : theme.dividerColor,
                            width: _isPopular ? 1.5 : 1.0,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.star_rounded,
                                  color: _isPopular
                                      ? AppColors.accent
                                      : const Color(0xFF94A3B8),
                                  size: 22,
                                ),
                                const SizedBox(width: 12),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Highlight as "Most Popular"',
                                      style: GoogleFonts.inter(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: theme.colorScheme.onSurface,
                                      ),
                                    ),
                                    Text(
                                      'Displays prominent gold border & badge ribbon',
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        color:
                                            theme.textTheme.bodyMedium?.color
                                                ?.withValues(alpha: 0.7) ??
                                            const Color(0xFF64748B),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            Switch(
                              value: _isPopular,
                              activeTrackColor: AppColors.accent,
                              activeThumbColor: Colors.white,
                              onChanged: (val) {
                                setState(() {
                                  _isPopular = val;
                                });
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // 6. Features List Builder Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildFieldLabel(theme, 'Features List'),
                          Text(
                            '${_features.length} added',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? const Color(0xFF90CAF9)
                                  : AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Feature Input & Add/Update Button Row
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _featureInputController,
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                color: theme.colorScheme.onSurface,
                              ),
                              decoration: _inputDecoration(
                                theme: theme,
                                hint:
                                    'e.g. Access to live webinars & recordings',
                                icon: Icons.check_circle_outline_rounded,
                              ),
                              onFieldSubmitted: (_) => _addOrUpdateFeature(),
                            ),
                          ),
                          const SizedBox(width: 10),
                          ElevatedButton.icon(
                            onPressed: _addOrUpdateFeature,
                            icon: Icon(
                              _editingFeatureIndex != null
                                  ? Icons.check_rounded
                                  : Icons.add_rounded,
                              size: 18,
                              color: Colors.white,
                            ),
                            label: Text(
                              _editingFeatureIndex != null
                                  ? 'Update Feature'
                                  : 'Add Feature',
                              style: GoogleFonts.inter(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: Colors.white,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _editingFeatureIndex != null
                                  ? const Color(0xFF10B981)
                                  : AppColors.primary,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              elevation: 0,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Rendered Features List
                      if (_features.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isDark
                                ? theme.scaffoldBackgroundColor
                                : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: theme.dividerColor),
                          ),
                          child: Column(
                            children: List.generate(_features.length, (index) {
                              final isCurrentlyEditing =
                                  _editingFeatureIndex == index;
                              return Container(
                                margin: EdgeInsets.only(
                                  bottom: index == _features.length - 1 ? 0 : 8,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: isCurrentlyEditing
                                      ? (isDark
                                            ? const Color(
                                                0xFF90CAF9,
                                              ).withValues(alpha: 0.15)
                                            : AppColors.primary.withValues(
                                                alpha: 0.08,
                                              ))
                                      : theme.cardColor,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: isCurrentlyEditing
                                        ? (isDark
                                              ? const Color(0xFF90CAF9)
                                              : AppColors.primary)
                                        : theme.dividerColor,
                                    width: isCurrentlyEditing ? 1.4 : 1.0,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.check_circle_rounded,
                                      color: Color(0xFF10B981),
                                      size: 18,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        _features[index],
                                        style: GoogleFonts.inter(
                                          fontSize: 13.5,
                                          color: theme.colorScheme.onSurface,
                                          fontWeight: isCurrentlyEditing
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () =>
                                          _startEditingFeature(index),
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 18,
                                      ),
                                      color: isDark
                                          ? const Color(0xFF90CAF9)
                                          : AppColors.primary,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                      tooltip: 'Edit feature',
                                    ),
                                    const SizedBox(width: 10),
                                    IconButton(
                                      onPressed: () => _removeFeature(index),
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 18,
                                      ),
                                      color: const Color(0xFFEF4444),
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                      tooltip: 'Remove feature',
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),
              Divider(height: 1, color: theme.dividerColor),
              const SizedBox(height: 16),

              // =================================================================
              // FOOTER ACTIONS
              // =================================================================
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  // Cancel Button
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor:
                          theme.textTheme.bodyMedium?.color ??
                          const Color(0xFF475569),
                      side: BorderSide(color: theme.dividerColor),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      'Cancel',
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Save Plan Button (Solid Primary)
                  ElevatedButton(
                    onPressed: _isSubmitting ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 26,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: const BorderSide(
                          color: AppColors.accent,
                          width: 1,
                        ),
                      ),
                    ),
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            'Save Plan',
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Label Helper
  Widget _buildFieldLabel(ThemeData theme, String label) {
    return Text(
      label,
      style: GoogleFonts.inter(
        fontSize: 13.5,
        fontWeight: FontWeight.bold,
        color: theme.colorScheme.onSurface.withValues(alpha: 0.85),
      ),
    );
  }

  // Input Decoration Helper
  InputDecoration _inputDecoration({
    required ThemeData theme,
    required String hint,
    IconData? icon,
    String? prefixText,
  }) {
    final isDark = theme.brightness == Brightness.dark;
    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.inter(
        fontSize: 13.5,
        color:
            theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.6) ??
            const Color(0xFF94A3B8),
      ),
      prefixText: prefixText,
      prefixStyle: GoogleFonts.inter(
        fontSize: 15,
        fontWeight: FontWeight.bold,
        color: isDark ? const Color(0xFF90CAF9) : AppColors.primary,
      ),
      prefixIcon: icon != null
          ? Icon(
              icon,
              size: 18,
              color: isDark ? const Color(0xFF90CAF9) : AppColors.primary,
            )
          : null,
      filled: true,
      fillColor: isDark
          ? theme.scaffoldBackgroundColor
          : const Color(0xFFF8FAFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: theme.dividerColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: theme.dividerColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(
          color: isDark ? const Color(0xFF90CAF9) : AppColors.primary,
          width: 1.8,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFEF4444)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFEF4444), width: 1.8),
      ),
    );
  }
}
