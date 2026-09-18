import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:universal_html/html.dart' as html;
import '../../../../core/theme/app_colors.dart';
import '../../../../services/auth_service.dart';
import '../../../../utils/document_viewer_utils.dart';

class PDFPreviewScreen extends StatefulWidget {
  final String pdfUrl;
  final String title;
  final String mimeType;
  final String resourceType;
  final String publicId;
  final String downloadUrl;

  PDFPreviewScreen({
    super.key,
    required String pdfUrl,
    required this.title,
    this.mimeType = '',
    this.resourceType = '',
    this.publicId = '',
    this.downloadUrl = '',
  }) : pdfUrl = getSafeFileUrl(pdfUrl);

  static void show(
    BuildContext context, {
    required String pdfUrl,
    required String title,
    String mimeType = '',
    String resourceType = '',
    String publicId = '',
    String downloadUrl = '',
  }) {
    final resolved = getSafeFileUrl(pdfUrl);
    debugPrint('');
    debugPrint('========== DOCUMENT PREVIEW ==========');
    debugPrint('Title        : $title');
    debugPrint('URL          : $resolved');
    debugPrint(
      'MIME         : ${mimeType.isNotEmpty ? mimeType : "(unknown)"}',
    );
    debugPrint(
      'Resource Type: ${resourceType.isNotEmpty ? resourceType : "(unknown)"}',
    );
    debugPrint(
      'Public ID    : ${publicId.isNotEmpty ? publicId : "(unknown)"}',
    );
    debugPrint('======================================');

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PDFPreviewScreen(
          pdfUrl: resolved,
          title: title,
          mimeType: mimeType,
          resourceType: resourceType,
          publicId: publicId,
          downloadUrl: downloadUrl,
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
  bool _loadFailed = false;
  String _failureReason = '';

  @override
  void initState() {
    super.initState();
    _loadAuthToken();
  }

  Future<void> _loadAuthToken() async {
    // A Cloudinary delivery URL is a different origin. Adding our admin token
    // forces a CORS preflight which Cloudinary does not accept for PDF bytes.
    if (DocumentViewerUtils.isCloudinaryUrl(widget.pdfUrl)) {
      if (mounted) {
        setState(() => _isLoadingToken = false);
      }
      return;
    }

    final authService = AuthService();
    final token =
        await authService.getAdminToken() ?? await authService.getToken();
    if (!mounted) return;
    setState(() {
      _authToken = token;
      _isLoadingToken = false;
    });
  }

  void _onLoadFailed(PdfDocumentLoadFailedDetails details) {
    debugPrint('[DocumentPreview] Load FAILED');
    debugPrint('  title=${widget.title}');
    debugPrint('  url=${widget.pdfUrl}');
    debugPrint('  mimeType=${widget.mimeType}');
    debugPrint('  resourceType=${widget.resourceType}');
    debugPrint('  error=${details.error}');
    debugPrint('  description=${details.description}');
    if (mounted) {
      setState(() {
        _loadFailed = true;
        _failureReason = details.description.isNotEmpty
            ? details.description
            : details.error.toString();
      });
    }
  }

  void _openInNewTab() {
    final url = widget.pdfUrl;
    if (kIsWeb) {
      html.window.open(url, '_blank');
    } else {
      openDocumentUrl(context, url, title: widget.title);
    }
  }

  void _download() {
    final fileName = widget.title.isNotEmpty ? widget.title : 'document.pdf';
    downloadDocument(
      context,
      widget.downloadUrl.isNotEmpty ? widget.downloadUrl : widget.pdfUrl,
      fileName: fileName,
      title: widget.title,
    );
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
          if (!_loadFailed)
            IconButton(
              icon: const Icon(
                Icons.bookmark_rounded,
                color: AppColors.textMuted,
              ),
              onPressed: () => _pdfViewerKey.currentState?.openBookmarkView(),
              tooltip: 'Bookmarks',
            ),
          IconButton(
            icon: const Icon(
              Icons.open_in_new_rounded,
              color: AppColors.textMuted,
            ),
            onPressed: _openInNewTab,
            tooltip: 'Open in New Tab',
          ),
          IconButton(
            icon: const Icon(
              Icons.download_rounded,
              color: AppColors.textMuted,
            ),
            onPressed: _download,
            tooltip: 'Download',
          ),
        ],
      ),
      body: _isLoadingToken
          ? const Center(child: CircularProgressIndicator())
          : _loadFailed
          ? _buildErrorState()
            : SfPdfViewer.network(
              widget.pdfUrl,
              headers: (DocumentViewerUtils.isCloudinaryUrl(widget.pdfUrl) ||
                      _authToken == null ||
                      _authToken!.isEmpty)
                  ? null
                  : {'Authorization': 'Bearer $_authToken'},
              key: _pdfViewerKey,
              canShowScrollHead: false,
              canShowScrollStatus: false,
              onDocumentLoadFailed: _onLoadFailed,
            ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.picture_as_pdf_rounded,
                  size: 36,
                  color: Colors.red.shade400,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Unable to preview this document.',
                style: GoogleFonts.inter(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                'The document could not be loaded inline. It may require authentication '
                'or the file may not be publicly accessible on Cloudinary.\n\n'
                'You can still open it in a new browser tab or download it directly.',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppColors.textMuted,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              if (_failureReason.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 14,
                        color: Colors.red.shade400,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _failureReason,
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: Colors.red.shade700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: _openInNewTab,
                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: Text(
                      'Open in New Tab',
                      style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      side: const BorderSide(color: Color(0xFF6366F1)),
                      foregroundColor: const Color(0xFF6366F1),
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    onPressed: _download,
                    icon: const Icon(Icons.download_rounded, size: 16),
                    label: Text(
                      'Download',
                      style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                    ),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      backgroundColor: const Color(0xFF6366F1),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Admin note: ensure PDF uploads use a public Cloudinary upload preset.',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: AppColors.textMuted,
                  fontStyle: FontStyle.italic,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// DocumentPreviewDialog
// ─────────────────────────────────────────────────────────────────────────────

class DocumentPreviewDialog extends StatefulWidget {
  final String url;
  final String title;
  final String mimeType;
  final String resourceType;
  final String publicId;
  final String downloadUrl;

  const DocumentPreviewDialog({
    super.key,
    required this.url,
    required this.title,
    this.mimeType = '',
    this.resourceType = '',
    this.publicId = '',
    this.downloadUrl = '',
  });

  static void show(
    BuildContext context, {
    required String url,
    required String title,
    String mimeType = '',
    String resourceType = '',
    String publicId = '',
    String downloadUrl = '',
  }) {
    final resolved = getSafeFileUrl(url);
    debugPrint('');
    debugPrint('========== DOCUMENT PREVIEW (Dialog) ==========');
    debugPrint('Title        : $title');
    debugPrint('URL          : $resolved');
    debugPrint(
      'MIME         : ${mimeType.isNotEmpty ? mimeType : "(unknown)"}',
    );
    debugPrint(
      'Resource Type: ${resourceType.isNotEmpty ? resourceType : "(unknown)"}',
    );
    debugPrint(
      'Public ID    : ${publicId.isNotEmpty ? publicId : "(unknown)"}',
    );
    debugPrint('===============================================');

    showDialog(
      context: context,
      builder: (_) => DocumentPreviewDialog(
        url: resolved,
        title: title,
        mimeType: mimeType,
        resourceType: resourceType,
        publicId: publicId,
        downloadUrl: downloadUrl,
      ),
    );
  }

  @override
  State<DocumentPreviewDialog> createState() => _DocumentPreviewDialogState();
}

class _DocumentPreviewDialogState extends State<DocumentPreviewDialog> {
  final GlobalKey<SfPdfViewerState> _pdfViewerKey = GlobalKey();
  bool _loadFailed = false;
  String _failureReason = '';

  void _onLoadFailed(PdfDocumentLoadFailedDetails details) {
    debugPrint('[DocumentPreview Dialog] FAILED: ${details.description}');
    if (mounted) {
      setState(() {
        _loadFailed = true;
        _failureReason = details.description.isNotEmpty
            ? details.description
            : details.error.toString();
      });
    }
  }

  void _openInNewTab() {
    if (kIsWeb) {
      html.window.open(widget.url, '_blank');
    } else {
      openDocumentUrl(context, widget.url, title: widget.title);
    }
  }

  void _download() {
    final fileName = widget.title.isNotEmpty ? widget.title : 'document.pdf';
    downloadDocument(
      context,
      widget.downloadUrl.isNotEmpty ? widget.downloadUrl : widget.url,
      fileName: fileName,
      title: widget.title,
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final dialogWidth = (screenSize.width * 0.85).clamp(400.0, 900.0);
    final dialogHeight = (screenSize.height * 0.85).clamp(400.0, 800.0);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: SizedBox(
        width: dialogWidth,
        height: dialogHeight,
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
                border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.picture_as_pdf_rounded,
                    color: Colors.redAccent,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    color: AppColors.textMuted,
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Close',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
            ),
            // Body
            Expanded(
              child: _loadFailed
                  ? _buildErrorBody()
                  : SfPdfViewer.network(
                      widget.url,
                      key: _pdfViewerKey,
                      canShowScrollHead: false,
                      canShowScrollStatus: false,
                      onDocumentLoadFailed: _onLoadFailed,
                    ),
            ),
            // Footer
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: const BoxDecoration(
                color: Color(0xFFF8FAFC),
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(12),
                ),
                border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
              ),
              child: Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _openInNewTab,
                    icon: const Icon(Icons.open_in_new_rounded, size: 14),
                    label: Text(
                      'Open in New Tab',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      side: const BorderSide(color: Color(0xFF6366F1)),
                      foregroundColor: const Color(0xFF6366F1),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _download,
                    icon: const Icon(Icons.download_rounded, size: 14),
                    label: Text(
                      'Download',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      side: const BorderSide(color: Color(0xFF10B981)),
                      foregroundColor: const Color(0xFF10B981),
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textMuted,
                    ),
                    child: Text(
                      'Close',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorBody() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.picture_as_pdf_rounded,
              size: 30,
              color: Colors.red.shade400,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Unable to preview this document.',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Use "Open in New Tab" or "Download" to access the file.',
            style: GoogleFonts.inter(
              fontSize: 12,
              color: AppColors.textMuted,
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
          if (_failureReason.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Text(
                _failureReason,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: Colors.red.shade700,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
