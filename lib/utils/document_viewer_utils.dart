import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:universal_html/html.dart' as html;
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import '../core/constants/api_constants.dart';

class DocumentViewerUtils {
  static const _s3MediaPrefixes = <String>[
    'videos/',
    'images/',
    'pdfs/',
    'documents/',
    'attachments/',
    'live_records/',
    'reviews/',
    'unani_ranks/',
    'grand_mock_questions/',
  ];

  /// Resolves an actual persisted file reference for course lesson actions.
  /// S3 keys are authorized by the caller through the existing backend signer;
  /// legacy absolute URLs and /uploads paths continue to work unchanged.
  /// Display titles are never treated as storage locations.
  static Future<({String url, String fileName})> resolveStoredDocument({
    required Map<dynamic, dynamic> reference,
    required Future<String> Function(String key) signS3Key,
  }) async {
    String firstValue(Iterable<dynamic> values) {
      for (final value in values) {
        final text = value?.toString().trim() ?? '';
        if (text.isNotEmpty) return text;
      }
      return '';
    }

    final storageProvider = firstValue([
      reference['storageProvider'],
      reference['storage_provider'],
    ]).toLowerCase();
    final explicitKey = firstValue([
      reference['s3Key'],
      reference['videoS3Key'],
      reference['key'],
    ]);
    final rawUrl = firstValue([
      reference['download_url'],
      reference['downloadUrl'],
      reference['fileUrl'],
      reference['url'],
      reference['secure_url'],
      reference['secureUrl'],
      reference['documentUrl'],
      reference['document_url'],
      reference['pdfUrl'],
      reference['mediaUrlOrPath'],
      reference['mediaUrl'],
      reference['fileOrLink'],
      reference['videoUrl'],
      reference['path'],
      reference['file'],
      reference['uri'],
    ]);
    final title = firstValue([reference['title'], reference['name']]);
    final storedFileName = firstValue([
      reference['originalFileName'],
      reference['originalname'],
      reference['fileName'],
      reference['filename'],
    ]);

    final normalizedRawName = _fileNameFromReference(rawUrl);
    final parsed = Uri.tryParse(rawUrl);
    final isAbsolute = parsed?.hasScheme == true &&
        (parsed?.scheme == 'http' || parsed?.scheme == 'https');
    final isS3Url = parsed != null && _isS3Host(parsed.host);
    final isUploadsPath = rawUrl.startsWith('/uploads/') ||
        rawUrl.startsWith('uploads/') ||
        (parsed?.path.startsWith('/uploads/') ?? false);
    final hasFileExtension =
        RegExp(r'\.[a-zA-Z0-9]{1,10}$').hasMatch(normalizedRawName);
    final titleLooksLikeDisplayLabel = title.isNotEmpty &&
        (rawUrl == title || normalizedRawName == title) &&
        !RegExp(r'\.[a-zA-Z0-9]{1,10}$').hasMatch(normalizedRawName);
    if ((isAbsolute && !isS3Url) || isUploadsPath) {
      if (isUploadsPath && !hasFileExtension) {
        throw const FormatException(
          'The upload reference has no stored filename.',
        );
      }
      if (titleLooksLikeDisplayLabel) {
        throw const FormatException('No stored file location is available.');
      }
      final resolvedUrl = getSafeFileUrl(rawUrl);
      if (resolvedUrl.isEmpty) {
        throw const FormatException('The stored file location is invalid.');
      }
      return (
        url: resolvedUrl,
        fileName: storedFileName.isNotEmpty
            ? storedFileName
            : normalizedRawName,
      );
    }

    String? s3Key;
    if (explicitKey.isNotEmpty &&
        (storageProvider == 's3' || _looksLikeS3Key(explicitKey))) {
      s3Key = explicitKey;
    } else if (_looksLikeS3Key(rawUrl)) {
      s3Key = rawUrl;
    } else {
      final uri = Uri.tryParse(rawUrl);
      if (uri != null && _isS3Host(uri.host)) {
        final segments = uri.pathSegments;
        final prefixIndex = segments.indexWhere(
          (segment) => _s3MediaPrefixes.any(
            (prefix) => prefix.startsWith('$segment/'),
          ),
        );
        if (prefixIndex >= 0 && prefixIndex < segments.length - 1) {
          s3Key = segments.skip(prefixIndex).join('/');
        }
      }
    }

    if (isS3Url && s3Key == null) {
      throw const FormatException(
        'The S3 object is outside the supported media folders.',
      );
    }

    if (s3Key != null) {
      if (!_looksLikeS3Key(s3Key)) {
        throw const FormatException('The stored S3 file reference is invalid.');
      }
      final signedUrl = (await signS3Key(s3Key)).trim();
      if (signedUrl.isEmpty || Uri.tryParse(signedUrl)?.hasScheme != true) {
        throw const FormatException('The stored S3 file is unavailable.');
      }
      return (
        url: signedUrl,
        fileName: storedFileName.isNotEmpty
            ? storedFileName
            : _fileNameFromReference(s3Key),
      );
    }

    if (rawUrl.isEmpty || titleLooksLikeDisplayLabel) {
      throw const FormatException('No stored file location is available.');
    }
    if (isUploadsPath && !hasFileExtension) {
      throw const FormatException('The upload reference has no stored filename.');
    }
    final isLegacyFileName = !rawUrl.startsWith('/') &&
        !rawUrl.contains('/') &&
        RegExp(r'\.[a-zA-Z0-9]{1,10}$').hasMatch(rawUrl);
    if (!isAbsolute && !isUploadsPath && !isLegacyFileName) {
      throw const FormatException('The stored file location is invalid.');
    }

    final resolvedUrl = getSafeFileUrl(rawUrl);
    if (resolvedUrl.isEmpty) {
      throw const FormatException('The stored file location is invalid.');
    }
    return (
      url: resolvedUrl,
      fileName: storedFileName.isNotEmpty
          ? storedFileName
          : _fileNameFromReference(rawUrl),
    );
  }

