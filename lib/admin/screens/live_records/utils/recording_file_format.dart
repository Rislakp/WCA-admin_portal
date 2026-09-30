String? recordingFileExtensionForMimeType(String mimeType) {
  switch (mimeType.split(';').first.trim().toLowerCase()) {
    case 'video/webm':
      return 'webm';
    case 'video/mp4':
      return 'mp4';
    case 'video/ogg':
      return 'ogv';
    default:
      return null;
  }
}

String? recordingUploadContentTypeForMimeType(String mimeType) {
  final containerMimeType = mimeType.split(';').first.trim().toLowerCase();
  return recordingFileExtensionForMimeType(mimeType) == null
      ? null
      : containerMimeType;
}
