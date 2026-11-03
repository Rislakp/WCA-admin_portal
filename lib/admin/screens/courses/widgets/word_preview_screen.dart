import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:universal_html/html.dart' as html;

import '../../../../services/course_api_service.dart';
import '../../../../utils/document_viewer_utils.dart';
import '../../../../utils/s3_document_fetcher.dart';
import 'docx_parser.dart';

/// Fullscreen or Dialog Word Document Preview Screen.
///
/// Supports modern `.docx` rendering with paragraphs, headings, tables,
/// embedded images, and pagination, as well as an explicit informational
/// download fallback for legacy binary `.doc` files.
class WordPreviewDialog extends StatefulWidget {
  final String url;
  final String title;
  final String fileName;
  final String mimeType;
  final String downloadUrl;
  final bool isLegacyDoc;
  final String? s3Key;
  final String? courseId;
  final Future<String> Function()? refreshUrl;
  final bool isDialog;

  const WordPreviewDialog({
    super.key,
    required this.url,
    required this.title,
    this.fileName = '',
    this.mimeType = '',
    this.downloadUrl = '',
    this.isLegacyDoc = false,
    this.s3Key,
    this.courseId,
    this.refreshUrl,
    this.isDialog = true,
  });

  /// Displays the Word Preview.
  /// On web: opens in a new dedicated browser tab to provide a full-screen viewer.
  /// If [tabHandler] is provided (opened synchronously within the user's click gesture),
  /// navigates that tab to avoid browser popup blockers.
  /// On non-web or when [forceModal] is true: presents an in-app dialog overlay.
  static void show(
    BuildContext context, {
    required String url,
    required String title,
    String fileName = '',
    String mimeType = '',
    String downloadUrl = '',
    bool isLegacyDoc = false,
    String? s3Key,
    String? courseId,
    Future<String> Function()? refreshUrl,
    WebTabHandler? tabHandler,
    bool forceModal = false,
  }) {
    final resolvedUrl = DocumentViewerUtils.isPresignedS3Url(url)
        ? url.trim()
        : DocumentViewerUtils.sanitizeDocumentUrl(url);

    if (resolvedUrl.isEmpty) {
      tabHandler?.close();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Document URL is empty or not available.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final isLegacy = isLegacyDoc ||
        DocumentViewerUtils.isLegacyDoc(fileName.isNotEmpty ? fileName : title, mimeType: mimeType) ||
        DocumentViewerUtils.isLegacyDoc(resolvedUrl, mimeType: mimeType);

    final effectiveDownload = downloadUrl.isNotEmpty ? downloadUrl : resolvedUrl;

    if (kIsWeb && !forceModal) {
      final tabUrl = DocumentViewerUtils.buildWordPreviewTabUrl(
        url: resolvedUrl,
        title: title,
        fileName: fileName,
        mimeType: mimeType,
        downloadUrl: effectiveDownload,
        isLegacyDoc: isLegacy,
        s3Key: s3Key,
        courseId: courseId,
      );
      if (tabHandler != null) {
        tabHandler.navigate(tabUrl);
      } else {
        DocumentViewerUtils.openInNewWindow(tabUrl, target: '_blank');
      }
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => WordPreviewDialog(
        url: resolvedUrl,
        title: title,
        fileName: fileName,
        mimeType: mimeType,
        downloadUrl: effectiveDownload,
        isLegacyDoc: isLegacy,
        s3Key: s3Key,
        courseId: courseId,
        refreshUrl: refreshUrl,
        isDialog: true,
      ),
    );
  }

  @override
  State<WordPreviewDialog> createState() => _WordPreviewDialogState();
}

class _WordPreviewDialogState extends State<WordPreviewDialog> {
  bool _isLoading = true;
  String? _errorMessage;
  bool _isLegacyDoc = false;
  DocxDocument? _document;
  double _zoomScale = 1.0;
  int _currentPageIndex = 0;
  bool _isContinuousMode = true;
  late String _currentUrl;
  bool _hasRefreshed = false;