  static bool _looksLikeS3Key(String value) =>
      _s3MediaPrefixes.any(value.startsWith) &&
      !value.contains('..') &&
      !value.contains('//') &&
      !value.contains('\\') &&
      !RegExp(r'[\r\n]').hasMatch(value);

  static bool _isS3Host(String host) =>
      host.toLowerCase().endsWith('.amazonaws.com') &&
      (host.toLowerCase().contains('.s3.') || host.toLowerCase().startsWith('s3.'));

  /// Whether [url] is an AWS S3 presigned URL or signed media URL.
  /// Presigned URLs contain cryptographic signatures (SigV4) in query parameters
  /// and must NEVER be decoded, re-encoded, or altered in any way.
  static bool isPresignedS3Url(String url) {
    final trimmed = url.trim();
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      return false;
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return false;
    if (_isS3Host(uri.host)) return true;
    return uri.queryParameters.containsKey('X-Amz-Signature') ||
        uri.queryParameters.containsKey('X-Amz-Algorithm') ||
        uri.queryParameters.containsKey('X-Amz-Credential') ||
        uri.queryParameters.containsKey('Signature') ||
        trimmed.contains('X-Amz-Signature=') ||
        trimmed.contains('X-Amz-Algorithm=');
  }

  /// Returns a sanitized URL for safe logging, stripping presigned query tokens/credentials.
  static String maskUrlForLogging(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return '';
    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.hasQuery) {
      return '${uri.scheme}://${uri.host}${uri.path}?[QUERY_PARAMS_HIDDEN]';
    }
    return trimmed;
  }

  static String _fileNameFromReference(String value) {
    final parsed = Uri.tryParse(value);
    final path = parsed?.path ?? value;
    final segments = path.split('/').where((part) => part.isNotEmpty).toList();
    final last = segments.isNotEmpty ? segments.last : '';
    try {
      return Uri.decodeComponent(last);
    } catch (_) {
      return last;
    }
  }

  /// Whether [url] is delivered directly by Cloudinary. Cloudinary assets are
  /// public delivery URLs and must not receive application auth headers.
  static bool isCloudinaryUrl(String url) {
    final host = Uri.tryParse(url.trim())?.host.toLowerCase();
    return host == 'res.cloudinary.com' ||
        host?.endsWith('.cloudinary.com') == true;
  }

  /// Safely resolves and URI-encodes the file URL so spaces and special characters
  /// are formatted as %20 for network requests.
  static String getSafeFileUrl(String url) {
    return sanitizeDocumentUrl(url);
  }

  /// Sanitizes, cleans, and normalizes a document URL for safe viewing/download.
  /// Resolves relative paths, ensures HTTPS for Cloudinary, avoids double encoding,
  /// and appends Cloudinary attachment flags if [forceDownload] is true.
  static String sanitizeDocumentUrl(
    String rawUrl, {
    bool forceDownload = false,
  }) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return '';

    if (isPresignedS3Url(trimmed)) {
      return trimmed;
    }

    String url = normalizeAndResolveUrl(trimmed);
    if (url.isEmpty) return '';

    if (isCloudinaryUrl(url) && url.startsWith('http://')) {
      url = url.replaceFirst('http://', 'https://');
    }

    if (forceDownload) {
      url = getDownloadUrl(url);
    }

    return url;
  }

  /// Returns Google Docs embedded preview URL for iframe rendering.
  static String getGoogleDocsIframeUrl(String rawUrl) {
    final sanitized = sanitizeDocumentUrl(rawUrl);
    if (sanitized.isEmpty) return '';
    return 'https://docs.google.com/gview?embedded=true&url=${Uri.encodeComponent(sanitized)}';
  }

  /// Checks if a file path, URL, or MIME type represents a modern Word document (.docx).
  static bool isDocx(String? pathOrUrl, {String? mimeType}) {
    final s = (pathOrUrl ?? '').toLowerCase().trim();
    final m = (mimeType ?? '').toLowerCase().trim();
    if (m == 'application/vnd.openxmlformats-officedocument.wordprocessingml.document') return true;
    final pathWithoutQuery = s.split('?').first.split('#').first;
    return pathWithoutQuery.endsWith('.docx');
  }

  /// Checks if a file path, URL, or MIME type represents a legacy binary Word document (.doc).
  static bool isLegacyDoc(String? pathOrUrl, {String? mimeType}) {
    if (isDocx(pathOrUrl, mimeType: mimeType)) return false;
    final s = (pathOrUrl ?? '').toLowerCase().trim();
    final m = (mimeType ?? '').toLowerCase().trim();
    if (m == 'application/msword') return true;
    final pathWithoutQuery = s.split('?').first.split('#').first;
    return pathWithoutQuery.endsWith('.doc');
  }

  /// Checks if a file path, URL, or MIME type is any Microsoft Word document (.docx or .doc).
  static bool isWordDocument(String? pathOrUrl, {String? mimeType}) {
    return isDocx(pathOrUrl, mimeType: mimeType) || isLegacyDoc(pathOrUrl, mimeType: mimeType);
  }

  /// Checks if a document is a PDF, explicitly excluding Word documents.
  static bool isPdf(String? pathOrUrl, {String? mimeType, String? url}) {
    if (isWordDocument(pathOrUrl, mimeType: mimeType)) return false;
    if (url != null && isWordDocument(url, mimeType: mimeType)) return false;
    final s = (pathOrUrl ?? '').toLowerCase().trim();
    final m = (mimeType ?? '').toLowerCase().trim();
    final u = (url ?? '').toLowerCase().trim();
    if (m.contains('pdf')) return true;
    final pathWithoutQuery = s.split('?').first.split('#').first;
    if (pathWithoutQuery.endsWith('.pdf')) return true;
    if (u.isNotEmpty) {
      final urlWithoutQuery = u.split('?').first.split('#').first;
      if (urlWithoutQuery.endsWith('.pdf')) return true;
    }
    return false;
  }

  /// Prepend backend base URL and uploads route for relative paths, safely encoded
  static String getFileUrl(String path) {
    return getSafeFileUrl(path);
  }

  /// Opens a sanitized document directly in the browser or external viewer.
  ///
  /// Web uses the requested browser target without creating an in-app viewer;
  /// native platforms delegate to the system URL handler.
  static Future<void> openInNewWindow(
    String rawUrl, {
    String target = '_blank',
  }) async {
    final sanitizedUrl = isPresignedS3Url(rawUrl)
        ? rawUrl.trim()
        : sanitizeDocumentUrl(rawUrl);
    if (sanitizedUrl.isEmpty) return;

    if (kIsWeb) {
      try {
        html.window.open(sanitizedUrl, target);
        return;
      } catch (e) {
        debugPrint('Web document preview error: $e');
        try {
          final anchor = html.AnchorElement(href: sanitizedUrl)
            ..target = target
            ..rel = 'noopener noreferrer';
          html.document.body?.children.add(anchor);
          anchor.click();
          anchor.remove();
          return;
        } catch (_) {}
      }
    }

    final uri = Uri.tryParse(sanitizedUrl);
    if (uri != null) {
      try {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (e) {
        debugPrint('External document preview error: $e');
      }
    }
  }

  /// Builds the full URL for opening the Word preview interface in a dedicated browser tab.
  /// Also mirrors parameters in localStorage for instant retrieval across browser tabs.
  static String buildWordPreviewTabUrl({
    required String url,
    required String title,
    String fileName = '',
    String mimeType = '',
    String downloadUrl = '',
    bool isLegacyDoc = false,
    String? s3Key,
    String? courseId,
  }) {
    final queryParams = <String, String>{
      'url': url,
      'title': title,
      if (fileName.isNotEmpty) 'fileName': fileName,
      if (mimeType.isNotEmpty) 'mimeType': mimeType,
      if (downloadUrl.isNotEmpty) 'downloadUrl': downloadUrl,
      'isLegacyDoc': isLegacyDoc ? 'true' : 'false',
      if (s3Key != null && s3Key.isNotEmpty) 's3Key': s3Key,
      if (courseId != null && courseId.isNotEmpty) 'courseId': courseId,
    };

    if (kIsWeb) {
      try {
        html.window.localStorage['active_word_preview'] = jsonEncode(queryParams);
      } catch (_) {}
      final origin = html.window.location.origin;
      final pathname = html.window.location.pathname;
      final uri = Uri(
        path: '/word-preview',
        queryParameters: queryParams,
      );
      return '$origin$pathname#${uri.toString()}';
    }

    final uri = Uri(path: '/word-preview', queryParameters: queryParams);
    return uri.toString();
  }

  /// Converts a backend-relative media path into an absolute URL.
  ///
  /// Handles these cases robustly:
  ///  - Already-absolute URLs (http/https/blob/data) — returned as-is.
  ///  - Accidental markdown link syntax `[text](url)` — inner URL is extracted.
  ///  - Relative paths with or without a leading slash or `uploads/` prefix.
  static String resolveUrl(String path) {
    String p = path.trim();
    if (p.isEmpty) return '';

    // Strip accidental markdown link wrapper: [label](url) → url
    final mdMatch = RegExp(r'^\[.*?\]\((.+?)\)$').firstMatch(p);
    if (mdMatch != null) {
      p = mdMatch.group(1)!.trim();
    }

    // Normalize protocol-relative or scheme-less Cloudinary URLs
    if (p.startsWith('//res.cloudinary.com')) {
      p = 'https:$p';
    } else if (p.startsWith('res.cloudinary.com')) {
      p = 'https://$p';
    } else if (p.startsWith('http://res.cloudinary.com')) {
      p = p.replaceFirst('http://', 'https://');
    }

    // If URL points to localhost or 127.0.0.1, extract path and route to backend
    if (p.contains('localhost') || p.contains('127.0.0.1')) {
      try {
        final uri = Uri.parse(p.startsWith('http') ? p : 'http://$p');
        p = uri.path;
      } catch (_) {
        p = p.replaceFirst(RegExp(r'^(https?://)?[^/]+'), '');
      }
    }

    if (p.startsWith('http://') ||
        p.startsWith('https://') ||
        p.startsWith('data:') ||
        p.startsWith('blob:')) {
      if (isPresignedS3Url(p)) return p;
      return p.replaceAll(' ', '%20');
    }

    String origin = 'https://homeopathybackend-1.onrender.com';
    try {
      final baseUri = Uri.parse(ApiConstants.baseUrl);
      if (baseUri.scheme.isNotEmpty &&
          baseUri.authority.isNotEmpty &&
          !baseUri.authority.contains('localhost') &&
          !baseUri.authority.contains('127.0.0.1')) {
        origin = '${baseUri.scheme}://${baseUri.authority}';
      }
    } catch (_) {}

    final relativePath = p.startsWith('/')
        ? p
        : p.startsWith('uploads/')
        ? '/$p'
        : '/uploads/$p';
    return '$origin$relativePath';
  }

  /// Extracts a video object key from an S3 key or S3 object URL. This returns
  /// only the key; private media must be authorized by the backend before use.
  static String? extractS3VideoKey(String? reference) {
    final value = reference?.trim() ?? '';
    if (value.isEmpty) return null;
    if (_s3MediaPrefixes.any(value.startsWith)) {
      return value;
    }

    final uri = Uri.tryParse(value);
    if (uri == null || !uri.hasScheme) {
      if (!value.startsWith('http://') &&
          !value.startsWith('https://') &&
          !value.startsWith('/') &&
          value.contains('/')) {
        return value;
      }
      return null;
    }
    final host = uri.host.toLowerCase();
    final isS3Host = _isS3Host(host);
    if (!isS3Host) return null;

    final segments = uri.pathSegments;
    final prefixIndex = segments.indexWhere(
      (s) => _s3MediaPrefixes.any((prefix) => prefix.startsWith('$s/')),
    );
    if (prefixIndex >= 0 && prefixIndex < segments.length) {
      return segments.skip(prefixIndex).join('/');
    }
    if (segments.isNotEmpty) {
      return segments.join('/');
    }
    return null;
  }

  /// Extracts any S3 object key from an S3 reference or URL.
  static String? extractS3Key(String? reference) => extractS3VideoKey(reference);

  /// Resolves a raw path to an absolute URL without altering signed parameters.
  /// Preserves presigned S3 URLs exactly as received from the backend.
  static String normalizeAndResolveUrl(String path) {
    final resolved = resolveUrl(path);
    if (resolved.isEmpty) return '';
    return resolved;
  }

  /// Returns a formatted, fully-qualified URL for an attachment string.
  static String formatAttachmentUrl(String? rawUrl) {
    return getFileUrl(rawUrl ?? '');
  }

  /// Downloads a file with real-time progress feedback.
  /// - Web: triggers a browser anchor download immediately.
  /// - Native: uses Dio with onReceiveProgress to update a persistent SnackBar.
  static Future<void> downloadFile(
    BuildContext context,
    String? rawUrl, {
    String? fileName,
    String? title,
  }) async {
    final String urlStr = (rawUrl ?? '').trim();
    if (urlStr.isEmpty) {
      _showErrorSnackBar(
        context,
        title != null
            ? "No document attached to '$title'."
            : "No document attached to download.",
      );
      return;
    }

    final String trimmed = urlStr;
    final String fileUrl = isPresignedS3Url(trimmed)
        ? trimmed
        : getSafeFileUrl(getDownloadUrl(trimmed));

    final String encodedUrl = fileUrl;

    final String resolvedFileName =
        (fileName != null && fileName.trim().isNotEmpty)
        ? fileName.trim()
        : (title != null && title.trim().isNotEmpty)
        ? '${title.trim().replaceAll(RegExp(r'[^\w\.-]'), '_')}.pdf'
        : urlStr.split('/').last.split('?').first;

    // ── WEB ──────────────────────────────────────────────────────────────────
    if (kIsWeb) {
      try {
        // Show "downloading" feedback immediately
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      "Downloading '$resolvedFileName'...",
                      style: GoogleFonts.inter(),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              backgroundColor: const Color(0xFF1E293B),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 8),
            ),
          );
        }

        // Helper: fallback to window.open or anchor click so the
        // browser's native download manager handles the save.
        void webFallbackDownload() {
          debugPrint(
            "Web download: falling back to direct browser download for: $resolvedFileName",
          );
          try {
            html.window.open(encodedUrl, '_blank');
          } catch (_) {
            try {
              final anchor = html.AnchorElement(href: encodedUrl)
                ..download = resolvedFileName
                ..target = '_blank'
                ..rel = 'noopener noreferrer';
              html.document.body?.children.add(anchor);
              anchor.click();
              anchor.remove();
            } catch (_) {}
          }
          if (context.mounted) {
            ScaffoldMessenger.of(context).clearSnackBars();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Row(
                  children: [
                    const Icon(
                      Icons.download_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        "Download started for '$resolvedFileName'.",
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                backgroundColor: const Color(0xFF1E293B),
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 3),
              ),
            );
          }
        }

        // Fetch bytes via XMLHttpRequest to bypass cross-origin anchor limitations.
        // If the XHR fails (common for CORS-restricted Cloudinary URLs), we
        // automatically fall back to window.open with the fl_attachment URL.
        final request = html.HttpRequest();
        request.open('GET', encodedUrl, async: true);
        request.responseType = 'blob';

        request.onLoad.listen((_) {
          if (request.status == 200 || request.status == 0) {
            try {
              final blob = request.response as html.Blob;
              final blobUrl = html.Url.createObjectUrlFromBlob(blob);
              final anchor = html.AnchorElement(href: blobUrl)
                ..download = resolvedFileName;
              html.document.body?.children.add(anchor);
              anchor.click();
              anchor.remove();
              html.Url.revokeObjectUrl(blobUrl);

              if (context.mounted) {
                ScaffoldMessenger.of(context).clearSnackBars();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Row(
                      children: [
                        const Icon(
                          Icons.check_circle_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            "'$resolvedFileName' downloaded successfully!",
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    backgroundColor: const Color(0xFF10B981),
                    behavior: SnackBarBehavior.floating,
                    duration: const Duration(seconds: 3),
                  ),
                );
              }
            } catch (e) {
              debugPrint("Web blob anchor error: $e");
              webFallbackDownload();
            }
          } else {
            debugPrint(
              "Web download HTTP error: ${request.status} ${request.statusText}",
            );
            // HTTP error — fall back to window.open / anchor download
            webFallbackDownload();
          }
        });

        request.onError.listen((_) {
          debugPrint("Web download CORS/network error — using fallback");
          // CORS or network error — fall back to direct download
          webFallbackDownload();
        });

        request.send();
        return;
      } catch (e) {
        debugPrint("Web blob download error: $e");
        try {
          html.window.open(encodedUrl, '_blank');
        } catch (_) {
          try {
            final anchor = html.AnchorElement(href: encodedUrl)
              ..download = resolvedFileName
              ..target = '_blank'
              ..rel = 'noopener noreferrer';
            html.document.body?.children.add(anchor);
            anchor.click();
            anchor.remove();
          } catch (_) {}
        }
        if (context.mounted) {
          ScaffoldMessenger.of(context).clearSnackBars();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(
                    Icons.download_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      "Download started for '$resolvedFileName'.",
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              backgroundColor: const Color(0xFF1E293B),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 3),
            ),
          );
        }
        return;
      }
    }

    // ── NATIVE (Mobile / Desktop) ────────────────────────────────────────────
    try {
      // Resolve the best save directory
      dynamic saveDir;
      try {
        saveDir = await getDownloadsDirectory();
      } catch (_) {}
      saveDir ??= await getApplicationDocumentsDirectory();

      final savePath = '${saveDir.path}/$resolvedFileName';

      // Progress notifier — updated on each chunk received
      final progressNotifier = ValueNotifier<double>(0.0);

      if (!context.mounted) return;
      // Show a persistent progress SnackBar
      final messengerState = ScaffoldMessenger.of(context);
      messengerState.showSnackBar(
        SnackBar(
          duration: const Duration(minutes: 5), // dismissed manually
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF1E293B),
          content: ValueListenableBuilder<double>(
            valueListenable: progressNotifier,
            builder: (_, progress, _) {
              final pct = (progress * 100).toStringAsFixed(0);
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.download_rounded,
                        color: Colors.white70,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Downloading $resolvedFileName...',
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 13,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        '$pct%',
                        style: GoogleFonts.inter(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: progress > 0 ? progress : null,
                      backgroundColor: Colors.white24,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Color(0xFF10B981),
                      ),
                      minHeight: 4,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      );

      final dio = Dio();
      await dio.download(
        encodedUrl,
        savePath,
        onReceiveProgress: (received, total) {
          if (total > 0) {
            progressNotifier.value = received / total;
          }
        },
      );

      messengerState.hideCurrentSnackBar();
      progressNotifier.dispose();

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  color: Colors.white,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        "'$resolvedFileName' downloaded!",
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        savePath,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: Colors.white70,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 4),
          ),
        );
      }
      return;
    } catch (e) {
      debugPrint('Dio Download error: $e');
    }

    // ── FALLBACK: open in external browser ───────────────────────────────────
    final Uri? uri = Uri.tryParse(encodedUrl);
    if (uri != null && await canLaunchUrl(uri)) {
      try {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                "Opened '$resolvedFileName' in browser.",
                style: GoogleFonts.inter(),
              ),
              backgroundColor: const Color(0xFF1E293B),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 2),
            ),
          );
        }
        return;
      } catch (e) {
        debugPrint("launchUrl download error: $e");
      }
    }

    if (context.mounted) {
      _showErrorSnackBar(
        context,
        "Could not download file: ${maskUrlForLogging(encodedUrl)}",
      );
    }
  }

  /// Opens a document URL in an external browser or viewer (view-only, no force-download).
  static Future<void> launchDocumentUrl(
    BuildContext context,
    String? rawUrl, {
    String? title,
    WebTabHandler? tabHandler,
  }) async {
    final String urlStr = (rawUrl ?? '').trim();
    if (urlStr.isEmpty) {
      tabHandler?.close();
      if (context.mounted) {
        _showErrorSnackBar(
          context,
          title != null && title.trim().isNotEmpty
              ? "No URL available to open '$title'."
              : "No URL available to open.",
        );
      }
      return;
    }
    final String fileUrl = isPresignedS3Url(urlStr)
        ? urlStr
        : getSafeFileUrl(urlStr);
    if (fileUrl.trim().isEmpty) {
      tabHandler?.close();
      if (context.mounted) {
        _showErrorSnackBar(
          context,
          title != null && title.trim().isNotEmpty
              ? "Invalid document URL for '$title'."
              : "Invalid document URL.",
        );
      }
      return;
    }

    if (tabHandler != null) {
      tabHandler.navigate(fileUrl);
      return;
    }

    if (kIsWeb) {
      try {
        html.window.open(fileUrl, '_blank');
        return;
      } catch (e) {
        debugPrint('Web document preview error: $e');
        try {
          final anchor = html.AnchorElement(href: fileUrl)
            ..target = '_blank'
            ..rel = 'noopener noreferrer';
          html.document.body?.children.add(anchor);
          anchor.click();
          anchor.remove();
          return;
        } catch (_) {}
      }
    }

    final Uri? uri = isPresignedS3Url(fileUrl)
        ? Uri.tryParse(fileUrl)
        : Uri.tryParse(Uri.encodeFull(fileUrl));
    if (uri != null) {
      try {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return;
      } catch (e) {
        debugPrint("launchUrl document error: $e");
      }
    }
    if (context.mounted) {
      _showErrorSnackBar(
        context,
        "Could not open: ${maskUrlForLogging(fileUrl)}",
      );
    }
  }

  static void _showErrorSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: GoogleFonts.inter()),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
        width: 380,
      ),
    );
  }
  /// Checks whether a URL or string points to a media/recording file, S3 bucket,
  /// or CloudFront distribution, and therefore is NOT a live meeting link.
  static bool isMediaOrRecordingUrl(dynamic url) {
    if (url == null) return false;
    final s = url.toString().trim().toLowerCase();
    if (s.isEmpty) return false;

    final cleanPath = s.split('?').first;
    if (cleanPath.endsWith('.mp4') ||
        cleanPath.endsWith('.webm') ||
        cleanPath.endsWith('.m4v') ||
        cleanPath.endsWith('.mov') ||
        cleanPath.endsWith('.avi') ||
        cleanPath.endsWith('.mkv') ||
        cleanPath.endsWith('.pdf') ||
        cleanPath.endsWith('.docx') ||
        cleanPath.endsWith('.doc')) {
      return true;
    }

    if (s.contains('s3.amazonaws.com') ||
        s.contains('whitecoat-media-prod') ||
        s.contains('media.whitecoat.academy') ||
        s.contains('/videos/') ||
        s.contains('/pdfs/') ||
        s.contains('/recordings/') ||
        s.contains('cloudinary.com/video') ||
        s.contains('res.cloudinary.com')) {
      return true;
    }

    return false;
  }

  /// Checks whether an S3 key points to an actual video file (e.g. videos/... or .mp4/.webm)
  /// and is not an arbitrary slug (such as a meeting link path) or document.
  static bool isValidVideoS3Key(dynamic s3Key) {
    if (s3Key == null) return false;
    final k = s3Key.toString().trim().toLowerCase();
    if (k.isEmpty) return false;
    final clean = k.split('?').first;
    if (clean.endsWith('.pdf') ||
        clean.endsWith('.docx') ||
        clean.endsWith('.doc')) {
      return false;
    }
    return clean.startsWith('videos/') ||
        clean.endsWith('.mp4') ||
        clean.endsWith('.webm') ||
        clean.endsWith('.m4v') ||
        clean.endsWith('.mov') ||
        clean.endsWith('.avi') ||
        clean.endsWith('.mkv');
  }

  /// Checks if a given string or URL represents a live meeting or web conference link
  /// (e.g. Google Meet, Zoom, Microsoft Teams, Webex, Jitsi, Chime).
  static bool isMeetingUrl(dynamic url) {
    if (url == null) return false;
    final s = url.toString().trim().toLowerCase();
    if (s.isEmpty) return false;

    // A media file or S3/CloudFront recording URL is never a live meeting link
    if (isMediaOrRecordingUrl(s)) return false;

    return s.contains('meet.google.com') ||
        s.contains('tel.meet') ||
        s.contains('zoom.us') ||
        s.contains('teams.microsoft.com') ||
        s.contains('webex.com') ||
        s.contains('gotomeeting.com') ||
        s.contains('chime.aws') ||
        s.contains('meet.jit.si');
  }

  /// Validates whether a resource map or string represents an actual, non-empty media or document item.
  /// Returns false for empty maps, blank URLs, and live meeting links.
  static bool hasValidResourceContent(dynamic resource, {String? meetingUrl}) {
    if (resource == null) return false;
    if (resource is String) {
      final s = resource.trim();
      if (s.isEmpty) return false;
      if (isMeetingUrl(s)) return false;
      if (meetingUrl != null &&
          meetingUrl.trim().isNotEmpty &&
          s == meetingUrl.trim()) {
        return false;
      }
      return true;
    }
    if (resource is Map) {
      final s3Key = (resource['s3Key'] ?? resource['key'])?.toString().trim();
      if (s3Key != null && s3Key.isNotEmpty) {
        if (isMeetingUrl(s3Key)) return false;
        if (meetingUrl != null &&
            meetingUrl.trim().isNotEmpty &&
            (meetingUrl.trim() == s3Key || meetingUrl.contains(s3Key))) {
          return false;
        }
        return true;
      }
      final pubId = (resource['public_id'] ?? resource['publicId'])
          ?.toString()
          .trim();
      if (pubId != null && pubId.isNotEmpty) return true;
      final rawUrl = (resource['fileUrl'] ??
              resource['url'] ??
              resource['secure_url'] ??
              resource['secureUrl'] ??
              resource['documentUrl'] ??
              resource['document_url'] ??
              resource['pdfUrl'] ??
              resource['videoUrl'] ??
              resource['path'] ??
              '')
          .toString()
          .trim();
      if (rawUrl.isEmpty) return false;
      if (isMeetingUrl(rawUrl)) return false;
      if (meetingUrl != null &&
          meetingUrl.trim().isNotEmpty &&
          rawUrl == meetingUrl.trim()) {
        return false;
      }
      final itemMeeting = (resource['meetingUrl'] ??
              resource['liveLink'] ??
              resource['meetingLink'] ??
              '')
          .toString()
          .trim();
      if (itemMeeting.isNotEmpty && rawUrl == itemMeeting) return false;
      return true;
    }
    return false;
  }
}

