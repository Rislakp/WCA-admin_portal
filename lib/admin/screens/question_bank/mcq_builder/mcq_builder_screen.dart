import 'package:flutter/material.dart';
import 'package:homeopathy/admin/screens/question_bank/previews/preview_screen.dart';
import 'package:homeopathy/models/test_question_model.dart';
import 'widgets/mcq_stepper.dart';
import 'widgets/rich_passage_editor.dart';
import 'widgets/rich_image_editor.dart';
import 'widgets/rich_table_editor.dart';
import '../previews/widgets/rich_question_content_view.dart';

class McqBuilderScreen extends StatefulWidget {
  const McqBuilderScreen({super.key});

  @override
  State<McqBuilderScreen> createState() => _McqBuilderScreenState();
}

class _McqBuilderScreenState extends State<McqBuilderScreen> {
  // Rich question text input controller
  late final TextEditingController _textController;
  String _questionText = "";

  // MCQ Options State
  int? _correctOptionIndex = 0;
  final List<String> _options = const [
    "Right coronary artery",
    "Left anterior descending artery",
    "Left circumflex artery",
    "Left main coronary artery",
    "Posterior descending artery",
  ];

  // Passage State
  late final TextEditingController _passageController;
  bool _hasPassage = false;

  // Image / Diagram State
  late final TextEditingController _imageUrlController;
  late final TextEditingController _imageCaptionController;
  bool _hasImage = false;

  // Table Builder State
  bool _hasTable = false;
  List<String> _tableHeaders = [
    "Parameter",
    "Patient Value",
    "Reference Range",
  ];
  List<List<String>> _tableRows = [
    ["Troponin I", "4.8 ng/mL", "< 0.04 ng/mL"],
    ["CK-MB", "32 U/L", "0 - 25 U/L"],
  ];

  @override
  void initState() {
    super.initState();
    const defaultText =
        "A 58-year-old man presents with crushing retrosternal chest pain radiating to the left arm. ECG shows ST elevation in leads II, III and aVF. Which coronary artery is most likely occluded?";
    _textController = TextEditingController(text: defaultText);
    _questionText = defaultText;

    _passageController = TextEditingController(
      text:
          "Patient Profile: A 58-year-old male with a 10-year history of hypertension and dyslipidemia presents to the Emergency Department complaining of severe retrosternal chest pressure commencing 2 hours ago during light exertion.",
    );
    _imageUrlController = TextEditingController(
      text:
          "https://images.unsplash.com/photo-1576091160399-112ba8d25d1d?w=800&auto=format&fit=crop&q=60",
    );
    _imageCaptionController = TextEditingController(
      text:
          "Figure 1: 12-lead ECG displaying ST elevation in inferior leads II, III, and aVF.",
    );
  }

  @override
  void dispose() {
    _textController.dispose();
    _passageController.dispose();
    _imageUrlController.dispose();
    _imageCaptionController.dispose();
    super.dispose();
  }

