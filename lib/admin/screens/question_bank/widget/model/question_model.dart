
class Question {
  final String id;
  final String question;
  final String course;
  final String subject;
  final String module;
  final String difficulty;
  final String status;
  final String chapter;
  final String topic;
  final String type;

  // Rich Input Fields
  final String? passage;
  final String? imageUrl;
  final String? imageCaption;
  final List<String>? tableHeaders;
  final List<List<String>>? tableRows;

  Question({
    required this.id,
    required this.question,
    required this.course,
    required this.subject,
    required this.module,
    required this.difficulty,
    required this.status,
    required this.chapter,
    required this.topic,
    required this.type,
    this.passage,
    this.imageUrl,
    this.imageCaption,
    this.tableHeaders,
    this.tableRows,
  });
}
