import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'provider/unani_exam_provider.dart';
import 'widgets/unani_exam_details.dart';
import 'widgets/unani_exam_header.dart';
import 'widgets/unani_mcq_preview.dart';
import 'widgets/unani_exam_step_indicator.dart';
import 'widgets/unani_question_builder.dart';

class UnaniExamsScreen extends StatefulWidget {
  const UnaniExamsScreen({super.key});

  @override
  State<UnaniExamsScreen> createState() => _UnaniExamsScreenState();
}

class _UnaniExamsScreenState extends State<UnaniExamsScreen> {
  final GlobalKey<UnaniQuestionBuilderState> _questionBuilderKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<UnaniExamProvider>(
      create: (_) => UnaniExamProvider(),
      child: Consumer<UnaniExamProvider>(
        builder: (context, provider, child) {
          return Scaffold(
            backgroundColor: Theme.of(context).scaffoldBackgroundColor,
            body: Column(
              children: [
                const UnaniExamHeader(),
                Divider(height: 1, color: Theme.of(context).dividerColor),
                UnaniExamStepIndicator(
                  onImportFile: () {
                    if (_questionBuilderKey.currentState != null) {
                      _questionBuilderKey.currentState!.importFile();
                    }
                  },
                ),
                Divider(height: 1, color: Theme.of(context).dividerColor),
                Expanded(child: _buildStepContent(context, provider)),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildStepContent(BuildContext context, UnaniExamProvider provider) {
    switch (provider.currentStep) {
      case 0:
        return UnaniQuestionBuilder(
          key: _questionBuilderKey,
          onContinue: provider.nextStep,
        );
      case 1:
        return const UnaniExamDetails();
      case 2:
        return const UnaniMcqPreview();
      default:
        return const SizedBox();
    }
  }
}
