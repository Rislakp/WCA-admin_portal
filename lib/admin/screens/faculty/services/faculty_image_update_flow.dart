import 'dart:math';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:homeopathy/admin/screens/faculty/model/faculty_model.dart';
import 'package:homeopathy/services/cloudinary_upload_service.dart';

typedef FacultyImageUploader =
    Future<CloudinaryAsset> Function({
      required PlatformFile file,
      required String folder,
      required String filenameOverride,
      required String publicIdOverride,
    });

typedef FacultyImageUpdater =
    Future<FacultyModel> Function({
      required String facultyId,
      required String? avatarUrl,
    });

/// Image selection state owned by one add/edit dialog instance.
class FacultyImageEditDraft {
  FacultyImageEditDraft({this.avatarUrl});

  PlatformFile? selectedFile;
  Uint8List? previewBytes;
  String? avatarUrl;

  void select(PlatformFile file) {
    selectedFile = file;
    previewBytes = file.bytes;
  }

  void clear() {
    selectedFile = null;
    previewBytes = null;
    // Empty string explicitly means remove in the existing Faculty API.
    avatarUrl = '';
  }
}

String createFacultyImageUploadId(String facultyId) {
  final safeFacultyId = facultyId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
  final random = Random.secure();
  // Use eight bounded nibbles instead of nextInt(1 << 32). Besides avoiding
  // integer-shift edge cases on web, this retains a 32-bit random suffix.
  final randomHex = List.generate(
    8,
    (_) => random.nextInt(16).toRadixString(16),
  ).join();
  return 'faculty_${safeFacultyId}_${DateTime.now().microsecondsSinceEpoch}_$randomHex';
}

/// Uploads the file owned by the current edit dialog and associates its URL
/// with that same Faculty ID. Dialogs pass their own selected file and URL;
/// this function holds no shared upload or image state.
Future<FacultyModel> uploadAndUpdateFacultyImage({
  required String facultyId,
  required PlatformFile? selectedFile,
  required String? existingAvatarUrl,
  required FacultyImageUploader upload,
  required FacultyImageUpdater update,
  String Function(String facultyId)? createUploadId,
}) async {
  debugPrint('[FACULTY IMAGE FLOW] START');
  debugPrint('facultyId=$facultyId');
  debugPrint('selectedFile=${selectedFile?.name ?? '(none)'}');
  debugPrint('existingAvatarUrl=${existingAvatarUrl ?? '(none)'}');
  debugPrint('removeAvatar=${existingAvatarUrl?.isEmpty == true}');
  var avatarUrl = existingAvatarUrl;

  if (selectedFile != null) {
    final originalName = selectedFile.name;
    final extension = originalName.contains('.')
        ? '.${originalName.split('.').last}'
        : '';
    debugPrint('[FACULTY UPDATE] Generating upload identity for $facultyId');
    final uploadId = (createUploadId ?? createFacultyImageUploadId)(facultyId);
    debugPrint('[FACULTY UPDATE] Upload identity: $uploadId');
    debugPrint('[FACULTY UPDATE] Starting Cloudinary upload');
    debugPrint('[FACULTY IMAGE FLOW] CALLING CLOUDINARY');
    final asset = await upload(
      file: selectedFile,
      folder: 'homeopathy/faculty/avatars',
      filenameOverride: '$uploadId$extension',
      publicIdOverride: uploadId,
    );
    debugPrint('[FACULTY UPDATE] Upload completed');
    debugPrint('[FACULTY UPDATE] secureUrl: ${asset.secureUrl}');
    debugPrint('[FACULTY IMAGE FLOW] CLOUDINARY COMPLETE');
    debugPrint('secureUrl=${asset.secureUrl}');
    debugPrint('publicId=${asset.publicId}');
    avatarUrl = asset.secureUrl.isNotEmpty ? asset.secureUrl : asset.url;
    if (avatarUrl.trim().isEmpty) {
      throw StateError('Image upload did not return a usable URL.');
    }
  }

  return update(facultyId: facultyId, avatarUrl: avatarUrl);
}
