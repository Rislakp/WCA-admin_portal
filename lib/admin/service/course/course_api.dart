import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:homeopathy/core/constants/api_constants.dart';
import 'package:homeopathy/admin/screens/courses/model/course_model.dart';
import 'package:homeopathy/services/auth_service.dart';

class CourseApiService {
  static String get _baseUrl => ApiConstants.courses;

  Future<CourseModel> createCourse({
    required String courseTitle,
    required String instructor,
    required String category,
    required double price,
    String duration = '~10 Months',
    int students = 0,
    String status = 'Published',
    String description = '',
    String image = 'menu_book',
    bool antiGravityEnabled = false,
  }) async {
    try {
      final token = await AuthService().getToken();
      final response = await http.post(
        Uri.parse(_baseUrl),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
        body: json.encode({
          'courseTitle': courseTitle,
          if (instructor.isNotEmpty) 'instructor': instructor,
          'price': price,
          'duration': duration,
          'category': category,
          'status': status,
          'description': description,
        }),
      );

      if (response.statusCode == 201 || response.statusCode == 200) {
        final Map<String, dynamic> decoded = json.decode(response.body);
        final dataItem = decoded['data'] ?? decoded['course'] ?? decoded;
        return CourseModel.fromJson(dataItem);
      } else {
        final errorData = json.decode(response.body);
        throw Exception(errorData['message'] ?? errorData['error'] ?? 'Failed to save course to database');
      }
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Network error: Ensure you have an internet connection.');
    }
  }
  
  


  // ==========================================
  // GET: Fetch all courses (GET)
  // ==========================================
  Future<List<CourseModel>> getCourses() async {
    try {
      final response = await http.get(Uri.parse(_baseUrl));

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.map((json) => CourseModel.fromJson(json)).toList();
      } else {
        throw Exception('Failed to load courses. Status Code: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Network error while fetching courses. Details: $e');
    }
  }

  // ==========================================
  // GET: Fetch single course by ID (GET)
  // ==========================================
  Future<CourseModel> getCourseById(String id) async {
    try {
      final response = await http.get(Uri.parse('$_baseUrl/$id'));

      if (response.statusCode == 200 || response.statusCode == 201) {
        final Map<String, dynamic> responseData = json.decode(response.body);
        final Map<String, dynamic> data = responseData['data'] ?? responseData['course'] ?? responseData;
        return CourseModel.fromJson(data);
      } else {
        final Map<String, dynamic> responseData = json.decode(response.body);
        final errorMessage = responseData['message'] ?? responseData['error'] ?? 'Course not found';
        throw Exception(errorMessage);
      }
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Network error while fetching course details. Details: $e');
    }
  }

  // ==========================================
  // PUT: Update an existing course (PUT/PATCH)
  // ==========================================
  Future<CourseModel> updateCourse(String courseId, Map<String, dynamic> updatedData) async {
    try {
      final token = await AuthService().getToken();
      final response = await http.put(
        Uri.parse('$_baseUrl/$courseId'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
        body: json.encode(updatedData), 
      );

      if (response.statusCode == 200 || response.statusCode == 201 || response.statusCode == 204) {
        final decoded = json.decode(response.body);
        final dataItem = decoded is Map<String, dynamic> ? (decoded['data'] ?? decoded['course'] ?? decoded) : decoded;
        return CourseModel.fromJson(dataItem);
      } else {
        final errorData = json.decode(response.body);
        throw Exception(errorData['message'] ?? errorData['error'] ?? 'Failed to update course');
      }
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Network error while updating course. Details: $e');
    }
  }

  // ==========================================
  // DELETE: Remove a course (DELETE)
  // ==========================================
  Future<void> deleteCourse(String courseId) async {
    try {
      final token = await AuthService().getToken();
      final response = await http.delete(
        Uri.parse('$_baseUrl/$courseId'),
        headers: {
          'Accept': 'application/json',
          if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200 || response.statusCode == 204 || response.statusCode == 201) {
        return;
      } else {
        final Map<String, dynamic> responseData = json.decode(response.body);
        final errorMessage = responseData['message'] ?? responseData['error'] ?? 'Failed to delete course';
        throw Exception(errorMessage);
      }
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Network error while deleting course. Details: $e');
    }
  }
}
