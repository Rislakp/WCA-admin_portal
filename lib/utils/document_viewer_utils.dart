import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:universal_html/html.dart' as html;

class DocumentViewerUtils {
  /// Opens a document, video, or attachment URL in an external browser or viewer.
  /// Validates empty state and shows SnackBar error handling.
  static Future<void> launchDocumentUrl(
    BuildContext context,
    String? rawUrl, {
    String? title,
  }) async {
    final String urlStr = (rawUrl ?? '').trim();

    if (urlStr.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            title != null
                ? "No document or media file attached to '$title'."
                : "No document or media file attached to this lesson.",
            style: GoogleFonts.inter(),
          ),
          backgroundColor: Colors.orange.shade800,
          behavior: SnackBarBehavior.floating,
          width: 380,
        ),
      );
      return;
    }

    String formattedUrl = urlStr;
    if (!formattedUrl.startsWith('http://') &&
        !formattedUrl.startsWith('https://') &&
        !formattedUrl.startsWith('data:') &&
        !formattedUrl.startsWith('blob:')) {
      formattedUrl = 'https://$formattedUrl';
    }

    final Uri? uri = Uri.tryParse(formattedUrl);

    // If running on Web platform, html.window.open is robust for PDF/video tabs
    if (kIsWeb) {
      try {
        html.window.open(formattedUrl, '_blank');
        return;
      } catch (e) {
        debugPrint("html.window.open failed: $e");
      }
    }

    if (uri != null && await canLaunchUrl(uri)) {
      try {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (e) {
        debugPrint("launchUrl exception: $e");
        if (context.mounted) {
          _showErrorSnackBar(context, formattedUrl);
        }
      }
    } else {
      if (context.mounted) {
        _showErrorSnackBar(context, formattedUrl);
      }
    }
  }

  static void _showErrorSnackBar(BuildContext context, String url) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          "Could not open document link: $url",
          style: GoogleFonts.inter(),
        ),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
        width: 380,
      ),
    );
  }
}
