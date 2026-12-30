import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:homeopathy/admin/service/unani_exam_service.dart';
import 'package:provider/provider.dart';
import '../provider/unani_exam_provider.dart';
import 'unani_structured_question_widgets.dart';

const Color unaniPrimaryColor = Color(0xFF5F0515);
const Color unaniDangerRed = Color(0xFFEF4444);
const Color unaniSuccessGreen = Color(0xFF10B981);

class UnaniQuestionBuilder extends StatefulWidget {
  final VoidCallback onContinue;

  const UnaniQuestionBuilder({super.key, required this.onContinue});

  @override
  State<UnaniQuestionBuilder> createState() => UnaniQuestionBuilderState();
}

class UnaniQuestionBuilderState extends State<UnaniQuestionBuilder> {
  final List<_UnaniQuestionDraft> _drafts = [];
  final ScrollController _editorScrollController = ScrollController();
  bool _isImporting = false;
  String? _lastLoadedExamId;

  @override
  void initState() {
    super.initState();
    final provider = context.read<UnaniExamProvider>();
    _lastLoadedExamId = provider.activeExamId;
    if (provider.questions.isNotEmpty) {
      _drafts.addAll(provider.questions.map(_UnaniQuestionDraft.fromQuestion));
    } else {
      _drafts.add(_UnaniQuestionDraft());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final provider = context.watch<UnaniExamProvider>();
    if (provider.activeExamId != _lastLoadedExamId) {
      _lastLoadedExamId = provider.activeExamId;
      for (final draft in _drafts) {
        draft.dispose();
      }
      _drafts.clear();
      if (provider.questions.isNotEmpty) {
        _drafts.addAll(
          provider.questions.map(_UnaniQuestionDraft.fromQuestion),
        );
      } else {
        _drafts.add(_UnaniQuestionDraft());
      }
    }
  }

  @override
  void dispose() {
    _editorScrollController.dispose();
    for (final draft in _drafts) {
      draft.dispose();
    }
    super.dispose();
  }

  void _addQuestion() {
    setState(() => _drafts.add(_UnaniQuestionDraft()));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_editorScrollController.hasClients) {
        _editorScrollController.animateTo(
          _editorScrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _removeQuestion(int index) {
    if (_drafts.length == 1) {
      _drafts.first.clear();
      setState(() {});
      return;
    }
    final removed = _drafts.removeAt(index);
    removed.dispose();
    setState(() {});
  }

  Future<void> importFile() async {
    final provider = context.read<UnaniExamProvider>();
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: UnaniExamService.supportedExtractionExtensions,
        withData: true,
      );
      if (result == null || result.files.isEmpty || !mounted) return;
      final picked = result.files.single;
      final sizeBytes = picked.bytes?.length ?? picked.size;
      if (sizeBytes > UnaniExamService.maxUploadBytes) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'File exceeds the 15 MB upload limit. Please compress or split the document.',
            ),
            backgroundColor: unaniDangerRed,
          ),
        );
        return;
      }
      provider.setPdf(picked);
      setState(() => _isImporting = true);
      await provider.extractQuestionsFromPdf();
      if (!mounted) return;

      final extractionError = provider.lastExtractionError;
      if (extractionError != null) {
        // API responded but returned no usable questions — show error, keep drafts.
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(extractionError),
            backgroundColor: unaniDangerRed,
            duration: const Duration(seconds: 5),
          ),
        );
        return;
      }

      for (final draft in _drafts) {
        draft.dispose();
      }
      setState(() {
        _drafts
          ..clear()
          ..addAll(provider.questions.map(_UnaniQuestionDraft.fromQuestion));
      });
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Successfully extracted ${provider.questions.length} Unani question(s)!',
            ),
            backgroundColor: unaniSuccessGreen,
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Import failed: ${error.toString().replaceFirst('Exception: ', '')}',
            ),
            backgroundColor: unaniDangerRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  Future<void> _parseAndContinue() async {
    if (_isImporting) return;
    final provider = context.read<UnaniExamProvider>();
    final parsedQuestions = <UnaniMCQQuestion>[];

    for (var index = 0; index < _drafts.length; index++) {
      final draft = _drafts[index];
      final questionText = draft.questionController.text.trim();
      final options = draft.optionControllers
          .map((controller) => controller.text.trim())
          .toList();

      if (questionText.isEmpty || options.any((option) => option.isEmpty)) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Complete Question ${index + 1} and all of its options.',
            ),
            backgroundColor: unaniDangerRed,
          ),
        );
        return;
      }

      parsedQuestions.add(
        UnaniMCQQuestion(
          id: draft.id,
          questionNumber: draft.questionNumber,
          questionType: draft.questionType,
          question: questionText,
          questionData: draft.questionData.isNotEmpty
              ? Map<String, dynamic>.from(draft.questionData)
              : null,
          passage: draft.passageController.text.trim().isNotEmpty
              ? draft.passageController.text.trim()
              : null,
          tableData: draft.tableData,
          options: options.take(4).toList(),
          correctAnswer: draft.correctAnswer.clamp(0, 3),
          marks: provider.marksPerQuestion,
          explanation: draft.explanationController.text.trim().isNotEmpty
              ? draft.explanationController.text.trim()
              : null,
          imageUrl: draft.imageUrl,
          imageCaption: draft.imageCaptionController.text.trim().isNotEmpty
              ? draft.imageCaptionController.text.trim()
              : null,
          optionImages: draft.optionImages,
          optionLabels: draft.optionLabels,
          optionLabelStyle: draft.optionLabelStyle,
          imageBytes: draft.image?.bytes ?? draft.imageBytes,
          imagePath: kIsWeb ? null : draft.image?.path,
        ),
      );
    }

    if (parsedQuestions.isEmpty) return;
    provider.questions
      ..clear()
      ..addAll(parsedQuestions);
    provider.setQuestionCount(parsedQuestions.length);
    widget.onContinue();
  }

  void _clearAll() {
    for (final draft in _drafts) {
      draft.dispose();
    }
    context.read<UnaniExamProvider>().clearAll();
    setState(() {
      _drafts
        ..clear()
        ..add(_UnaniQuestionDraft());
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = context.watch<UnaniExamProvider>();
    final bool isImporting = _isImporting || provider.isParsing;
    final String progressMsg =
        (provider.extractionProgressMessage ?? '').trim().isNotEmpty
            ? provider.extractionProgressMessage!
            : 'Extracting questions...';

    return Column(
      children: [
        if (isImporting)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
            color: unaniPrimaryColor.withValues(alpha: 0.06),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: unaniPrimaryColor,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        progressMsg,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: unaniPrimaryColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  minHeight: 4,
                  borderRadius: BorderRadius.circular(4),
                  color: unaniPrimaryColor,
                ),
              ],
            ),
          ),
        Expanded(
          child: Stack(
            children: [
              AbsorbPointer(
                absorbing: isImporting,
                child: _buildEditor(context),
              ),
              if (isImporting)
                Positioned.fill(
                  child: Container(
                    color: theme.scaffoldBackgroundColor.withValues(alpha: 0.72),
                    alignment: Alignment.center,
                    child: Card(
                      elevation: 6,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 28,
                          vertical: 22,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CircularProgressIndicator(
                              color: unaniPrimaryColor,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              progressMsg,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: unaniPrimaryColor,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Please wait while questions are extracted...',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          decoration: BoxDecoration(
            color: theme.cardColor,
            border: Border(top: BorderSide(color: theme.dividerColor)),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final clear = OutlinedButton.icon(
                onPressed: isImporting ? null : _clearAll,
                icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                label: const Text('Clear All'),
              );
              final continueButton = ElevatedButton.icon(
                onPressed: isImporting ? null : _parseAndContinue,
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                label: const Text('Continue'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: unaniPrimaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 14,
                  ),
                ),
              );
              if (constraints.maxWidth < 500) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [continueButton, const SizedBox(height: 10), clear],
                );
              }
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [clear, continueButton],
              );
            },
          ),
        ),
      ],
    );
  }

  // Builds only the question cards on screen (a long test has hundreds of text
  // fields). Each card is its own widget, so typing or changing one question
  // never rebuilds the others.
  Widget _buildEditor(BuildContext context) {
    return ListView.builder(
      controller: _editorScrollController,
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
      itemCount: _drafts.length + 1,
      itemBuilder: (context, index) {
        if (index == _drafts.length) {
          return OutlinedButton.icon(
            onPressed: _addQuestion,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add Another Question'),
            style: OutlinedButton.styleFrom(
              foregroundColor: unaniPrimaryColor,
              side: const BorderSide(color: unaniPrimaryColor),
              padding: const EdgeInsets.symmetric(vertical: 13),
            ),
          );
        }
        final draft = _drafts[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: _UnaniQuestionCard(
            key: ObjectKey(draft),
            draft: draft,
            number: index + 1,
            canMoveUp: index > 0,
            canMoveDown: index < _drafts.length - 1,
            onMoveUp: () => _moveQuestion(index, index - 1),
            onMoveDown: () => _moveQuestion(index, index + 1),
            onDuplicate: () => _duplicateQuestion(index),
            onRemove: () => _removeQuestion(index),
          ),
        );
      },
    );
  }

  void _duplicateQuestion(int index) {
    if (index < 0 || index >= _drafts.length) return;
    final src = _drafts[index];
    final copy = _UnaniQuestionDraft(
      questionType: src.questionType,
      question: src.questionController.text,
      passage: src.passageController.text,
      imageCaption: src.imageCaptionController.text,
      options: src.optionControllers.map((c) => c.text).toList(),
      correctAnswer: src.correctAnswer,
      explanation: src.explanationController.text,
      imageUrl: src.imageUrl,
      imageBytes: src.imageBytes,
      questionData: Map<String, dynamic>.from(src.questionData),
      tableData: src.tableData,
      optionImages: src.optionImages != null
          ? Map<String, String>.from(src.optionImages!)
          : null,
      optionLabels: src.optionLabels != null
          ? Map<String, String>.from(src.optionLabels!)
          : null,
      optionLabelStyle: src.optionLabelStyle,
    )..image = src.image;
    setState(() => _drafts.insert(index + 1, copy));
  }

  void _moveQuestion(int from, int to) {
    if (from < 0 || from >= _drafts.length || to < 0 || to >= _drafts.length) {
      return;
    }
    setState(() {
      final item = _drafts.removeAt(from);
      _drafts.insert(to, item);
    });
  }
}

