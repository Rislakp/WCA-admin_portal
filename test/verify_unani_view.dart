import 'dart:convert';
import 'package:http/http.dart' as http;

void main() async {
  const baseUrl = 'https://homeopathybackend-1.onrender.com/api';
  const examId = '6ab50772cb36a213f48d878d';

  print('=============================================');
  print('1. Testing GET /api/unani-exams/history');
  print('=============================================');
  try {
    final historyUrl = Uri.parse('$baseUrl/unani-exams/history');
    final historyRes = await http.get(historyUrl);
    print('History Status: ${historyRes.statusCode}');
    print('History Body: ${historyRes.body.length > 300 ? "${historyRes.body.substring(0, 300)}..." : historyRes.body}');
  } catch (e) {
    print('History Error: $e');
  }

  print('\n=============================================');
  print('2. Testing GET /api/unani-exams/history/$examId');
  print('=============================================');
  try {
    final viewUrl = Uri.parse('$baseUrl/unani-exams/history/$examId');
    final viewRes = await http.get(viewUrl);
    print('View Status: ${viewRes.statusCode}');
    print('View Body: ${viewRes.body}');

    if (viewRes.statusCode == 200) {
      final decoded = json.decode(viewRes.body);
      print('Decoded Type: ${decoded.runtimeType}');
      if (decoded is Map<String, dynamic>) {
        final data = decoded['data'];
        print('Data Type: ${data.runtimeType}');
        if (data is Map<String, dynamic>) {
          print('Title: ${data['title']}');
          print('CourseId: ${data['courseId']}');
          print('ExamType: ${data['examType']}');
          final questions = data['questions'];
          print('Questions Type: ${questions.runtimeType}');
          if (questions is List) {
            print('Questions count: ${questions.length}');
            if (questions.isNotEmpty) {
              final firstQ = questions.first;
              print('First Q type: ${firstQ.runtimeType}');
              if (firstQ is Map) {
                print('First Q keys: ${firstQ.keys}');
                print('First Q text: ${firstQ['question'] ?? firstQ['questionText'] ?? firstQ['title']}');
                print('First Q options type: ${firstQ['options'].runtimeType}');
                print('First Q options: ${firstQ['options']}');
                print('First Q correctAnswer: ${firstQ['correctAnswer'] ?? firstQ['correctOption'] ?? firstQ['answer']}');
              }
            }
          } else if (questions is Map) {
            print('Questions Map keys: ${questions.keys}');
          }
        }
      }
    }
  } catch (e) {
    print('View Error: $e');
  }

  print('\n=============================================');
  print('3. Testing GET /api/unani-exams/$examId/rank');
  print('=============================================');
  try {
    final rankUrl = Uri.parse('$baseUrl/unani-exams/$examId/rank');
    final rankRes = await http.get(rankUrl);
    print('Rank Status: ${rankRes.statusCode}');
    print('Rank Body: ${rankRes.body.length > 400 ? "${rankRes.body.substring(0, 400)}..." : rankRes.body}');
  } catch (e) {
    print('Rank Error: $e');
  }
}
