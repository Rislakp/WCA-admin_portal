import 'package:flutter/foundation.dart';

/// Dedicated model for Unani Question Option
class UnaniQuestionOption {
  final String key;
  final String text;

  UnaniQuestionOption({required this.key, required this.text});

  String get displayText => key.isNotEmpty ? '$key. $text' : text;

  factory UnaniQuestionOption.fromEntry(dynamic keyOrJson, dynamic value) {
    if (value is Map<String, dynamic>) {
      return UnaniQuestionOption(
        key: (value['id'] ?? value['key'] ?? keyOrJson).toString(),
        text: (value['text'] ?? value['optionText'] ?? value['value'] ?? '')
            .toString(),
      );
    }
    return UnaniQuestionOption(
      key: keyOrJson.toString(),
      text: value.toString(),
    );
  }
}

/// Dedicated model for Unani Test Question
class UnaniTestQuestion {
  final String id;
  final String questionText;
  final List<UnaniQuestionOption> options;
  final dynamic correctAnswer;
  final String? explanation;
  final num marks;
  final String? imageUrl;

  UnaniTestQuestion({
    required this.id,
    required this.questionText,
    required this.options,
    this.correctAnswer,
    this.explanation,
    this.marks = 1,
    this.imageUrl,
  });

  factory UnaniTestQuestion.fromJson(Map<String, dynamic> json) {
    final rawOptions = json['options'];
    final List<UnaniQuestionOption> parsedOptions = [];

    if (rawOptions is Map) {
      final keys = rawOptions.keys.toList();
      try {
        keys.sort((a, b) => a.toString().compareTo(b.toString()));
      } catch (_) {}

      for (final k in keys) {
        final val = rawOptions[k];
        if (val is Map) {
          final optText = (val['text'] ?? val['option'] ?? val['value'] ?? '')
              .toString();
          final optKey = (val['key'] ?? val['id'] ?? k).toString();
          parsedOptions.add(UnaniQuestionOption(key: optKey, text: optText));
        } else {
          parsedOptions.add(
            UnaniQuestionOption(key: k.toString(), text: val?.toString() ?? ''),
          );
        }
      }
    } else if (rawOptions is List) {
      for (int i = 0; i < rawOptions.length; i++) {
        final item = rawOptions[i];
        if (item is Map) {
          final optText =
              (item['text'] ??
                      item['option'] ??
                      item['title'] ??
                      item['value'] ??
                      '')
                  .toString();
          final optKey =
              (item['key'] ??
                      item['id'] ??
                      item['label'] ??
                      String.fromCharCode(65 + i))
                  .toString();
          parsedOptions.add(UnaniQuestionOption(key: optKey, text: optText));
        } else if (item != null) {
          parsedOptions.add(
            UnaniQuestionOption(
              key: String.fromCharCode(65 + i),
              text: item.toString(),
            ),
          );
        }
      }
    }

    final rawImage =
        json['imageUrl'] ??
        json['image'] ??
        json['image_url'] ??
        json['questionImage'] ??
        json['img'] ??
        json['photoUrl'] ??
        json['mediaUrl'] ??
        json['diagramUrl'] ??
        json['figureUrl'];

    String? parsedImageUrl;
    if (rawImage is String && rawImage.trim().isNotEmpty) {
      parsedImageUrl = rawImage.trim();
    } else if (rawImage is Map && rawImage.containsKey('url')) {
      parsedImageUrl = rawImage['url']?.toString().trim();
    }

    return UnaniTestQuestion(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      questionText:
          (json['question'] ??
                  json['questionText'] ??
                  json['title'] ??
                  json['text'] ??
                  'Question')
              .toString(),
      options: parsedOptions,
      correctAnswer:
          json['correctAnswer'] ??
          json['correctOption'] ??
          json['answer'] ??
          json['correctAnswerIndex'],
      explanation: json['explanation']?.toString(),
      marks: (json['marks'] as num?) ?? (json['marksPerQuestion'] as num?) ?? 1,
      imageUrl: parsedImageUrl,
    );
  }
}

/// Dedicated model for Unani Test Detailed View
class UnaniTestDetailModel {
  final String id;
  final String title;
  final String courseId;
  final String examType;
  final int totalQuestions;
  final int duration;
  final num marksPerQuestion;
  final List<UnaniTestQuestion> questions;

  UnaniTestDetailModel({
    required this.id,
    required this.title,
    required this.courseId,
    required this.examType,
    required this.totalQuestions,
    required this.duration,
    required this.marksPerQuestion,
    required this.questions,
  });

  factory UnaniTestDetailModel.fromJson(Map<String, dynamic> json) {
    debugPrint('[UNANI VIEW] Parsing response');
    debugPrint('[UNANI VIEW] Data type: ${json.runtimeType}');

    final Map<String, dynamic> targetJson =
        (json['data'] is Map<String, dynamic>)
        ? json['data'] as Map<String, dynamic>
        : (json['exam'] is Map<String, dynamic>)
        ? json['exam'] as Map<String, dynamic>
        : (json['test'] is Map<String, dynamic>)
        ? json['test'] as Map<String, dynamic>
        : json;

    final rawId =
        targetJson['_id'] ??
        targetJson['id'] ??
        json['_id'] ??
        json['id'] ??
        '';
    final dynamic rawQuestions = targetJson['questions'] ?? json['questions'];

    debugPrint('[UNANI VIEW] Questions type: ${rawQuestions.runtimeType}');

    final List<UnaniTestQuestion> questionsList = [];
    if (rawQuestions is List) {
      for (final item in rawQuestions) {
        if (item is Map<String, dynamic>) {
          questionsList.add(UnaniTestQuestion.fromJson(item));
        } else if (item is Map) {
          questionsList.add(
            UnaniTestQuestion.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    } else if (rawQuestions is Map) {
      final qList =
          rawQuestions['questions'] ??
          rawQuestions['items'] ??
          rawQuestions['list'];
      if (qList is List) {
        for (final item in qList) {
          if (item is Map<String, dynamic>) {
            questionsList.add(UnaniTestQuestion.fromJson(item));
          } else if (item is Map) {
            questionsList.add(
              UnaniTestQuestion.fromJson(Map<String, dynamic>.from(item)),
            );
          }
        }
      } else {
        for (final val in rawQuestions.values) {
          if (val is Map<String, dynamic>) {
            questionsList.add(UnaniTestQuestion.fromJson(val));
          } else if (val is Map) {
            questionsList.add(
              UnaniTestQuestion.fromJson(Map<String, dynamic>.from(val)),
            );
          }
        }
      }
    }

    debugPrint('[UNANI VIEW] Questions count: ${questionsList.length}');

    return UnaniTestDetailModel(
      id: rawId.toString(),
      title: (targetJson['title'] ?? json['title'] ?? '').toString(),
      courseId: (targetJson['courseId'] ?? json['courseId'] ?? 'unani')
          .toString(),
      examType:
          (targetJson['examType'] ?? json['examType'] ?? 'grand_mock_test')
              .toString(),
      totalQuestions:
          (targetJson['totalQuestions'] as num?)?.toInt() ??
          (json['totalQuestions'] as num?)?.toInt() ??
          questionsList.length,
      duration:
          (targetJson['duration'] as num?)?.toInt() ??
          (json['duration'] as num?)?.toInt() ??
          0,
      marksPerQuestion:
          (targetJson['marksPerQuestion'] as num?) ??
          (targetJson['marks'] as num?) ??
          (json['marksPerQuestion'] as num?) ??
          1,
      questions: questionsList,
    );
  }
}