  @override
  void initState() {
    super.initState();
    _currentUrl = widget.url;
    _isLegacyDoc = widget.isLegacyDoc;
    if (_isLegacyDoc) {
      _isLoading = false;
    } else {
      _fetchAndParseDocx();
    }
  }

  Future<void> _fetchAndParseDocx() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // 1. Fetch document binary bytes directly via S3DocumentFetcher
      S3DocumentFetchResult result = await S3DocumentFetcher.fetch(_currentUrl);

      // 2. Presigned URL Refresh (if expired, 403, or CORS/network failure)
      if (!result.isSuccess && !_hasRefreshed) {
        final shouldAttemptRefresh = result.isExpired ||
            result.isAccessDenied ||
            result.statusCode == 403 ||
            result.isCorsOrNetworkError;

        if (shouldAttemptRefresh &&
            (widget.refreshUrl != null || (widget.s3Key != null && widget.s3Key!.isNotEmpty))) {
          _hasRefreshed = true;
          try {
            final freshUrl = widget.refreshUrl != null
                ? await widget.refreshUrl!()
                : await CourseApiService().getS3MediaAccessUrl(
                    widget.s3Key!,
                    courseId: widget.courseId,
                  );

            if (freshUrl.trim().isNotEmpty && freshUrl.trim() != _currentUrl) {
              _currentUrl = freshUrl.trim();
              result = await S3DocumentFetcher.fetch(_currentUrl);
            }
          } catch (refreshError) {
            debugPrint('[WordPreview] Presigned URL refresh failed: $refreshError');
          }
        }
      }

      if (!result.isSuccess) {
        setState(() {
          _isLoading = false;
          _errorMessage = result.errorMessage ?? 'Failed to load document (HTTP ${result.statusCode})';
        });
        return;
      }

