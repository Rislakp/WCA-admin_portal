import 'package:flutter/foundation.dart';
import '../model/faculty_model.dart';

String describeFacultyTraceValue(String? value) =>
    'value=<$value> isNull=${value == null} '
    'isEmpty=${value?.isEmpty} length=${value?.length}';

void traceFacultyObject(String tag, FacultyModel faculty) {
  debugPrint('$tag');
  debugPrint('identityHashCode=${identityHashCode(faculty)}');
  debugPrint('id=${faculty.id}');
  debugPrint('name=${faculty.name}');
  debugPrint('profileImage=${describeFacultyTraceValue(faculty.profileImage)}');
  debugPrint('avatarUrl property=<not defined on FacultyModel>');
  debugPrint('toJson=${faculty.toJson()}');
}
