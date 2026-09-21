import '../utils/document_viewer_utils.dart';

class ResourceModel {
  final String id;
  final String title;
  final String name;
  final String url;
  final int? size;
  final int? fileSize;
  final String? subtitle;
  final String? category;
  final String resourceType;
  final String mimeType;
  final String publicId;

  const ResourceModel({
    this.id = '',
    required this.title,
    required this.name,
    required this.url,
    this.size,
    this.fileSize,
    this.subtitle,
    this.category,
    this.resourceType = 'raw',
    this.mimeType = '',
    this.publicId = '',
  });

  /// Formats raw byte size into KB/MB/GB or falls back to category/'Resource Document' if size is 0 or null.
  String get formattedSize {
    final fallbackVal = category?.isNotEmpty == true && category != '0'
        ? category!
        : (subtitle?.isNotEmpty == true && subtitle != '0'
            ? subtitle!
            : 'Resource Document');
    return formatResourceSize(
      size ?? fileSize ?? (subtitle != null && subtitle != '0' ? subtitle : null),
      fallback: fallbackVal,
    );
  }

  factory ResourceModel.fromJson(Map<String, dynamic> json) {
    final rawSize = json['size'] ??
        json['fileSize'] ??
        json['file_size'] ??
        json['bytes'] ??
        json['sizeInBytes'];
    int? parsedSize;
    if (rawSize != null) {
      if (rawSize is num) {
        parsedSize = rawSize.toInt();
      } else if (rawSize is String) {
        parsedSize = int.tryParse(rawSize) ?? double.tryParse(rawSize)?.toInt();
      }
    }

    final rawTitle = (json['title'] ?? json['name'] ?? 'Resource').toString();
    final rawUrl = (json['url'] ??
            json['fileUrl'] ??
            json['documentUrl'] ??
            json['document_url'] ??
            json['secure_url'] ??
            json['secureUrl'] ??
            json['path'] ??
            '')
        .toString();

    final resolvedUrl = DocumentViewerUtils.resolveUrl(rawUrl);

    return ResourceModel(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      title: rawTitle,
      name: rawTitle,
      url: resolvedUrl,
      size: parsedSize,
      fileSize: parsedSize,
      subtitle: json['subtitle']?.toString(),
      category: json['category']?.toString(),
      resourceType: (json['resource_type'] ?? json['resourceType'] ?? 'raw').toString(),
      mimeType: (json['mimetype'] ?? json['mimeType'] ?? json['mime_type'] ?? '').toString(),
      publicId: (json['public_id'] ?? json['publicId'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'name': name,
      'url': url,
      'size': size,
      'fileSize': fileSize,
      'subtitle': subtitle,
      'category': category,
      'resource_type': resourceType,
      'mimetype': mimeType,
      'public_id': publicId,
    };
  }
}