      final bytes = result.bytes;
      if (bytes == null || bytes.isEmpty) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Empty document body received from server.';
        });
        return;
      }

      // Check if format is legacy doc
      if (result.isLegacyDoc) {
        setState(() {
          _isLoading = false;
          _isLegacyDoc = true;
        });
        return;
      }

      _processDocxBytes(bytes);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Error loading document: $e';
      });
    }
  }

  void _processDocxBytes(Uint8List bytes) {
    try {
      final doc = DocxParser.parse(bytes);
      setState(() {
        _document = doc;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage =
            'Unable to parse DOCX contents. The file may be password protected or corrupted.\n$e';
      });
    }
  }

  void _handleDownload() {
    final downloadTarget =
        widget.downloadUrl.isNotEmpty ? widget.downloadUrl : widget.url;
    final displayName = widget.fileName.isNotEmpty
        ? widget.fileName
        : widget.title.isNotEmpty
            ? widget.title
            : widget.isLegacyDoc
                ? 'Document.doc'
                : 'Document.docx';

    DocumentViewerUtils.downloadFile(
      context,
      downloadTarget,
      fileName: displayName,
      title: displayName,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isDialog) {
      return Scaffold(
        backgroundColor: const Color(0xFFF1F5F9),
        body: SafeArea(
          child: Column(
            children: [
              _buildTopHeader(),
              Expanded(
                child: _isLegacyDoc
                    ? _buildLegacyDocView()
                    : _isLoading
                        ? _buildLoadingView()
                        : _errorMessage != null
                            ? _buildErrorView()
                            : _buildDocxContentView(),
              ),
            ],
          ),
        ),
      );
    }

    final size = MediaQuery.of(context).size;
    final dialogWidth = (size.width * 0.90).clamp(400.0, 1100.0);
    final dialogHeight = (size.height * 0.92).clamp(500.0, 950.0);

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      backgroundColor: Colors.transparent,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: dialogWidth,
          height: dialogHeight,
          color: const Color(0xFFF1F5F9),
          child: Column(
            children: [
              _buildTopHeader(),
              Expanded(
                child: _isLegacyDoc
                    ? _buildLegacyDocView()
                    : _isLoading
                        ? _buildLoadingView()
                        : _errorMessage != null
                            ? _buildErrorView()
                            : _buildDocxContentView(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopHeader() {
    final displayTitle = widget.fileName.isNotEmpty
        ? widget.fileName
        : widget.title.isNotEmpty
            ? widget.title
            : _isLegacyDoc
                ? 'Word Document (.doc)'
                : 'Word Document (.docx)';

    return Container(
      height: 58,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: Color(0xFF185ABD), // Microsoft Word Navy Blue
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            offset: Offset(0, 2),
            blurRadius: 4,
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Icon(
              Icons.description_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  displayTitle,
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  _isLegacyDoc
                      ? 'Legacy Word Document (.doc)'
                      : _document != null
                          ? 'DOCX • ${_document!.pages.length} ${_document!.pages.length == 1 ? 'Page' : 'Pages'} • ${_document!.totalParagraphs} Paragraphs'
                          : 'DOCX Document Preview',
                  style: GoogleFonts.inter(
                    color: Colors.white70,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          if (!widget.isLegacyDoc && _document != null) ...[
            // View Mode Toggle
            Tooltip(
              message: _isContinuousMode ? 'Switch to Page View' : 'Switch to Continuous View',
              child: InkWell(
                onTap: () {
                  setState(() {
                    _isContinuousMode = !_isContinuousMode;
                  });
                },
                borderRadius: BorderRadius.circular(4),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _isContinuousMode ? Icons.auto_stories_rounded : Icons.view_stream_rounded,
                        color: Colors.white,
                        size: 16,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _isContinuousMode ? 'Continuous' : 'Paged',
                        style: GoogleFonts.inter(color: Colors.white, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),

            // Pagination Controls (in paged mode)
            if (!_isContinuousMode && _document!.pages.isNotEmpty) ...[
              IconButton(
                icon: const Icon(Icons.chevron_left, color: Colors.white, size: 20),
                tooltip: 'Previous Page',
                onPressed: _currentPageIndex > 0
                    ? () => setState(() => _currentPageIndex--)
                    : null,
              ),
              Text(
                '${_currentPageIndex + 1} / ${_document!.pages.length}',
                style: GoogleFonts.inter(color: Colors.white, fontSize: 12),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right, color: Colors.white, size: 20),
                tooltip: 'Next Page',
                onPressed: _currentPageIndex < _document!.pages.length - 1
                    ? () => setState(() => _currentPageIndex++)
                    : null,
              ),
              const SizedBox(width: 8),
            ],

            // Zoom Controls
            IconButton(
              icon: const Icon(Icons.zoom_out, color: Colors.white, size: 18),
              tooltip: 'Zoom Out',
              onPressed: _zoomScale > 0.7
                  ? () => setState(() => _zoomScale = (_zoomScale - 0.1).clamp(0.6, 2.0))
                  : null,
            ),
            Text(
              '${(_zoomScale * 100).toInt()}%',
              style: GoogleFonts.inter(color: Colors.white, fontSize: 12),
            ),
            IconButton(
              icon: const Icon(Icons.zoom_in, color: Colors.white, size: 18),
              tooltip: 'Zoom In',
              onPressed: _zoomScale < 1.8
                  ? () => setState(() => _zoomScale = (_zoomScale + 0.1).clamp(0.6, 2.0))
                  : null,
            ),
            const SizedBox(width: 8),
          ],

          // Download Action
          ElevatedButton.icon(
            onPressed: _handleDownload,
            icon: const Icon(Icons.download_rounded, size: 16),
            label: Text(
              'Download',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 12),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF185ABD),
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ),
          const SizedBox(width: 10),

          // Close Action
          IconButton(
            icon: const Icon(Icons.close_rounded, color: Colors.white),
            tooltip: 'Close Preview',
            onPressed: () {
              if (kIsWeb && !widget.isDialog) {
                try {
                  html.window.close();
                  return;
                } catch (_) {}
              }
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(
            color: Color(0xFF185ABD),
            strokeWidth: 3,
          ),
          const SizedBox(height: 16),
          Text(
            'Parsing Word document...',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: const Color(0xFF475569),
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 500),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: const [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: const BoxDecoration(
                  color: Color(0xFFFEE2E2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.error_outline_rounded,
                  color: Color(0xFFDC2626),
                  size: 36,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Word Preview Notice',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF1E293B),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _errorMessage ?? 'Unable to preview this document inline.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: const Color(0xFF64748B),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF64748B),
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                    ),
                    child: const Text('Close'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: _handleDownload,
                    icon: const Icon(Icons.download_rounded, size: 16),
                    label: const Text('Download File'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF185ABD),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLegacyDocView() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 540),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: const [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: const BoxDecoration(
                  color: Color(0xFFEFF6FF),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.folder_zip_outlined,
                  color: Color(0xFF185ABD),
                  size: 36,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: Text(
                  'Legacy Binary Format (.doc)',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFB45309),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Microsoft Word 97-2003 Document',
                style: GoogleFonts.inter(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF1E293B),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'This document is stored in the legacy binary format (.doc). '
                'Direct in-browser visual parsing is not supported for legacy binary files. '
                'Please download the file to view it in Microsoft Word, LibreOffice, or convert it to modern Word (.docx) format.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: const Color(0xFF64748B),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    ),
                    child: const Text('Close'),
                  ),
                  const SizedBox(width: 14),
                  ElevatedButton.icon(
                    onPressed: _handleDownload,
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: const Text('Download .DOC File'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF185ABD),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDocxContentView() {
    final doc = _document!;
    if (doc.isEmpty) {
      return Center(
        child: Text(
          'This Word document contains no readable text or content.',
          style: GoogleFonts.inter(color: const Color(0xFF64748B)),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final pageWidth = (816.0 * _zoomScale).clamp(320.0, constraints.maxWidth - 32);

        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
          child: Center(
            child: _isContinuousMode
                ? _buildContinuousDoc(pageWidth)
                : _buildPagedDoc(pageWidth),
          ),
        );
      },
    );
  }

  Widget _buildContinuousDoc(double pageWidth) {
    return Container(
      width: pageWidth,
      padding: EdgeInsets.symmetric(
        horizontal: 48.0 * _zoomScale,
        vertical: 48.0 * _zoomScale,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(4),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: SelectionArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _document!.elements.map((el) => _renderDocxElement(el)).toList(),
        ),
      ),
    );
  }

  Widget _buildPagedDoc(double pageWidth) {
    final pages = _document!.pages;
    if (pages.isEmpty) return const SizedBox.shrink();

    final page = pages[_currentPageIndex.clamp(0, pages.length - 1)];

    return Container(
      width: pageWidth,
      constraints: BoxConstraints(
        minHeight: 1056.0 * _zoomScale,
      ),
      padding: EdgeInsets.symmetric(
        horizontal: 48.0 * _zoomScale,
        vertical: 48.0 * _zoomScale,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(4),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: SelectionArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...page.elements.map((el) => _renderDocxElement(el)),
            const Spacer(),
            Center(
              child: Text(
                'Page ${page.pageNumber} of ${pages.length}',
                style: GoogleFonts.inter(
                  fontSize: 10 * _zoomScale,
                  color: const Color(0xFF94A3B8),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _renderDocxElement(DocxElement element) {
    if (element is DocxParagraph) {
      return _renderParagraph(element);
    } else if (element is DocxTable) {
      return _renderTable(element);
    } else if (element is DocxImageElement) {
      return _renderImage(element);
    } else if (element is DocxPageBreak) {
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 16),
        height: 1,
        color: const Color(0xFFCBD5E1),
      );
    }
    return const SizedBox.shrink();
  }

  Widget _renderParagraph(DocxParagraph p) {
    if (p.isEmpty) {
      return SizedBox(height: (p.spacingAfter * _zoomScale).clamp(4.0, 24.0));
    }

    final spans = <InlineSpan>[];

    for (final run in p.runs) {
      if (run.isImage && run.image != null) {
        spans.add(WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: _renderImage(run.image!),
        ));
      } else {
        spans.add(TextSpan(
          text: run.text,
          style: GoogleFonts.inter(
            fontSize: (run.fontSize * _zoomScale).clamp(8.0, 48.0),
            fontWeight: run.isBold ? FontWeight.bold : FontWeight.normal,
            fontStyle: run.isItalic ? FontStyle.italic : FontStyle.normal,
            decoration: TextDecoration.combine([
              if (run.isUnderline) TextDecoration.underline,
              if (run.isStrike) TextDecoration.lineThrough,
            ]),
            color: run.color ??
                (p.headingLevel > 0
                    ? const Color(0xFF1E293B)
                    : const Color(0xFF334155)),
            backgroundColor: run.highlightColor,
          ),
        ));
      }
    }

    Widget content = RichText(
      textAlign: p.alignment,
      text: TextSpan(children: spans),
    );

    // If bullet or numbered list
    if (p.isBullet || p.isNumbered) {
      content = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: (p.listLevel * 16.0 * _zoomScale)),
          Text(
            p.isBullet ? '• ' : '1. ',
            style: GoogleFonts.inter(
              fontSize: 13.0 * _zoomScale,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF334155),
            ),
          ),
          Expanded(child: content),
        ],
      );
    }

    return Padding(
      padding: EdgeInsets.only(
        top: (p.spacingBefore * _zoomScale).clamp(0.0, 32.0),
        bottom: (p.spacingAfter * _zoomScale).clamp(2.0, 32.0),
      ),
      child: content,
    );
  }

  Widget _renderTable(DocxTable table) {
    return Container(
      margin: EdgeInsets.symmetric(vertical: 12.0 * _zoomScale),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFCBD5E1), width: 1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Table(
        border: TableBorder.all(color: const Color(0xFFCBD5E1), width: 0.8),
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: table.rows.map((row) {
          return TableRow(
            decoration: BoxDecoration(
              color: row.isHeader
                  ? const Color(0xFFF1F5F9)
                  : Colors.transparent,
            ),
            children: row.cells.map((cell) {
              return Container(
                color: cell.backgroundColor,
                padding: EdgeInsets.all(8.0 * _zoomScale),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: cell.elements.map((el) => _renderDocxElement(el)).toList(),
                ),
              );
            }).toList(),
          );
        }).toList(),
      ),
    );
  }

  Widget _renderImage(DocxImageElement img) {
    final rawW = img.width ?? 300.0;
    final rawH = img.height ?? 200.0;
    final w = (rawW * _zoomScale).clamp(40.0, 700.0);
    final h = (rawH * _zoomScale).clamp(30.0, 800.0);

    return Container(
      margin: EdgeInsets.symmetric(vertical: 8.0 * _zoomScale),
      child: Image.memory(
        img.imageBytes,
        width: w,
        height: h,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => Container(
          width: w,
          height: h,
          color: const Color(0xFFE2E8F0),
          child: const Center(
            child: Icon(Icons.broken_image, color: Color(0xFF94A3B8)),
          ),
        ),
      ),
    );
  }
}

/// Fullscreen standalone page for rendering Word documents in a dedicated browser tab.
class WordPreviewScreen extends StatelessWidget {
  final String url;
  final String title;
  final String fileName;
  final String mimeType;
  final String downloadUrl;
  final bool isLegacyDoc;
  final String? s3Key;
  final String? courseId;
  final Future<String> Function()? refreshUrl;

  const WordPreviewScreen({
    super.key,
    required this.url,
    required this.title,
    this.fileName = '',
    this.mimeType = '',
    this.downloadUrl = '',
    this.isLegacyDoc = false,
    this.s3Key,
    this.courseId,
    this.refreshUrl,
  });

  @override
  Widget build(BuildContext context) {
    return WordPreviewDialog(
      url: url,
      title: title,
      fileName: fileName,
      mimeType: mimeType,
      downloadUrl: downloadUrl,
      isLegacyDoc: isLegacyDoc,
      s3Key: s3Key,
      courseId: courseId,
      refreshUrl: refreshUrl,
      isDialog: false,
    );
  }
}