/// ─── Top-level convenience aliases ──────────────────────────────────────────
/// These let you call the utilities with a simple function call anywhere in
/// the app without spelling out `DocumentViewerUtils.` each time.

/// Constructs a fully-qualified backend URL from any raw path.
String getFileUrl(String path) => DocumentViewerUtils.getFileUrl(path);

/// Resolves + strips markdown wrappers. Returns an absolute URL or ''.
String resolveUrl(String url) => DocumentViewerUtils.resolveUrl(url);

/// Resolves AND percent-encodes exactly once (no double-encoding).
String normalizeAndResolveUrl(String url) =>
    DocumentViewerUtils.normalizeAndResolveUrl(url);

/// Safely resolves and fully URI-encodes any file path / URL.
String getSafeFileUrl(String url) => DocumentViewerUtils.getSafeFileUrl(url);

/// Sanitizes, cleans, and normalizes a document URL for safe viewing/download.
String sanitizeDocumentUrl(String url, {bool forceDownload = false}) =>
    DocumentViewerUtils.sanitizeDocumentUrl(url, forceDownload: forceDownload);

/// Returns Google Docs embedded preview URL for iframe rendering.
String getGoogleDocsIframeUrl(String url) =>
    DocumentViewerUtils.getGoogleDocsIframeUrl(url);

