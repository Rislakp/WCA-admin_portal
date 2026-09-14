import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../services/auth_service.dart';
import '../../../../utils/document_viewer_utils.dart';

class PDFPreviewScreen extends StatefulWidget {
  final String pdfUrl;
  final String title;

  PDFPreviewScreen({
    super.key,
    required String pdfUrl,
    required this.title,
  }) : pdfUrl = getSafeFileUrl(pdfUrl);

  /// Helper to push this screen
  static void show(
    BuildContext context, {
    required String pdfUrl,
    required String title,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PDFPreviewScreen(
          // Safely resolve and URI-encode URL (spaces become %20, etc.)
          pdfUrl: getSafeFileUrl(pdfUrl),
          title: title,
        ),
      ),
    );
  }

  @override
  State<PDFPreviewScreen> createState() => _PDFPreviewScreenState();
}

class _PDFPreviewScreenState extends State<PDFPreviewScreen> {
  final GlobalKey<SfPdfViewerState> _pdfViewerKey = GlobalKey();
  String? _authToken;
  bool _isLoadingToken = true;

  @override
  void initState() {
    super.initState();
    _loadAuthToken();
  }

  Future<void> _loadAuthToken() async {
    final authService = AuthService();
    final token =
        await authService.getAdminToken() ?? await authService.getToken();
    if (!mounted) return;
    setState(() {
      _authToken = token;
      _isLoadingToken = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: Text(
          widget.title,
          style: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 1,
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.bookmark_rounded,
              color: AppColors.textMuted,
            ),
            onPressed: () {
              _pdfViewerKey.currentState?.openBookmarkView();
            },
            tooltip: 'Bookmarks',
          ),
          IconButton(
            icon: const Icon(Icons.zoom_in_rounded, color: AppColors.textMuted),
            onPressed: () {
              // Internal zooming is natively supported via double tap / pinch to zoom
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Pinch or double-tap to zoom in')),
              );
            },
            tooltip: 'Zoom In',
          ),
          IconButton(
            icon: const Icon(Icons.open_in_new_rounded, color: AppColors.textMuted),
            onPressed: () => openDocumentUrl(
              context,
              getSafeFileUrl(widget.pdfUrl),
              title: widget.title,
            ),
            tooltip: 'Open in Browser / External App',
          ),
          IconButton(
            icon: const Icon(Icons.download_rounded, color: AppColors.textMuted),
            onPressed: () => downloadDocument(
              context,
              getSafeFileUrl(widget.pdfUrl),
              title: widget.title,
            ),
            tooltip: 'Download PDF',
          ),
        ],
      ),
      body: _isLoadingToken
          ? const Center(child: CircularProgressIndicator())
          : SfPdfViewer.network(
              // getSafeFileUrl resolves + percent-encodes exactly once.
              getSafeFileUrl(widget.pdfUrl),
              headers: _authToken == null || _authToken!.isEmpty
                  ? null
                  : {'Authorization': 'Bearer $_authToken'},
              key: _pdfViewerKey,
              canShowScrollHead: false,
              canShowScrollStatus: false,
              onDocumentLoadFailed: (PdfDocumentLoadFailedDetails details) {
                debugPrint('PDF load failed: ${details.description}');
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Failed to load PDF: ${details.error}'),
                      backgroundColor: Colors.redAccent,
                      action: SnackBarAction(
                        label: 'Open in Browser',
                        textColor: Colors.white,
                        onPressed: () {
                          openDocumentUrl(
                            context,
                            widget.pdfUrl,
                            title: widget.title,
                          );
                        },
                      ),
                    ),
                  );
                }
              },
            ),
    );
  }
}
