import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../provider/unani_exam_provider.dart';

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
        allowedExtensions: const [
          'pdf',
          'png',
          'jpg',
          'jpeg',
          'webp',
          'csv',
          'xlsx',
          'xls',
        ],
        withData: true,
      );
      if (result == null || result.files.isEmpty || !mounted) return;
      provider.setPdf(result.files.single);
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
          question: questionText,
          options: options,
          correctAnswer: draft.correctAnswer,
          marks: provider.marksPerQuestion,
          explanation: draft.explanationController.text.trim().isNotEmpty
              ? draft.explanationController.text.trim()
              : null,
          imageUrl: draft.imageUrl,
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
    return Column(
      children: [
        Expanded(
          child: _buildEditor(context),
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
                onPressed: _clearAll,
                icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                label: const Text('Clear All'),
              );
              final continueButton = ElevatedButton.icon(
                onPressed: _isImporting ? null : _parseAndContinue,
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
            onRemove: () => _removeQuestion(index),
          ),
        );
      },
    );
  }
}

/// One question in the Unani builder. Text lives in the draft's controllers,
/// so typing needs no rebuild at all; other edits rebuild only this card.
class _UnaniQuestionCard extends StatefulWidget {
  final _UnaniQuestionDraft draft;
  final int number;
  final VoidCallback onRemove;

  const _UnaniQuestionCard({
    super.key,
    required this.draft,
    required this.number,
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
                height: 120,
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
    double height = 120,
  }) {
    if (bytes != null && bytes.isNotEmpty) {
      return Image.memory(
        bytes,
        height: height,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
      );
    }
    if (url != null && url.trim().isNotEmpty) {
      return Image.network(
        url.trim(),
        height: height,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
      );
    }
    return const SizedBox.shrink();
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
  final TextEditingController questionController;
  final List<TextEditingController> optionControllers;
  final TextEditingController explanationController;
  int correctAnswer;
  PlatformFile? image;
  String? imageUrl;
  Uint8List? imageBytes;

  _UnaniQuestionDraft({
    this.id,
    String question = '',
    List<String>? options,
    String explanation = '',
    this.correctAnswer = 0,
    this.imageUrl,
    this.imageBytes,
  }) : questionController = TextEditingController(text: question),
       optionControllers = (options ?? ['', '', '', ''])
           .map((text) => TextEditingController(text: text))
           .toList(),
       explanationController = TextEditingController(text: explanation);

  factory _UnaniQuestionDraft.fromQuestion(UnaniMCQQuestion question) {
    return _UnaniQuestionDraft(
      id: question.id,
      question: question.question,
      options: question.options,
      explanation: question.explanation ?? '',
      correctAnswer: question.correctAnswer,
      imageUrl: question.imageUrl,
      imageBytes: question.imageBytes,
    );
  }

  void clear() {
    id = null;
    questionController.clear();
    for (final controller in optionControllers) {
      controller.clear();
    }
    explanationController.clear();
    correctAnswer = 0;
    image = null;
    imageUrl = null;
    imageBytes = null;
  }

  void dispose() {
    questionController.dispose();
    for (final controller in optionControllers) {
      controller.dispose();
    }
    explanationController.dispose();
  }
}