/// Opens a document for **preview** (view-only, no force-download).
/// On web: opens in a new browser tab via [html.window.open].
/// On native: opens via [url_launcher] in an external app / browser.
Future<void> openDocumentUrl(
  BuildContext context,
  String? rawUrl, {
  String? title,
}) => DocumentViewerUtils.launchDocumentUrl(context, rawUrl, title: title);

/// Downloads a document with progress feedback.
Future<void> downloadDocument(
  BuildContext context,
  String? rawUrl, {
  String? fileName,
  String? title,
}) => DocumentViewerUtils.downloadFile(
  context,
  rawUrl,
  fileName: fileName,
  title: title,
);

// ─── Document URL helpers ─────────────────────────────────────────────────────

/// Extracts the best available URL from a raw document/attachment map or object.
///
/// Priority order: `fileUrl` → `url` → `secure_url` → `secureUrl` → `documentUrl` → `document_url` → `pdfUrl` → `mediaUrlOrPath` → `mediaUrl` → `fileOrLink` → `videoUrl` → `path` → `file` → `uri`
///
/// Returns the first non-empty value, or an empty string if none is found.
/// Never returns a live class meeting URL.
String getDocumentUrl(dynamic document) {
  if (document == null) return '';
  if (document is String) {
    final s = document.trim();
    if (DocumentViewerUtils.isMeetingUrl(s)) return '';
    return s;
  }
  if (document is Map) {
    final explicitMeeting = (document['meetingUrl'] ??
            document['liveLink'] ??
            document['meetingLink'] ??
            '')
        .toString()
        .trim();
    final candidates = [
      document['fileUrl'],
      document['url'],
      document['secure_url'],
      document['secureUrl'],
      document['documentUrl'],
      document['document_url'],
      document['pdfUrl'],
      document['mediaUrlOrPath'],
      document['mediaUrl'],
      document['fileOrLink'],
      document['videoUrl'],
      document['path'],
      document['file'],
      document['uri'],
    ];
    for (final v in candidates) {
      if (v != null && v.toString().trim().isNotEmpty) {
        final str = v.toString().trim();
        if (DocumentViewerUtils.isMeetingUrl(str)) continue;
        if (explicitMeeting.isNotEmpty && str == explicitMeeting) continue;
        return str;
      }
    }
  }
  return '';
}

