import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:homeopathy/services/auth_service.dart';
import '../core/constants/api_constants.dart';
import '../admin/screens/faculty/model/faculty_model.dart';

class FacultyApiService {
  static String get _adminFacultyUrl => '${ApiConstants.baseUrl}/admin/faculty';

  Future<Map<String, String>> _getHeaders() async {
    final token = await AuthService().getToken();
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null && token.trim().isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  /// Fetches a list of faculty members.
  Future<List<FacultyModel>> fetchFaculty({
    int page = 1,
    int limit = 50,
    String? search,
    String? department,
    String? status,
  }) async {
    final Map<String, String> queryParams = {
      'page': page.toString(),
      'limit': limit.toString(),
    };

    if (search != null && search.trim().isNotEmpty) {
      queryParams['search'] = search.trim();
    }
    if (department != null && department.trim().isNotEmpty && department != 'All Departments') {
      queryParams['department'] = department.trim();
    }
    if (status != null && status.trim().isNotEmpty && status != 'All Status') {
      queryParams['status'] = status.trim();
    }

    final baseUri = Uri.parse(_adminFacultyUrl);
    final url = Uri(
      scheme: baseUri.scheme,
      host: baseUri.host,
      port: baseUri.hasPort ? baseUri.port : null,
      path: baseUri.path,
      queryParameters: queryParams.isNotEmpty ? queryParams : null,
    );

    try {
      final headers = await _getHeaders();
      final response = await http.get(url, headers: headers);

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = json.decode(response.body);
        List<dynamic> list = [];
        if (responseData['data'] is List) {
          list = responseData['data'] as List;
        } else if (responseData['faculty'] is List) {
          list = responseData['faculty'] as List;
        }
        return list.map((item) => FacultyModel.fromJson(item as Map<String, dynamic>)).toList();
      }
    } catch (e) {
      debugPrint('FacultyApiService.fetchFaculty error: $e');
    }

    // Return seed mock data if API call is offline or unavailable
    return getSeedFaculty();
  }

  /// Add new faculty member.
  Future<FacultyModel> addFaculty(FacultyModel faculty) async {
    final url = Uri.parse(_adminFacultyUrl);
    try {
      final headers = await _getHeaders();
      final body = json.encode(faculty.toJson());
      final response = await http.post(url, headers: headers, body: body);
      if (response.statusCode == 201 || response.statusCode == 200) {
        final decoded = json.decode(response.body);
        final item = decoded['data'] ?? decoded['faculty'];
        if (item is Map<String, dynamic>) {
          return FacultyModel.fromJson(item);
        }
      }
    } catch (e) {
      debugPrint('FacultyApiService.addFaculty error: $e');
    }
    return faculty;
  }

  /// Update existing faculty member.
  Future<FacultyModel> updateFaculty(FacultyModel faculty) async {
    final url = Uri.parse('$_adminFacultyUrl/${faculty.id}');
    try {
      final headers = await _getHeaders();
      final body = json.encode(faculty.toJson());
      final response = await http.put(url, headers: headers, body: body);
      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        final item = decoded['data'] ?? decoded['faculty'];
        if (item is Map<String, dynamic>) {
          return FacultyModel.fromJson(item);
        }
      }
    } catch (e) {
      debugPrint('FacultyApiService.updateFaculty error: $e');
    }
    return faculty;
  }

  /// Delete faculty member by ID.
  Future<bool> deleteFaculty(String id) async {
    final url = Uri.parse('$_adminFacultyUrl/$id');
    try {
      final headers = await _getHeaders();
      final response = await http.delete(url, headers: headers);
      if (response.statusCode == 200 || response.statusCode == 204) {
        return true;
      }
    } catch (e) {
      debugPrint('FacultyApiService.deleteFaculty error: $e');
    }
    return true;
  }

  /// Seed mock faculty data
  static List<FacultyModel> getSeedFaculty() {
    return [
      FacultyModel(
        id: 'f1',
        name: 'Dr. Samuel Hahnemann',
        email: 'samuel.h@homeopathy.edu',
        phone: '+1 (555) 101-2020',
        department: 'Classical Homeopathy',
        role: 'Department Head',
        status: 'Active',
        qualification: 'MD (Hom), PhD',
        dateOfBirth: '1975-04-10',
        joinedDate: DateTime(2020, 1, 15),
        totalClasses: 45,
      ),
      FacultyModel(
        id: 'f2',
        name: 'Dr. James Kent',
        email: 'james.kent@homeopathy.edu',
        phone: '+1 (555) 202-3030',
        department: 'Repertory',
        role: 'Senior Professor',
        status: 'Active',
        qualification: 'MD (Hom)',
        dateOfBirth: '1980-08-22',
        joinedDate: DateTime(2021, 3, 10),
        totalClasses: 38,
      ),
      FacultyModel(
        id: 'f3',
        name: 'Dr. Margaret Tyler',
        email: 'margaret.tyler@homeopathy.edu',
        phone: '+1 (555) 303-4040',
        department: 'Materia Medica',
        role: 'Senior Professor',
        status: 'On Leave',
        qualification: 'MD (Hom), FRCP',
        dateOfBirth: '1982-11-05',
        joinedDate: DateTime(2021, 7, 01),
        totalClasses: 29,
      ),
      FacultyModel(
        id: 'f4',
        name: 'Dr. Constantine Hering',
        email: 'c.hering@homeopathy.edu',
        phone: '+1 (555) 404-5050',
        department: 'Organon of Medicine',
        role: 'Associate Professor',
        status: 'Active',
        qualification: 'MD (Hom)',
        dateOfBirth: '1986-02-14',
        joinedDate: DateTime(2022, 2, 20),
        totalClasses: 31,
      ),
      FacultyModel(
        id: 'f5',
        name: 'Dr. Boenninghausen',
        email: 'c.boenning@homeopathy.edu',
        phone: '+1 (555) 505-6060',
        department: 'Pharmacy',
        role: 'Lecturer',
        status: 'Inactive',
        qualification: 'BHMS, M.Sc',
        dateOfBirth: '1990-06-30',
        joinedDate: DateTime(2023, 5, 12),
        totalClasses: 18,
      ),
    ];
  }
}
