import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:universal_html/html.dart' as html;
import 'package:dio/dio.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../services/auth_service.dart';
import '../../../../services/course_api_service.dart';
import '../../../../utils/document_viewer_utils.dart';
import 'word_preview_screen.dart';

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
  }) : pdfUrl = DocumentViewerUtils.isPresignedS3Url(pdfUrl)
            ? pdfUrl.trim()
            : DocumentViewerUtils.sanitizeDocumentUrl(pdfUrl);

  static void show(
    BuildContext context, {
    required String pdfUrl,
    required String title,
    String mimeType = '',
    String resourceType = '',
    String publicId = '',
    String downloadUrl = '',
    String? s3Key,
    String? courseId,
    Future<String> Function()? refreshUrl,
    WebTabHandler? tabHandler,
  }) {
    final resolved = DocumentViewerUtils.isPresignedS3Url(pdfUrl)
        ? pdfUrl.trim()
        : DocumentViewerUtils.sanitizeDocumentUrl(pdfUrl);
    debugPrint('');
    debugPrint('========== DOCUMENT PREVIEW ==========');
    debugPrint('Title        : $title');
    debugPrint('URL          : ${DocumentViewerUtils.maskUrlForLogging(resolved)}');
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

    if (resolved.trim().isEmpty) {
      tabHandler?.close();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('PDF URL is empty or not available.'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // Safety Guard: Route Word documents to dedicated Word previewer
    if (DocumentViewerUtils.isWordDocument(title, mimeType: mimeType) ||
        DocumentViewerUtils.isWordDocument(resolved, mimeType: mimeType)) {
      WordPreviewDialog.show(
        context,
        url: resolved,
        title: title,
        fileName: title,
        mimeType: mimeType,
        downloadUrl: downloadUrl.isNotEmpty ? downloadUrl : resolved,
        isLegacyDoc: DocumentViewerUtils.isLegacyDoc(title, mimeType: mimeType) ||
            DocumentViewerUtils.isLegacyDoc(resolved, mimeType: mimeType),
        s3Key: s3Key,
        courseId: courseId,
        refreshUrl: refreshUrl ??
            ((s3Key != null && s3Key.isNotEmpty)
                ? () => CourseApiService().getS3MediaAccessUrl(s3Key, courseId: courseId)
                : null),
        tabHandler: tabHandler,
      );
      return;
    }

    if (tabHandler != null) {
      tabHandler.navigate(resolved);
    } else {
      DocumentViewerUtils.openInNewWindow(resolved, target: '_blank');
    }
  }

  @override
  State<PDFPreviewScreen> createState() => _PDFPreviewScreenState();
}

class _PDFPreviewScreenState extends State<PDFPreviewScreen> {
  final GlobalKey<SfPdfViewerState> _pdfViewerKey = GlobalKey();
  Uint8List? _pdfBytes;
  bool _isLoading = true;
  bool _loadFailed = false;
  bool _hasAutoRouted = false;
  String _failureReason = '';

  @override
  void initState() {
    super.initState();
    _fetchPdfBytes();
  }

  void _handleBypassAutoRoute(String reason) {
    if (!mounted) return;
    final sanitizedUrl = DocumentViewerUtils.isPresignedS3Url(widget.pdfUrl)
        ? widget.pdfUrl.trim()
        : DocumentViewerUtils.sanitizeDocumentUrl(widget.pdfUrl);
    setState(() {
      _loadFailed = true;
      _failureReason = reason;
      _isLoading = false;
    });

    if (!_hasAutoRouted) {
      _hasAutoRouted = true;
      debugPrint(
        '[PDFPreviewScreen] Auto-routing broken inline viewer to browser/download: ${DocumentViewerUtils.maskUrlForLogging(sanitizedUrl)}',
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          openDocumentUrl(context, sanitizedUrl, title: widget.title);
        }
      });
    }
  }

  Future<void> _fetchPdfBytes() async {
    try {
      // Determine if we need auth headers. Do not send auth headers to S3 or Cloudinary.
      Map<String, String>? headers;
      if (!DocumentViewerUtils.isCloudinaryUrl(widget.pdfUrl) &&
          !DocumentViewerUtils.isPresignedS3Url(widget.pdfUrl)) {
        final authService = AuthService();
        final token =
            await authService.getAdminToken() ?? await authService.getToken();
        if (token != null && token.isNotEmpty) {
          headers = {'Authorization': 'Bearer $token'};
        }
      }

      if (kIsWeb) {
        // On Web: use HttpRequest to fetch bytes (handles CORS for Cloudinary public URLs)
        final request = html.HttpRequest();
        request.open('GET', widget.pdfUrl, async: true);
        request.responseType = 'arraybuffer';
        if (headers != null) {
          headers.forEach((k, v) => request.setRequestHeader(k, v));
        }

        request.onLoad.listen((_) {
          if (!mounted) return;
          if (request.status == 200 || request.status == 0) {
            final buffer = request.response;
            if (buffer != null) {
              final bytes = Uint8List.view(buffer as dynamic);
              setState(() {
                _pdfBytes = bytes;
                _isLoading = false;
              });
            } else {
              _handleBypassAutoRoute('Empty response body from server.');
            }
          } else {
            _handleBypassAutoRoute(
              'HTTP ${request.status}: ${request.statusText}',
            );
          }
        });

        request.onError.listen((_) {
          _handleBypassAutoRoute(
            'Network/CORS policy restriction. Inline byte retrieval blocked.',
          );
        });

        request.send();
      } else {
        // On Native: use Dio to fetch bytes
        final dio = Dio();
        final response = await dio.get<List<int>>(
          widget.pdfUrl,
          options: Options(responseType: ResponseType.bytes, headers: headers),
        );

        if (!mounted) return;
        if (response.statusCode == 200 && response.data != null) {
          setState(() {
            _pdfBytes = Uint8List.fromList(response.data!);
            _isLoading = false;
          });
        } else {
          _handleBypassAutoRoute(
            'HTTP ${response.statusCode}: Failed to fetch PDF.',
          );
        }
      }
    } catch (e) {
      debugPrint('[PDFPreview] Failed to fetch PDF bytes: $e');
      _handleBypassAutoRoute(e.toString());
    }
  }

  void _onPdfViewerLoadFailed(PdfDocumentLoadFailedDetails details) {
    debugPrint('[DocumentPreview] SfPdfViewer Load FAILED');
    debugPrint('  error=${details.error}');
    debugPrint('  description=${details.description}');
    _handleBypassAutoRoute(
      details.description.isNotEmpty
          ? details.description
          : details.error.toString(),
    );
  }

  void _openInNewTab() {
    final sanitized = DocumentViewerUtils.sanitizeDocumentUrl(widget.pdfUrl);
    openDocumentUrl(context, sanitized, title: widget.title);
  }

  void _download() {
    final fileName = _resolveFileName();
    downloadDocument(
      context,
      widget.downloadUrl.isNotEmpty ? widget.downloadUrl : widget.pdfUrl,
      fileName: fileName,
      title: widget.title,
    );
  }

  String _resolveFileName() {
    if (widget.title.isNotEmpty) {
      final name = widget.title.trim();
      return name.toLowerCase().endsWith('.pdf') ? name : '$name.pdf';
    }
    // Derive from URL
    try {
      final uri = Uri.parse(widget.pdfUrl);
      final lastSegment = uri.pathSegments.isNotEmpty
          ? uri.pathSegments.last
          : 'document.pdf';
      return lastSegment.toLowerCase().endsWith('.pdf')
          ? lastSegment
          : '$lastSegment.pdf';
    } catch (_) {
      return 'lesson_notes_${DateTime.now().millisecondsSinceEpoch}.pdf';
    }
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
          if (!_loadFailed && _pdfBytes != null)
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
      body: _isLoading
          ? _buildLoadingState()
          : _loadFailed
          ? _buildErrorState()
          : SfPdfViewer.memory(
              _pdfBytes!,
              key: _pdfViewerKey,
              canShowScrollHead: false,
              canShowScrollStatus: false,
              onDocumentLoadFailed: _onPdfViewerLoadFailed,
            ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 40,
            height: 40,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Loading PDF...',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: AppColors.textMuted,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            widget.title,
            style: GoogleFonts.inter(fontSize: 12, color: AppColors.textLight),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: const Icon(
                  Icons.open_in_new_rounded,
                  size: 36,
                  color: Color(0xFF2563EB),
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFDBEAFE),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Inline Bypass Active',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1E40AF),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Document Viewer Auto-Routed',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                'The inline viewer encountered a CORS or browser loading policy restriction. '
                'The document was automatically sanitized and routed to open seamlessly in a browser tab or download manager.',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppColors.textMuted,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              if (_failureReason.isNotEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 14,
                        color: Color(0xFF64748B),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _failureReason,
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: const Color(0xFF475569),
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
                      side: const BorderSide(color: Color(0xFF2563EB)),
                      foregroundColor: const Color(0xFF2563EB),
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    onPressed: _download,
                    icon: const Icon(Icons.download_rounded, size: 16),
                    label: Text(
                      'Download PDF',
                      style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                    ),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      backgroundColor: const Color(0xFF2563EB),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextButton.icon(
                onPressed: () {
                  setState(() {
                    _loadFailed = false;
                    _isLoading = true;
                    _hasAutoRouted = false;
                    _failureReason = '';
                    _pdfBytes = null;
                  });
                  _fetchPdfBytes();
                },
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: Text(
                  'Retry Inline View',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// DocumentPreviewDialog
// -----------------------------------------------------------------------------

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
    String? s3Key,
    String? courseId,
    Future<String> Function()? refreshUrl,
    WebTabHandler? tabHandler,
  }) {
    final resolved = DocumentViewerUtils.isPresignedS3Url(url)
        ? url.trim()
        : DocumentViewerUtils.sanitizeDocumentUrl(url);
    debugPrint('');
    debugPrint('========== DOCUMENT PREVIEW (Dialog) ==========');
    debugPrint('Title        : $title');
    debugPrint('URL          : ${DocumentViewerUtils.maskUrlForLogging(resolved)}');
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

    if (resolved.trim().isEmpty) {
      tabHandler?.close();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("No document URL available to preview '$title'"),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // Safety Guard: Route Word documents to dedicated Word previewer
    if (DocumentViewerUtils.isWordDocument(title, mimeType: mimeType) ||
        DocumentViewerUtils.isWordDocument(resolved, mimeType: mimeType)) {
      WordPreviewDialog.show(
        context,
        url: resolved,
        title: title,
        fileName: title,
        mimeType: mimeType,
        downloadUrl: downloadUrl.isNotEmpty ? downloadUrl : resolved,
        isLegacyDoc: DocumentViewerUtils.isLegacyDoc(title, mimeType: mimeType) ||
            DocumentViewerUtils.isLegacyDoc(resolved, mimeType: mimeType),
        s3Key: s3Key,
        courseId: courseId,
        refreshUrl: refreshUrl ??
            ((s3Key != null && s3Key.isNotEmpty)
                ? () => CourseApiService().getS3MediaAccessUrl(s3Key, courseId: courseId)
                : null),
        tabHandler: tabHandler,
      );
      return;
    }

    if (tabHandler != null) {
      tabHandler.navigate(resolved);
    } else {
      DocumentViewerUtils.openInNewWindow(resolved, target: '_blank');
    }
  }

  @override
  State<DocumentPreviewDialog> createState() => _DocumentPreviewDialogState();
}

class _DocumentPreviewDialogState extends State<DocumentPreviewDialog> {
  final GlobalKey<SfPdfViewerState> _pdfViewerKey = GlobalKey();
  Uint8List? _pdfBytes;
  bool _isLoading = true;
  bool _loadFailed = false;
  bool _hasAutoRouted = false;
  String _failureReason = '';

  @override
  void initState() {
    super.initState();
    _fetchPdfBytes();
  }

  void _handleBypassAutoRoute(String reason) {
    if (!mounted) return;
    final sanitizedUrl = DocumentViewerUtils.isPresignedS3Url(widget.url)
        ? widget.url.trim()
        : DocumentViewerUtils.sanitizeDocumentUrl(widget.url);
    setState(() {
      _loadFailed = true;
      _failureReason = reason;
      _isLoading = false;
    });

    if (!_hasAutoRouted) {
      _hasAutoRouted = true;
      debugPrint(
        '[DocumentPreviewDialog] Auto-routing broken inline viewer to browser/download: ${DocumentViewerUtils.maskUrlForLogging(sanitizedUrl)}',
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          openDocumentUrl(context, sanitizedUrl, title: widget.title);
        }
      });
    }
  }

  Future<void> _fetchPdfBytes() async {
    try {
      if (kIsWeb) {
        final request = html.HttpRequest();
        request.open('GET', widget.url, async: true);
        request.responseType = 'arraybuffer';

        request.onLoad.listen((_) {
          if (!mounted) return;
          if (request.status == 200 || request.status == 0) {
            final buffer = request.response;
            if (buffer != null) {
              setState(() {
                _pdfBytes = Uint8List.view(buffer as dynamic);
                _isLoading = false;
              });
            } else {
              _handleBypassAutoRoute('Empty response body from server.');
            }
          } else {
            _handleBypassAutoRoute(
              'HTTP ${request.status}: ${request.statusText}',
            );
          }
        });

        request.onError.listen((_) {
          _handleBypassAutoRoute(
            'Network/CORS policy restriction. Inline byte retrieval blocked.',
          );
        });

        request.send();
      } else {
        final dio = Dio();
        final response = await dio.get<List<int>>(
          widget.url,
          options: Options(responseType: ResponseType.bytes),
        );
        if (!mounted) return;
        if (response.statusCode == 200 && response.data != null) {
          setState(() {
            _pdfBytes = Uint8List.fromList(response.data!);
            _isLoading = false;
          });
        } else {
          _handleBypassAutoRoute('HTTP ${response.statusCode}');
        }
      }
    } catch (e) {
      debugPrint('[DocumentPreviewDialog] fetch error: $e');
      _handleBypassAutoRoute(e.toString());
    }
  }

  void _onLoadFailed(PdfDocumentLoadFailedDetails details) {
    debugPrint('[DocumentPreview Dialog] FAILED: ${details.description}');
    _handleBypassAutoRoute(
      details.description.isNotEmpty
          ? details.description
          : details.error.toString(),
    );
  }

  void _openInNewTab() {
    final sanitized = DocumentViewerUtils.sanitizeDocumentUrl(widget.url);
    openDocumentUrl(context, sanitized, title: widget.title);
  }

  void _download() {
    final fileName = widget.title.isNotEmpty ? widget.title : 'document.pdf';
    final safeName = fileName.toLowerCase().endsWith('.pdf')
        ? fileName
        : '$fileName.pdf';
    final targetUrl = DocumentViewerUtils.sanitizeDocumentUrl(
      widget.downloadUrl.isNotEmpty ? widget.downloadUrl : widget.url,
      forceDownload: true,
    );
    downloadDocument(
      context,
      targetUrl,
      fileName: safeName,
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
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          AppColors.primary,
                        ),
                      ),
                    )
                  : _loadFailed
                  ? _buildErrorBody()
                  : SfPdfViewer.memory(
                      _pdfBytes!,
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
              color: const Color(0xFFEFF6FF),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: const Icon(
              Icons.open_in_new_rounded,
              size: 30,
              color: Color(0xFF2563EB),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFDBEAFE),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'Inline Bypass Active',
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF1E40AF),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Document Viewer Auto-Routed',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'The inline PDF viewer bypassed a CORS or browser loading restriction. '
            'The document was auto-routed to launch in a browser tab or download manager.',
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
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Text(
                _failureReason,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: const Color(0xFF475569),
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
 