/// Returns a backend-provided download URL when available, otherwise derives
/// the Cloudinary attachment URL from the normal delivery URL.
String getDocumentDownloadUrl(dynamic document) {
  if (document is Map) {
    final candidates = [
      document['download_url'],
      document['downloadUrl'],
      document['fileUrl'],
      document['url'],
      document['secure_url'],
      document['secureUrl'],
      document['documentUrl'],
      document['document_url'],
      document['pdfUrl'],
      document['path'],
    ];
    for (final value in candidates) {
      if (value != null && value.toString().trim().isNotEmpty) {
        return getSafeFileUrl(value.toString().trim());
      }
    }
  }
  final docUrl = getDocumentUrl(document);
  return docUrl.isNotEmpty ? getDownloadUrl(docUrl) : '';
}

/// Converts a Cloudinary URL to a force-download variant using the
/// `fl_attachment` transformation flag.
///
/// For Cloudinary `raw/upload` URLs:
///   `https://res.cloudinary.com/cloud/raw/upload/v.../file.pdf`
///   → `https://res.cloudinary.com/cloud/raw/upload/fl_attachment/v.../file.pdf`
///
/// For non-Cloudinary or already-transformed URLs, returns the URL unchanged.
String getDownloadUrl(String url) {
  final u = url.trim();
  if (u.isEmpty) return u;

  // Only transform Cloudinary URLs
  if (!u.contains('res.cloudinary.com')) return u;

  // Already has fl_attachment — don't double-insert
  if (u.contains('fl_attachment')) return u;

  // Insert fl_attachment after the upload keyword
  // Handles: /raw/upload/, /image/upload/, /video/upload/
  final uploadPattern = RegExp(r'/(raw|image|video|auto)/upload/');
  final match = uploadPattern.firstMatch(u);
  if (match != null) {
    final insertPoint = match.end;
    return '${u.substring(0, insertPoint)}fl_attachment/${u.substring(insertPoint)}';
  }

  return u;
}

