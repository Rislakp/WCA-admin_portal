import 'package:flutter/material.dart';
import 'package:homeopathy/models/course_model.dart';
import 'package:homeopathy/services/course_api_service.dart';

class DuplicateCourseDialog extends StatefulWidget {
  const DuplicateCourseDialog({super.key, required this.course});

  final CourseModel course;

  @override
  State<DuplicateCourseDialog> createState() => _DuplicateCourseDialogState();
}

class _DuplicateCourseDialogState extends State<DuplicateCourseDialog> {
  late final TextEditingController _titleController;
  final _batchController = TextEditingController();
  DateTime? _startDate;
  DateTime? _endDate;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: '${widget.course.title} - Copy');
  }

  @override
  void dispose() {
    _titleController.dispose();
    _batchController.dispose();
    super.dispose();
  }

  String _dateLabel(DateTime? date) => date == null
      ? 'Select date (optional)'
      : '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Future<void> _pickDate({required bool start}) async {
    final now = DateTime.now();
    final initial = (start ? _startDate : _endDate) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() {
        if (start) {
          _startDate = picked;
          if (_endDate != null && _endDate!.isBefore(picked)) _endDate = null;
        } else {
          _endDate = picked;
        }
        _error = null;
      });
    }
  }

  Future<void> _submit() async {
    if (_loading) return;
    final title = _titleController.text.trim();
    final batch = _batchController.text.trim();
    if (title.isEmpty || batch.isEmpty) {
      setState(() => _error = 'Enter both a new course name and batch name.');
      return;
    }
    if (_startDate != null && _endDate != null && _endDate!.isBefore(_startDate!)) {
      setState(() => _error = 'End date must not be earlier than start date.');
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      final id = await CourseApiService().cloneAdminCourse(
        sourceCourseId: widget.course.id,
        courseTitle: title,
        batchTag: batch,
        batchStartDate: _startDate,
        batchEndDate: _endDate,
      );
      if (mounted) Navigator.of(context).pop(id);
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.toString().replaceFirst('Exception: ', '').trim();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Duplicate Course'),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: _titleController, enabled: !_loading, decoration: const InputDecoration(labelText: 'New course name', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: _batchController, enabled: !_loading, decoration: const InputDecoration(labelText: 'Batch name', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: OutlinedButton.icon(onPressed: _loading ? null : () => _pickDate(start: true), icon: const Icon(Icons.calendar_today), label: Text('Start: ${_dateLabel(_startDate)}'))),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton.icon(onPressed: _loading ? null : () => _pickDate(start: false), icon: const Icon(Icons.event), label: Text('End: ${_dateLabel(_endDate)}'))),
          ]),
          const SizedBox(height: 16),
          const Text('Will be copied', style: TextStyle(fontWeight: FontWeight.bold)),
          const Text('Course details, modules, lessons, and existing video links.'),
          const SizedBox(height: 8),
          const Text('Will not be copied', style: TextStyle(fontWeight: FontWeight.bold)),
          const Text('Students, progress, marks, attendance, or certificates.'),
          const SizedBox(height: 8),
          const Text('The new course opens as a draft. Edit it, publish it, then assign students.'),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ]),
      ),
    ),
    actions: [
      TextButton(onPressed: _loading ? null : () => Navigator.of(context).pop(), child: const Text('Cancel')),
      FilledButton.icon(onPressed: _loading ? null : _submit, icon: _loading ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.copy), label: Text(_loading ? 'Duplicating…' : 'Confirm')),
    ],
  );
}