  void _showFeedback(String msg) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF08A653),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  // Table Helper Actions
  void _addColumn() {
    setState(() {
      _tableHeaders.add("Header ${_tableHeaders.length + 1}");
      for (var row in _tableRows) {
        row.add("");
      }
    });
  }

  void _removeColumn(int index) {
    if (_tableHeaders.length <= 1) return;
    setState(() {
      _tableHeaders.removeAt(index);
      for (var row in _tableRows) {
        if (index < row.length) {
          row.removeAt(index);
        }
      }
    });
  }

  void _onHeaderChanged(int index, String val) {
    setState(() {
      _tableHeaders[index] = val;
    });
  }

  void _addRow() {
    setState(() {
      _tableRows.add(List.filled(_tableHeaders.length, ""));
    });
  }

  void _removeRow(int index) {
    if (_tableRows.length <= 1) return;
    setState(() {
      _tableRows.removeAt(index);
    });
  }

  void _onCellChanged(int rowIndex, int colIndex, String val) {
    setState(() {
      if (rowIndex < _tableRows.length &&
          colIndex < _tableRows[rowIndex].length) {
        _tableRows[rowIndex][colIndex] = val;
      }
    });
  }

  void _applyLabPreset() {
    setState(() {
      _hasTable = true;
      _tableHeaders = [
        "Test Parameter",
        "Patient Result",
        "Reference Range",
        "Interpretation",
      ];
      _tableRows = [
        ["Troponin I", "4.8 ng/mL", "< 0.04 ng/mL", "Elevated"],
        ["CK-MB", "32 U/L", "0 - 25 U/L", "Elevated"],
        ["Serum Creatinine", "1.1 mg/dL", "0.7 - 1.3 mg/dL", "Normal"],
      ];
    });
  }

  void _applyVitalsPreset() {
    setState(() {
      _hasTable = true;
      _tableHeaders = ["Vital Parameter", "Recorded Value", "Normal Range"];
      _tableRows = [
        ["Heart Rate", "112 bpm", "60 - 100 bpm"],
        ["Blood Pressure", "142/92 mmHg", "< 120/80 mmHg"],
        ["Oxygen Saturation", "95% (Room Air)", "95 - 100%"],
      ];
    });
  }

  void _clearTable() {
    setState(() {
      _tableHeaders = ["Column 1", "Column 2"];
      _tableRows = [
        ["", ""],
      ];
    });
  }

  @override
  Widget build(BuildContext context) {
    const Color backgroundBg = Color(0xFFF1F8F6);

    return Scaffold(
      backgroundColor: backgroundBg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final double width = constraints.maxWidth;
            final bool isDesktop = width > 992; // Tablet landscape & desktop
            final bool isMobile = width < 600;

            return SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Header Row Actions
                  _buildHeader(isMobile),
                  const SizedBox(height: 24),

                  // 2. Progress Stepper
                  McqStepper(parentWidth: width),
                  const SizedBox(height: 24),

                  // 3. Main Content Split-Pane (60% Editor / 40% Live Preview)
                  if (isDesktop)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Left Column: Question Editor (60%)
                        Expanded(flex: 6, child: _buildEditorSection()),
                        const SizedBox(width: 24),
                        // Right Column: Live Preview (40%)
                        Expanded(flex: 4, child: _buildLivePreviewSection()),
                      ],
                    )
                  else // Stacked vertically on Mobile/Tablet Portrait
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildEditorSection(),
                        const SizedBox(height: 24),
                        _buildLivePreviewSection(),
                      ],
                    ),

                  const SizedBox(height: 32),
                  // 4. Bottom Navigation Action Buttons (Cancel / Continue)
                  _buildBottomNavigation(context),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  // BOTTOM NAVIGATION ACTIONS (Cancel / Continue)
  Widget _buildBottomNavigation(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Left Cancel Button (Navigates back)
        OutlinedButton(
          onPressed: () {
            if (Navigator.canPop(context)) {
              Navigator.of(context).pop();
            } else {
              _showFeedback("No previous screen to navigate back to.");
            }
          },
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF172033),
            side: const BorderSide(color: Color(0xFFE1E7EC)),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: const Text(
            "Cancel",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),

        // Right Continue Button (Navigates to preview screen)
        ElevatedButton(
          onPressed: () {
            final model = TestQuestionModel(
              id: DateTime.now().millisecondsSinceEpoch.toString(),
              question: _questionText,
              optionA: _options.isNotEmpty ? _options[0] : '',
              optionB: _options.length > 1 ? _options[1] : '',
              optionC: _options.length > 2 ? _options[2] : '',
              optionD: _options.length > 3 ? _options[3] : '',
              correctAnswer: String.fromCharCode(
                65 + (_correctOptionIndex ?? 0),
              ),
              passage: _hasPassage ? _passageController.text : null,
              imageUrl: _hasImage ? _imageUrlController.text : null,
              imageCaption: _hasImage ? _imageCaptionController.text : null,
              tableHeaders: _hasTable ? _tableHeaders : null,
              tableRows: _hasTable ? _tableRows : null,
            );

            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => PreviewScreen(questionModel: model),
              ),
            );
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF08A653),
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: const Text(
            "Continue",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  // LEFT COLUMN: QUESTION EDITOR SECTION
  Widget _buildEditorSection() {
    const Color borderCol = Color(0xFFE1E7EC);
    const Color labelColor = Color(0xFF667085);

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderCol),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.015),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Editor Section Label
          const Text(
            "QUESTION EDITOR",
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: labelColor,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 16),

          // Rich Text Toolbar
          Container(
            padding: const EdgeInsets.symmetric(vertical: 4),
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: borderCol),
                bottom: BorderSide(color: borderCol),
              ),
            ),
            child: Row(
              children: [
                _buildToolbarButton(Icons.format_bold_rounded, "Bold"),
                _buildToolbarButton(Icons.format_italic_rounded, "Italic"),
                _buildToolbarButton(
                  Icons.format_list_bulleted_rounded,
                  "Bullet List",
                ),
                _buildToolbarButton(Icons.functions_rounded, "Math Formula"),
                _buildToolbarButton(
                  Icons.image_outlined,
                  "Insert Image",
                  onPressed: () {
                    setState(() => _hasImage = !_hasImage);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Multi-line Question Input
          TextField(
            controller: _textController,
            onChanged: (val) {
              setState(() {
                _questionText = val;
              });
            },
            maxLines: 4,
            style: const TextStyle(
              fontSize: 16,
              color: Color(0xFF172033),
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
            decoration: const InputDecoration(
              hintText: "Type your main question prompt here...",
              hintStyle: TextStyle(color: Color(0xFF98A2B3), fontSize: 16),
              border: InputBorder.none,
            ),
          ),
          const SizedBox(height: 24),

          // RICH INPUT CONTROLS SECTION
          const Text(
            "RICH INPUT ATTACHMENTS",
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: labelColor,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 12),

          // 1. Reading Passage Editor Box
          RichPassageEditor(
            enabled: _hasPassage,
            controller: _passageController,
            onToggle: (val) => setState(() => _hasPassage = val),
            onChanged: (val) => setState(() {}),
          ),

          // 2. Image / Diagram Editor
          RichImageEditor(
            enabled: _hasImage,
            urlController: _imageUrlController,
            captionController: _imageCaptionController,
            onToggle: (val) => setState(() => _hasImage = val),
            onUrlChanged: (val) => setState(() {}),
            onCaptionChanged: (val) => setState(() {}),
          ),

          // 3. Data Table Input Builder
          RichTableEditor(
            enabled: _hasTable,
            headers: _tableHeaders,
            rows: _tableRows,
            onToggle: (val) => setState(() => _hasTable = val),
            onAddColumn: _addColumn,
            onRemoveColumn: _removeColumn,
            onHeaderChanged: _onHeaderChanged,
            onAddRow: _addRow,
            onRemoveRow: _removeRow,
            onCellChanged: _onCellChanged,
            onApplyLabPreset: _applyLabPreset,
            onApplyVitalsPreset: _applyVitalsPreset,
            onClearTable: _clearTable,
          ),

          const SizedBox(height: 24),

          // Options & Correct Answer Section
          const Text(
            "Options & Correct Answer",
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Color(0xFF172033),
            ),
          ),
          const SizedBox(height: 12),

          // Options List
          Column(
            children: List.generate(_options.length, (index) {
              final isCorrect = _correctOptionIndex == index;
              final String letter = String.fromCharCode(
                65 + index,
              ); // A, B, C, D, E

              return _buildOptionEditorTile(
                index,
                letter,
                _options[index],
                isCorrect,
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildToolbarButton(
    IconData icon,
    String tooltip, {
    VoidCallback? onPressed,
  }) {
    return IconButton(
      icon: Icon(icon, size: 20, color: const Color(0xFF667085)),
      tooltip: tooltip,
      onPressed: onPressed ?? () {},
      splashRadius: 18,
    );
  }

  Widget _buildOptionEditorTile(
    int index,
    String letter,
    String text,
    bool isCorrect,
  ) {
    const Color green = Color(0xFF08A653);
    const Color lightGreen = Color(0xFFDDF7E8);
    const Color borderCol = Color(0xFFE1E7EC);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: InkWell(
        onTap: () {
          setState(() {
            _correctOptionIndex = index;
          });
        },
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: isCorrect ? lightGreen.withOpacity(0.4) : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isCorrect ? green : borderCol,
              width: isCorrect ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              // Option Letter badge
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isCorrect ? green : const Color(0xFFF1F5F9),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  letter,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: isCorrect ? Colors.white : const Color(0xFF667085),
                  ),
                ),
              ),
              const SizedBox(width: 14),

              // Option Content text
              Expanded(
                child: Text(
                  text,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF172033),
                  ),
                ),
              ),

              // "Correct" tag indicator
              if (isCorrect)
                const Text(
                  "Correct",
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: green,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // RIGHT COLUMN: LIVE PREVIEW SECTION
  Widget _buildLivePreviewSection() {
    const Color labelColor = Color(0xFF667085);
    const Color borderCol = Color(0xFFE1E7EC);

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderCol),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.015),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Live Preview Section Title
          const Text(
            "LIVE PREVIEW",
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: labelColor,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 18),

          // Mobile device mock preview card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE1E7EC)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top row header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "Question 1",
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF667085),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F8F6),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        "+4 / -1",
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF667085),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Rich Question Content (Passage + Question Text + Image + Data Table)
                RichQuestionContentView(
                  passage: _hasPassage ? _passageController.text : null,
                  questionText: _questionText,
                  imageUrl: _hasImage ? _imageUrlController.text : null,
                  imageCaption: _hasImage ? _imageCaptionController.text : null,
                  tableHeaders: _hasTable ? _tableHeaders : null,
                  tableRows: _hasTable ? _tableRows : null,
                ),
                const SizedBox(height: 16),

                // Pill Shaped Option Buttons
                Column(
                  children: List.generate(_options.length, (index) {
                    final String letter = String.fromCharCode(
                      65 + index,
                    ); // A, B, C, D, E
                    return _buildPreviewPillButton(letter, _options[index]);
                  }),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewPillButton(String letter, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10.0),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(30), // Pill Shape
          border: Border.all(color: const Color(0xFFE1E7EC)),
        ),
        child: Row(
          children: [
            Text(
              "$letter ",
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: Color(0xFF667085),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF172033),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // HEADER BUILDER
  Widget _buildHeader(bool isMobile) {
    final titleCol = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Add Question",
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: Color(0xFF172033),
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          "Create a new question for the White Coat Academy question bank",
          style: TextStyle(fontSize: 15.5, color: Color(0xFF667085)),
        ),
      ],
    );

    final actionRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Cancel Button
        TextButton(
          onPressed: () => _showFeedback("Cancelled."),
          child: const Text(
            "Cancel",
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Color(0xFF667085),
            ),
          ),
        ),
        const SizedBox(width: 8),

        // Save Draft Button
        OutlinedButton(
          onPressed: () => _showFeedback("Saved as draft!"),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF172033),
            side: const BorderSide(color: Color(0xFFE1E7EC)),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: const Text(
            "Save Draft",
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(width: 12),

        // Publish Question Button
        ElevatedButton(
          onPressed: () => _showFeedback("Question published successfully!"),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF08A653),
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: const Text(
            "Publish Question",
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titleCol,
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: actionRow,
          ),
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(child: titleCol),
        actionRow,
      ],
    );
  }
}