/// Utility to format raw bytes / numeric size into a human-readable file size string (KB/MB/GB).
/// If rawSize is null, 0, "0", empty, or 0-byte, returns [fallback] (e.g. 'PDF Document').
String formatResourceSize(dynamic rawSize, {String fallback = 'Document'}) {
  if (rawSize == null) return fallback;

  num? bytes;
  if (rawSize is num) {
    bytes = rawSize;
  } else if (rawSize is String) {
    final trimmed = rawSize.trim();
    if (trimmed == '0' ||
        trimmed == '0.0' ||
        trimmed == '0 B' ||
        trimmed == '0 MB' ||
        trimmed.isEmpty) {
      return fallback;
    }
    final parsed = num.tryParse(trimmed);
    if (parsed != null) {
      bytes = parsed;
    } else {
      // It's already a non-numeric formatted string (e.g., "1.5 MB", "12 Pages", "PDF Document")
      return trimmed;
    }
  }

  if (bytes == null || bytes <= 0) {
    return fallback;
  }

  if (bytes < 1024) {
    return '$bytes B';
  } else if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  } else if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  } else {
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }
}

/// A lightweight tab controller to preserve user gesture activation and bypass browser popup blockers.
///
/// On web: [WebTabHandler.create] synchronously opens a tab directly within the user's click interaction.
/// Once asynchronous file/URL resolution completes, [navigate] points the new tab to the target URL.
/// If an error occurs during resolution, [close] cleanly closes the tab.
/// On native platforms: no-op wrapper that safely delegates to [DocumentViewerUtils.openInNewWindow].
class WebTabHandler {
  final dynamic _window;

  const WebTabHandler._(this._window);

  /// Synchronously opens a new browser tab within a user gesture.
  static WebTabHandler create({String initialUrl = 'about:blank'}) {
    if (kIsWeb) {
      try {
        final win = html.window.open(initialUrl, '_blank');
        return WebTabHandler._(win);
      } catch (e) {
        debugPrint('WebTabHandler popup creation error: $e');
      }
    }
    return const WebTabHandler._(null);
  }

  /// Navigates the open tab to the target [url].
  void navigate(String url) {
    final sanitized = DocumentViewerUtils.isPresignedS3Url(url)
        ? url.trim()
        : DocumentViewerUtils.sanitizeDocumentUrl(url);
    if (sanitized.isEmpty) return;

    if (kIsWeb && _window != null) {
      try {
        _window.location.href = sanitized;
        return;
      } catch (e) {
        debugPrint('WebTabHandler navigation error: $e');
      }
    }
    // Fallback if popup handle was blocked or unavailable
    DocumentViewerUtils.openInNewWindow(sanitized, target: '_blank');
  }

  /// Closes the popup tab if an error occurred during preparation.
  void close() {
    if (kIsWeb && _window != null) {
      try {
        _window.close();
      } catch (_) {}
    }
  }
}
