import 'dart:io';
import 'package:http/http.dart' as http;

void main() async {
  final res = await http.get(Uri.parse('http://localhost:5000/api/courses'));
  print('HTTP status: ${res.statusCode}');
  exit(0);
}