/// One question in the Unani builder. Text lives in the draft's controllers,
/// so typing needs no rebuild at all; other edits rebuild only this card.
class _UnaniQuestionCard extends StatefulWidget {
  final _UnaniQuestionDraft draft;
  final int number;
  final bool canMoveUp;
  final bool canMoveDown;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final VoidCallback onDuplicate;
  final VoidCallback onRemove;

  const _UnaniQuestionCard({
    super.key,
    required this.draft,
    required this.number,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onDuplicate,
    required this.onRemove,
  });

  @override
  State<_UnaniQuestionCard> createState() => _UnaniQuestionCardState();
}

class _UnaniQuestionCardState extends State<_UnaniQuestionCard> {
  _UnaniQuestionDraft get draft => widget.draft;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'Q${widget.number}',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: unaniPrimaryColor,
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: widget.canMoveUp ? widget.onMoveUp : null,
                icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                tooltip: 'Move up',
              ),
              IconButton(
                onPressed: widget.canMoveDown ? widget.onMoveDown : null,
                icon: const Icon(Icons.arrow_downward_rounded, size: 18),
                tooltip: 'Move down',
              ),
              IconButton(
                onPressed: widget.onDuplicate,
                icon: const Icon(Icons.copy_outlined, size: 18),
                tooltip: 'Duplicate question',
              ),
              IconButton(
                onPressed: widget.onRemove,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: unaniDangerRed,
                ),
                tooltip: 'Delete question',
              ),
            ],
          ),
          if (draft.image != null ||
              draft.imageBytes != null ||
              (draft.imageUrl != null && draft.imageUrl!.isNotEmpty)) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: _buildQuestionImageWidget(
                bytes: draft.image?.bytes ?? draft.imageBytes,
                url: draft.imageUrl,
                height: 360,
              ),
            ),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              TextButton.icon(
                onPressed: _pickImage,
                icon: const Icon(Icons.image_outlined, size: 17),
                label: Text(
                  (draft.image == null &&
                          draft.imageUrl == null &&
                          draft.imageBytes == null)
                      ? 'Add Question Image'
                      : 'Change Image',
                ),
              ),
              if (draft.image != null ||
                  draft.imageUrl != null ||
                  draft.imageBytes != null) ...[
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      draft.image = null;
                      draft.imageUrl = null;
                      draft.imageBytes = null;
                    });
                  },
                  icon: const Icon(
                    Icons.close,
                    size: 17,
                    color: unaniDangerRed,
                  ),
                  label: const Text(
                    'Remove Image',
                    style: TextStyle(color: unaniDangerRed),
                  ),
                ),
              ],
            ],
          ),
          DropdownButtonFormField<String>(
            initialValue: draft.questionType,
            decoration: const InputDecoration(
              labelText: 'Question Format',
              isDense: true,
            ),
            items: unaniCanonicalQuestionTypes
                .map(
                  (type) => DropdownMenuItem<String>(
                    value: type,
                    child: Text(unaniQuestionTypeDisplayLabel(type)),
                  ),
                )
                .toList(),
            onChanged: (val) {
              if (val == null) return;
              setState(() => draft.questionType = val);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: draft.questionController,
            minLines: 3,
            maxLines: null,
            keyboardType: TextInputType.multiline,
            decoration: const InputDecoration(
              labelText: 'Question',
              hintText: 'Enter the Unani question title or statement',
            ),
          ),
          const SizedBox(height: 12),
          UnaniStructuredFieldsEditor(
            questionType: draft.questionType,
            questionData: draft.questionData,
            passageController: draft.passageController,
            imageCaptionController: draft.imageCaptionController,
          ),
          const SizedBox(height: 8),
          Column(
            children: draft.optionControllers.asMap().entries.map((entry) {
              final optionIndex = entry.key;
              final isSelected = draft.correctAnswer == optionIndex;

              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    InkWell(
                      onTap: () {
                        setState(() => draft.correctAnswer = optionIndex);
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(4.0),
                        child: Icon(
                          isSelected
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                          color: isSelected
                              ? unaniPrimaryColor
                              : theme.disabledColor,
                          size: 20,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      String.fromCharCode(65 + optionIndex),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: entry.value,
                                    decoration: InputDecoration(
                          hintText:
                              'Option ${String.fromCharCode(65 + optionIndex)}',
                        ),
                      ),
                    ),
                    if (draft.optionControllers.length > 2)
                      IconButton(
                        onPressed: () {
                          final controller = draft.optionControllers.removeAt(
                            optionIndex,
                          );
                          controller.dispose();
                          if (draft.correctAnswer >=
                              draft.optionControllers.length) {
                            draft.correctAnswer = 0;
                          }
                          setState(() {});
                        },
                        icon: const Icon(Icons.close, size: 18),
                        tooltip: 'Remove option',
                      ),
                  ],
                ),
              );
            }).toList(),
          ),
          if (draft.optionControllers.length < 4)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(
                  () => draft.optionControllers.add(TextEditingController()),
                ),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('Add Option'),
              ),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: draft.explanationController,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Explanation (Optional)',
              hintText: 'Enter explanation for the correct answer',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionImageWidget({
    Uint8List? bytes,
    String? url,
    double height = 320,
  }) {
    return UnaniQuestionImageView(
      bytes: bytes,
      url: url,
      maxHeight: height,
      fit: BoxFit.contain,
      enableZoom: true,
    );
  }

  Future<void> _pickImage() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp'],
      withData: true,
    );
    if (result != null && result.files.isNotEmpty && mounted) {
      final picked = result.files.single;
      setState(() {
        draft.image = picked;
        draft.imageBytes = picked.bytes;
        draft.imageUrl = null;
      });
    }
  }
}

