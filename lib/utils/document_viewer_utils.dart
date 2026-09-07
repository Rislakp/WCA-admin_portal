import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:universal_html/html.dart' as html;
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import '../core/constants/api_constants.dart';

class DocumentViewerUtils {
  /// Prepend backend base URL and uploads route for relative paths
  static String getFileUrl(String path) {
    final String p = path.trim();
    if (p.isEmpty) return '';

    if (p.startsWith('http://') ||
        p.startsWith('https://') ||
        p.startsWith('data:') ||
        p.startsWith('blob:')) {
      return p;
    }

    String cleanPath = p;
    if (cleanPath.startsWith('/')) {
      cleanPath = cleanPath.substring(1);
    }
    if (cleanPath.startsWith('uploads/')) {
      cleanPath = cleanPath.substring(8);
    }

    final String base = ApiConstants.baseUrl;
    final String uploadsBaseUrl = base.endsWith('/api')
        ? '${base.substring(0, base.length - 4)}/uploads'
        : 'https://homeopathybackend-1.onrender.com/uploads';

    return '$uploadsBaseUrl/$cleanPath';
  }

  /// Returns a formatted, fully-qualified URL for an attachment string.
  static String formatAttachmentUrl(String? rawUrl) {
    return getFileUrl(rawUrl ?? '');
  }

  /// Downloads a file directly using Dio and path_provider or opens browser download trigger.
  /// Saves file directly to device storage directory and notifies user.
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

    final String fileUrl = getFileUrl(urlStr);
    final String encodedUrl = Uri.encodeFull(fileUrl);

    final String resolvedFileName = (fileName != null && fileName.trim().isNotEmpty)
        ? fileName.trim()
        : (title != null && title.trim().isNotEmpty)
            ? '${title.trim().replaceAll(RegExp(r'[^\w\.-]'), '_')}.pdf'
            : urlStr.split('/').last.split('?').first;

    // Web Platform Downloading
    if (kIsWeb) {
      try {
        final anchor = html.AnchorElement(href: encodedUrl)
          ..target = '_blank'
          ..download = resolvedFileName;
        html.document.body?.children.add(anchor);
        anchor.click();
        anchor.remove();

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                "Downloading '$resolvedFileName'...",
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
        debugPrint("Web anchor download error: $e");
      }
    }

    // Native Mobile / Desktop Downloading using Dio & path_provider
    try {
      final dir = await getApplicationDocumentsDirectory();
      final savePath = '${dir.path}/$resolvedFileName';

      final dio = Dio();
      await dio.download(encodedUrl, savePath);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Downloaded successfully to: $savePath',
              style: GoogleFonts.inter(),
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
      }
      return;
    } catch (e) {
      debugPrint('Dio Download error: $e');
    }

    // Fallback: Launch external application mode or browser download
    final Uri? uri = Uri.tryParse(encodedUrl);
    if (uri != null && await canLaunchUrl(uri)) {
      try {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                "Initiated download for '$resolvedFileName'.",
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
      _showErrorSnackBar(context, "Could not open or download file: $encodedUrl");
    }
  }

  /// Opens a document, video, or attachment URL in an external browser or viewer.
  static Future<void> launchDocumentUrl(
    BuildContext context,
    String? rawUrl, {
    String? title,
  }) async {
    return downloadFile(context, rawUrl, title: title);
  }

  static void _showErrorSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: GoogleFonts.inter(),
        ),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
        width: 380,
      ),
    );
  }
}

/// Standalone helper function for constructing backend URLs
String getFileUrl(String path) => DocumentViewerUtils.getFileUrl(path);