class _UnaniQuestionDraft {
  String? id;
  int? questionNumber;
  String questionType;
  final Map<String, dynamic> questionData;
  final TextEditingController questionController;
  final TextEditingController passageController;
  final TextEditingController imageCaptionController;
  final List<TextEditingController> optionControllers;
  final TextEditingController explanationController;
  dynamic tableData;
  Map<String, String>? optionImages;
  Map<String, String>? optionLabels;
  String? optionLabelStyle;
  int correctAnswer;
  PlatformFile? image;
  String? imageUrl;
  Uint8List? imageBytes;

  _UnaniQuestionDraft({
    this.id,
    this.questionNumber,
    String questionType = 'standard_mcq',
    Map<String, dynamic>? questionData,
    String question = '',
    String passage = '',
    String imageCaption = '',
    List<String>? options,
    String explanation = '',
    this.tableData,
    this.optionImages,
    this.optionLabels,
    this.optionLabelStyle,
    this.correctAnswer = 0,
    this.imageUrl,
    this.imageBytes,
  }) : questionType = normalizeUnaniQuestionType(questionType),
       questionData = questionData != null
           ? Map<String, dynamic>.from(questionData)
           : <String, dynamic>{},
       questionController = TextEditingController(text: question),
       passageController = TextEditingController(text: passage),
       imageCaptionController = TextEditingController(text: imageCaption),
       optionControllers = ((options ?? ['', '', '', '']).take(4).toList())
           .map((text) => TextEditingController(text: text))
           .toList(),
       explanationController = TextEditingController(text: explanation) {
    while (optionControllers.length < 4) {
      optionControllers.add(TextEditingController());
    }
  }

  factory _UnaniQuestionDraft.fromQuestion(UnaniMCQQuestion question) {
    return _UnaniQuestionDraft(
      id: question.id,
      questionNumber: question.questionNumber,
      questionType: question.questionType,
      questionData: question.questionData,
      question: question.question,
      passage: question.passage ?? '',
      imageCaption: question.imageCaption ?? '',
      options: question.options,
      explanation: question.explanation ?? '',
      tableData: question.tableData,
      optionImages: question.optionImages,
      optionLabels: question.optionLabels,
      optionLabelStyle: question.optionLabelStyle,
      correctAnswer: question.correctAnswer,
      imageUrl: question.imageUrl,
      imageBytes: question.imageBytes,
    );
  }

  void clear() {
    id = null;
    questionNumber = null;
    questionType = 'standard_mcq';
    questionData.clear();
    questionController.clear();
    passageController.clear();
    imageCaptionController.clear();
    for (final controller in optionControllers) {
      controller.clear();
    }
    explanationController.clear();
    tableData = null;
    optionImages = null;
    optionLabels = null;
    optionLabelStyle = null;
    correctAnswer = 0;
    image = null;
    imageUrl = null;
    imageBytes = null;
  }

  void dispose() {
    questionController.dispose();
    passageController.dispose();
    imageCaptionController.dispose();
    for (final controller in optionControllers) {
      controller.dispose();
    }
    explanationController.dispose();
  }
}
