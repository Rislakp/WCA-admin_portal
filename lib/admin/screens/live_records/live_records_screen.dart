import 'package:file_picker/file_picker.dart';
import 'package:homeopathy/services/s3_media_upload_service.dart';
import 'dart:async';
import 'dart:typed_data';
import 'utils/screen_recorder_helper.dart';
import 'utils/recording_file_format.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../widgets/common/app_shimmer.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:universal_html/html.dart' as html;
import 'package:homeopathy/core/theme/app_colors.dart';
import 'package:homeopathy/core/theme/app_text_styles.dart';
import 'package:homeopathy/models/live_record_model.dart';
import 'package:homeopathy/admin/service/course/live_records_service.dart';
import 'package:homeopathy/services/course_api_service.dart';
import 'package:homeopathy/utils/document_viewer_utils.dart';
import 'widgets/live_record_inline_player.dart';
import '../../widgets/common/admin_pagination.dart';

/// State model to track live interactive recording sessions per record card
class _RecordingSessionState {
  bool isRecording = false;
  bool isPaused = false;
  int elapsedSeconds = 0;
  Timer? timer;
  DateTime? startTime;
  html.MediaRecorder? mediaRecorder;
  String mediaMimeType = '';
  List<html.Blob> recordedChunks = [];
  html.Blob? outputBlob;
}

class LiveRecordsScreen extends StatefulWidget {
  const LiveRecordsScreen({super.key});

  @override
  State<LiveRecordsScreen> createState() => _LiveRecordsScreenState();
}

class _LiveRecordsScreenState extends State<LiveRecordsScreen> {
  final LiveRecordsService _recordsService = LiveRecordsService.instance;

  bool _isLoading = true;
  bool _isFetching = false;
  String? _errorMessage;
  List<LiveRecordModel> _allRecords = [];
  List<LiveRecordModel> _filteredRecords = [];
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounceTimer;

  // Pagination State
  int _currentPage = 1;
  int _pageSize = 20;

  // Active recording sessions keyed by record ID
  final Map<String, _RecordingSessionState> _activeRecordings = {};

  // Track record IDs currently being deleted to show loading state and prevent duplicate requests
  final Set<String> _deletingRecordIds = {};

  @override
  void initState() {
    super.initState();
    _fetchLiveRecords();
  }

  @override
  void dispose() {
    // Cancel all active timers
    for (final session in _activeRecordings.values) {
      session.timer?.cancel();
    }
    _searchDebounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    _searchDebounceTimer?.cancel();
    _searchDebounceTimer = Timer(const Duration(milliseconds: 350), () {
      if (mounted) {
        setState(() {
          _applyFilter(query);
          _currentPage = 1;
        });
      }
    });
  }

  Future<void> _fetchLiveRecords({bool force = false}) async {
    if (_isFetching) return;
    _isFetching = true;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      debugPrint('[LiveRecordsScreen] Fetching combined live records...');
      final records = await _recordsService.getLiveRecords(forceRefresh: force);
      debugPrint('[LiveRecordsScreen] Loaded ${records.length} records.');

      if (mounted) {
        setState(() {
          _allRecords = List<LiveRecordModel>.from(records);
          _applyFilter(_searchController.text);
          _isLoading = false;
        });
      }
    } catch (e, stackTrace) {
      debugPrint('[LiveRecordsScreen] Error fetching records: $e\n$stackTrace');
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    } finally {
      _isFetching = false;
    }
  }

  void _applyFilter(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) {
      _filteredRecords = List.from(_allRecords);
    } else {
      _filteredRecords = _allRecords.where((record) {
        return record.courseTitle.toLowerCase().contains(q) ||
            record.moduleName.toLowerCase().contains(q) ||
            record.lessonTitle.toLowerCase().contains(q) ||
            record.category.toLowerCase().contains(q) ||
            record.status.toLowerCase().contains(q);
      }).toList();
    }
  }

  // ── Recording Workflow Handlers ──────────────────────────────────────

  Future<void> _startRecording(LiveRecordModel record) async {
    // 1. Initiate browser media recording (MediaRecorder) with Screen Share
    html.MediaRecorder? recorder;
    if (kIsWeb) {
      try {
        final stream = await getDisplayMediaStream();
        if (stream == null) {
          throw StateError(
            'Screen and microphone capture are unavailable in this browser.',
          );
        }
        recorder = createMediaRecorderForStream(stream);
        final mimeType = getMediaRecorderMimeType(recorder);
        if (mimeType.trim().isEmpty) {
          for (final track in stream.getTracks()) {
            track.stop();
          }
          throw StateError('The browser did not report the recording format.');
        }
        debugPrint('MEDIA RECORDER MIME TYPE: $mimeType');
      } catch (e) {
        debugPrint('[LiveRecords] Browser MediaRecorder init note: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Screen recording could not start: $e'),
              backgroundColor: Colors.redAccent,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 4),
            ),
          );
        }
        return; // Abort recording state initialization
      }
    }

    final session = _RecordingSessionState()
      ..isRecording = true
      ..isPaused = false
      ..elapsedSeconds = 0
      ..startTime = DateTime.now();

    session.timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final current = _activeRecordings[record.id];
      if (current != null && current.isRecording && !current.isPaused) {
        setState(() {
          current.elapsedSeconds++;
        });
      }
    });

    if (recorder != null) {
      session.mediaRecorder = recorder;
      session.mediaMimeType = getMediaRecorderMimeType(recorder);
      recorder.addEventListener('dataavailable', (event) {
        if (event is html.BlobEvent && event.data != null) {
          session.recordedChunks.add(event.data!);
        }
      });
      // Optionally handle user clicking "Stop sharing" on the browser native bar
      recorder.stream?.getTracks().forEach((track) {
        track.onEnded.listen((_) {
          if (mounted && session.isRecording) {
            _stopRecording(record);
          }
        });
      });
      recorder.start(1000);
    }

    setState(() {
      _activeRecordings[record.id] = session;
    });

    // 2. Trigger PATCH /api/recordings/:id/status with status 'recording'
    try {
      await _recordsService.patchRecordingStatus(record.id, 'recording');
    } catch (e) {
      debugPrint('[LiveRecords] PATCH /api/recordings/:id/status error: $e');
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Recording started for "${record.lessonTitle}"'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _togglePauseResume(LiveRecordModel record) {
    final session = _activeRecordings[record.id];
    if (session == null) return;

    setState(() {
      session.isPaused = !session.isPaused;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          session.isPaused
              ? 'Recording paused for "${record.lessonTitle}"'
              : 'Recording resumed for "${record.lessonTitle}"',
        ),
        backgroundColor: session.isPaused ? Colors.amber.shade800 : Colors.blue,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _stopRecording(LiveRecordModel record) async {
    final session = _activeRecordings[record.id];
    session?.timer?.cancel();
    final finalDuration = session?.elapsedSeconds ?? 15;

    // 1. Stop MediaRecorder
    if (kIsWeb &&
        session?.mediaRecorder != null &&
        session!.mediaRecorder!.state != 'inactive') {
      try {
        final stopCompleter = Completer<void>();
        session.mediaRecorder!.addEventListener('stop', (_) {
          if (!stopCompleter.isCompleted) stopCompleter.complete();
        });
        session.mediaRecorder!.stop();
        session.mediaRecorder!.stream?.getTracks().forEach(
          (track) => track.stop(),
        );
        await stopCompleter.future.timeout(const Duration(seconds: 2));
      } catch (e) {
        debugPrint('[LiveRecords] MediaRecorder stop note: $e');
      }
    }

    setState(() {
      _activeRecordings.remove(record.id);
    });

    // 2. Compile the real browser recording. Never manufacture upload data.
    if (session == null ||
        (session.outputBlob == null && session.recordedChunks.isEmpty)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No recording data found to upload.'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    html.Blob blob;
    if (session.outputBlob != null) {
      blob = session.outputBlob!;
    } else {
      final chunkMimeType = session.recordedChunks
          .map((chunk) => chunk.type)
          .firstWhere((type) => type.trim().isNotEmpty, orElse: () => '');
      final mimeType = session.mediaMimeType.trim().isNotEmpty
          ? session.mediaMimeType
          : chunkMimeType;
      if (mimeType.trim().isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'The browser did not provide a recording MIME type.',
              ),
              backgroundColor: Colors.redAccent,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return;
      }
      blob = html.Blob(session.recordedChunks, mimeType);
    }

    final blobMimeType = blob.type.trim().isNotEmpty
        ? blob.type
        : session.mediaMimeType;
    debugPrint('RECORDED BLOB TYPE: $blobMimeType');
    debugPrint('RECORDED BLOB SIZE: ${blob.size}');
    if (blobMimeType.trim().isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Recording MIME type is missing; the file was not uploaded.',
            ),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }
    final fileExtension = recordingFileExtensionForMimeType(blobMimeType);
    final uploadContentType = recordingUploadContentTypeForMimeType(
      blobMimeType,
    );
    if (fileExtension == null || uploadContentType == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Unsupported recording format: $blobMimeType'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    if (blob.size <= 0) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No recording data found to upload.'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    // 3. Calculate file size in MB and video duration length
    final double sizeInMbNum = blob.size / (1024 * 1024);
    final String sizeInMb = sizeInMbNum.toStringAsFixed(2);
    final String durationFormatted = _formatTimerSeconds(finalDuration);

    // 4. Log metrics to console:
    // console.log(`[Upload Metrics] Size: ${sizeInMb} MB, Duration: ${durationFormatted}`);
    debugPrint(
      '[Upload Metrics] Size: $sizeInMb MB, Duration: $durationFormatted',
    );
    if (kIsWeb) {
      try {
        html.window.console.log(
          '[Upload Metrics] Size: $sizeInMb MB, Duration: $durationFormatted',
        );
        html.window.console.log(
          '[Upload Metrics] Video Size: $sizeInMb MB, Duration: $durationFormatted',
        );
      } catch (_) {}
    }

    // 5. Package into FormData and post to /api/recordings/:id/upload
    Map<String, dynamic>? uploadResult;
    try {
      if (kIsWeb) {
        final reader = html.FileReader();
        final completer = Completer<List<int>>();
        reader.onLoadEnd.listen((_) {
          final res = reader.result;
          if (res is Uint8List) {
            completer.complete(res);
          } else if (res is List<int>) {
            completer.complete(res);
          } else if (res is ByteBuffer) {
            completer.complete(Uint8List.view(res));
          } else {
            completer.complete([]);
          }
        });
        reader.onError.listen((_) => completer.complete([]));
        reader.readAsArrayBuffer(blob);
        final bytes = await completer.future.timeout(
          const Duration(seconds: 30),
          onTimeout: () => [],
        );
        if (bytes.isEmpty) {
          throw StateError('No recording data found to upload');
        }

        final recFilename = '${record.lessonTitle.replaceAll(RegExp(r'[^\w\s-]'), '_')}_recording.$fileExtension';
        final platformFile = PlatformFile(
          name: recFilename,
          size: bytes.length,
          bytes: Uint8List.fromList(bytes),
        );

        // Upload directly via S3 multipart pipeline for recordings
        try {
          final s3Result = await S3MediaUploadService.instance.uploadVideo(
            file: platformFile,
          );
          final s3Key = s3Result['s3Key']?.toString() ?? s3Result['key']?.toString() ?? '';
          if (s3Key.isNotEmpty) {
            uploadResult = await _recordsService.uploadRecording(
              recordId: record.id,
              bytes: null,
              directS3Key: s3Key,
              directUrl: s3Result['secureUrl']?.toString() ?? s3Result['url']?.toString(),
              filename: recFilename,
              contentType: uploadContentType,
              duration: finalDuration,
              fileSizeMb: sizeInMbNum,
            );
          }
        } catch (s3Err) {
          debugPrint('[LiveRecords] Direct S3 multipart upload failed: $s3Err, falling back to backend upload');
        }

        if (uploadResult == null) {
          uploadResult = await _recordsService.uploadRecording(
            recordId: record.id,
            bytes: bytes,
            filename: recFilename,
            contentType: uploadContentType,
            duration: finalDuration,
            fileSizeMb: sizeInMbNum,
          );
        }
      }
    } catch (e) {
      debugPrint('[LiveRecords] Upload recording error: $e');
    }

    if (uploadResult == null) {
      final errorMsg = _recordsService.lastUploadError?.isNotEmpty == true
          ? _recordsService.lastUploadError!
          : 'Recording upload failed. No video URL was returned.';
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMsg),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    // Extract URL and S3 metadata from the response
    final uploadedVideoUrl = (uploadResult['url'] as String? ?? '').trim();
    final uploadedS3Key = (uploadResult['s3Key'] as String? ?? '').trim();
    final uploadedStorageProvider =
        (uploadResult['storageProvider'] as String? ?? '').trim();

    debugPrint(
      '[LiveRecords] Upload success — url=$uploadedVideoUrl s3Key=$uploadedS3Key provider=$uploadedStorageProvider',
    );

    // 6. Dynamic UI Update: Upon successful upload response, replace the stream text box
    // with HTML5 <video controls> element using recordedVideoUrl
    final updated = record.copyWith(
      recordingFileUrl: uploadedVideoUrl,
      s3Key: uploadedS3Key,
      storageProvider: uploadedStorageProvider.isNotEmpty
          ? uploadedStorageProvider
          : (uploadedS3Key.isNotEmpty ? 's3' : ''),
      duration: finalDuration > 0 ? finalDuration : 15,
      fileSizeMb: sizeInMbNum,
      status: 'Completed',
    );

    setState(() {
      _allRecords = _allRecords
          .map((r) => r.id == record.id ? updated : r)
          .toList();
      _applyFilter(_searchController.text);
    });

    await _recordsService.updateLiveRecord(updated);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Recording uploaded! Length: $durationFormatted • Size: $sizeInMb MB',
                  style: GoogleFonts.inter(),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _handleDownload(LiveRecordModel record) async {
    String downloadUrl = record.recordingFileUrl;
    final s3Key = record.s3Key.isNotEmpty
        ? record.s3Key
        : DocumentViewerUtils.extractS3VideoKey(record.recordingFileUrl);
    if (s3Key != null && s3Key.isNotEmpty) {
      try {
        final resolved = await CourseApiService().getS3MediaAccessUrl(s3Key);
        if (resolved.isNotEmpty) {
          downloadUrl = resolved;
        }
      } catch (e) {
        debugPrint('[LiveRecords] S3 download URL resolution error: $e');
      }
    }

    if (downloadUrl.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No recording file available to download.'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    final extension = _recordingExtensionFromUrl(downloadUrl);
    final filename =
        '${record.lessonTitle.replaceAll(RegExp(r'[^\w\s-]'), '_')}_recording.$extension';

    // Use the centralised download utility which handles blob download,
    // fl_attachment Cloudinary URLs, CORS fallback, and snackbar feedback.
    if (mounted) {
      DocumentViewerUtils.downloadFile(
        context,
        downloadUrl,
        fileName: filename,
        title: record.lessonTitle,
      );
    }
  }

  String _recordingExtensionFromUrl(String url) {
    final path = Uri.tryParse(url)?.path ?? '';
    final filename = path.split('/').last;
    final extension = filename.contains('.')
        ? filename.split('.').last.toLowerCase()
        : '';
    return const {'webm', 'mp4', 'ogv'}.contains(extension) ? extension : 'mp4';
  }

  Future<void> _handleDelete(LiveRecordModel record) async {
    final recordId = record.id.isNotEmpty ? record.id : record.lessonId;
    if (_deletingRecordIds.contains(recordId)) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red, size: 24),
            SizedBox(width: 8),
            Text('Delete Recording'),
          ],
        ),
        content: Text(
          record.hasRecording
              ? 'Are you sure you want to delete the recorded file for "${record.lessonTitle}"? You will be able to start a new recording session.'
              : 'Are you sure you want to delete this live record for "${record.lessonTitle}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() {
      _deletingRecordIds.add(recordId);
    });

    try {
      // Call DELETE /api/recordings/:id to remove the item from the grid
      final success = await _recordsService.deleteLiveRecord(record);
      if (!success) {
        throw Exception('Failed to delete live record from server.');
      }
      if (mounted) {
        setState(() {
          _allRecords = _allRecords.where(
            (r) =>
                !(r.id.isNotEmpty && r.id == record.id) &&
                !(r.lessonId.isNotEmpty && r.lessonId == record.lessonId),
          ).toList();
          _applyFilter(_searchController.text);
        });
      }

      // Background refresh from existing GET API to ensure consistency with backend
      _recordsService.getLiveRecords(forceRefresh: true).then((records) {
        if (mounted) {
          setState(() {
            _allRecords = List<LiveRecordModel>.from(records);
            _applyFilter(_searchController.text);
          });
        }
      }).catchError((e) {
        debugPrint('[LiveRecordsScreen] Background refresh note: $e');
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Recording deleted successfully.'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final errorMsg = e.toString().replaceFirst('Exception: ', '');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMsg),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _deletingRecordIds.remove(recordId);
        });
      }
    }
  }

  Future<void> _openLink(String url) async {
    if (url.trim().isEmpty) return;
    final resolved = DocumentViewerUtils.resolveUrl(url);
    final uri = Uri.tryParse(resolved);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Unable to open link: $url'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _copyToClipboard(String text) {
    if (text.trim().isEmpty) return;
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Link copied to clipboard!'),
        duration: Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String _formatTimerSeconds(int totalSecs) {
    final mins = (totalSecs ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSecs % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  // ── UI Builder Methods ───────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(),
              const SizedBox(height: 16),
              Expanded(child: _buildBody()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 44,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark
                    ? const Color(0xFF334155)
                    : const Color(0xFFE2E8F0),
              ),
            ),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: 'Search by course, lesson, module, category...',
                hintStyle: TextStyle(
                  fontSize: 13,
                  color: isDark
                      ? const Color(0xFF94A3B8)
                      : const Color(0xFF64748B),
                ),
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          _applyFilter('');
                          setState(() => _currentPage = 1);
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        ElevatedButton.icon(
          onPressed: () => _fetchLiveRecords(force: true),
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: const Text('Refresh'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 44),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const AdminCardListShimmer(itemCount: 6);
    }

    if (_errorMessage != null) {
      return Center(
        child: Container(
          padding: const EdgeInsets.all(24),
          constraints: const BoxConstraints(maxWidth: 480),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: Colors.red,
                size: 48,
              ),
              const SizedBox(height: 12),
              Text(
                'Failed to load live records',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => _fetchLiveRecords(force: true),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Try Again'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_filteredRecords.isEmpty) {
      final isSearching = _searchController.text.trim().isNotEmpty;
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.primaryLight.withValues(alpha: 0.4),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.video_library_outlined,
                size: 56,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isSearching
                  ? 'No matching records found'
                  : 'No live records found',
              style: AppTextStyles.titleMedium.copyWith(
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isSearching
                  ? 'Try searching with a different keyword or course name.'
                  : 'Live sessions flagged with "Record" in Add Lesson will appear here.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySmall.copyWith(
                color: Theme.of(
                  context,
                ).textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: isSearching
                  ? () {
                      _searchController.clear();
                      setState(() {
                        _applyFilter('');
                        _currentPage = 1;
                      });
                    }
                  : () => _fetchLiveRecords(force: true),
              icon: Icon(
                isSearching ? Icons.clear_rounded : Icons.refresh_rounded,
                size: 18,
              ),
              label: Text(isSearching ? 'Clear Search' : 'Refresh Records'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.primary),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final totalRows = _filteredRecords.length;
    final totalPages = totalRows == 0 ? 1 : (totalRows / _pageSize).ceil();
    final validPage = _currentPage.clamp(1, totalPages);
    final startIndex = (validPage - 1) * _pageSize;
    final endIndex = (startIndex + _pageSize).clamp(0, totalRows);
    final pageItems = totalRows > 0
        ? _filteredRecords.sublist(startIndex, endIndex)
        : <LiveRecordModel>[];

    return RefreshIndicator(
      onRefresh: () => _fetchLiveRecords(force: true),
      color: AppColors.primary,
      child: Column(
        children: [
          Expanded(
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: pageItems.length,
              separatorBuilder: (context, index) => const SizedBox(height: 18),
              itemBuilder: (context, index) {
                final record = pageItems[index];
                return _buildRecordCard(record);
              },
            ),
          ),
          if (totalRows > 0)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: AdminPagination(
                currentPage: validPage,
                totalPages: totalPages,
                totalRows: totalRows,
                rowsPerPage: _pageSize,
                onPageChanged: (page) {
                  setState(() => _currentPage = page);
                },
                onRowsPerPageChanged: (size) {
                  setState(() {
                    _pageSize = size;
                    _currentPage = 1;
                  });
                },
              ),
            ),
        ],
      ),
    );
  }

  // ── Record Tile / Card Builder ───────────────────────────────────────

  Widget _buildRecordCard(LiveRecordModel record) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final session = _activeRecordings[record.id];
    final bool isRecordingActive = session?.isRecording == true;
    final bool isPaused = session?.isPaused == true;
    final bool hasRecordedVideo = record.hasRecording;

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isRecordingActive
              ? Colors.redAccent.withValues(alpha: 0.6)
              : Theme.of(context).dividerColor,
          width: isRecordingActive ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: isRecordingActive
                ? Colors.red.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Row 1: Contextual Origin Badges (Course, Module, Lesson) ────────
          _buildContextualBadgesRow(
            record,
            isDark,
            isRecordingActive,
            isPaused,
          ),

          const SizedBox(height: 16),

          // ── Row 2: Stream Link OR Recorded Video Player ────────────────────
          if (hasRecordedVideo) ...[
            // REPLACED: Show Newly Recorded Video Player
            LiveRecordInlinePlayer(
              videoUrl: record.recordingFileUrl,
              s3Key: record.s3Key,
              title: '${record.courseTitle} • ${record.lessonTitle}',
              fileSizeText: record.formattedFileSize,
              durationText: record.formattedDurationMMSS,
              initialDurationSeconds: record.duration > 0 ? record.duration : null,
            ),
          ] else ...[
            // ORIGINAL: Live Stream URL / Meeting Link Section
            _buildStreamLinkSection(record, isDark),
          ],

          const SizedBox(height: 18),
          Divider(height: 1, color: Theme.of(context).dividerColor),
          const SizedBox(height: 14),

          // ── Row 3: Bottom Action Section ──────────────────────────────────
          _buildBottomActionSection(
            record,
            isDark,
            isRecordingActive,
            isPaused,
            hasRecordedVideo,
          ),
        ],
      ),
    );
  }

  /// Contextual data badges showing Course Name, Module Name, and Lesson Title
  Widget _buildContextualBadgesRow(
    LiveRecordModel record,
    bool isDark,
    bool isRecordingActive,
    bool isPaused,
  ) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        // 1. Course Name Badge
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.primaryLight.withValues(
              alpha: isDark ? 0.25 : 0.9,
            ),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.school_rounded,
                size: 14,
                color: AppColors.primary,
              ),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 180),
                child: Text(
                  record.courseTitle.isNotEmpty
                      ? record.courseTitle
                      : 'Homeopathy Course',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),

        // 2. Module Name Badge
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : AppColors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.folder_outlined,
                size: 14,
                color: AppColors.textMuted,
              ),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 160),
                child: Text(
                  record.moduleName.isNotEmpty ? record.moduleName : 'Module',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),

        // 3. Lesson Title Badge
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0F172A) : AppColors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.play_lesson_rounded,
                size: 14,
                color: AppColors.textPrimary,
              ),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 200),
                child: Text(
                  record.lessonTitle.isNotEmpty ? record.lessonTitle : 'Lesson',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),

        // 4. File Size & Duration Badges (When recorded)
        if (record.hasRecording) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0F172A) : AppColors.successBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: AppColors.success.withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.sd_storage_outlined,
                  size: 13,
                  color: AppColors.successText,
                ),
                const SizedBox(width: 5),
                Text(
                  record.formattedFileSize,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.successText,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0F172A) : AppColors.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.timelapse_rounded,
                  size: 13,
                  color: AppColors.textMuted,
                ),
                const SizedBox(width: 5),
                Text(
                  '${record.formattedDurationMMSS} (${record.formattedDuration})',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],

        // 5. Status Indicator Badge
        _buildStatusBadge(record, isDark, isRecordingActive, isPaused),
      ],
    );
  }

  Widget _buildStatusBadge(
    LiveRecordModel record,
    bool isDark,
    bool isRecordingActive,
    bool isPaused,
  ) {
    if (isRecordingActive) {
      final session = _activeRecordings[record.id];
      final elapsed = session?.elapsedSeconds ?? 0;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isPaused
              ? (isDark
                    ? Colors.amber.shade900.withValues(alpha: 0.4)
                    : Colors.amber.shade100)
              : (isDark
                    ? Colors.red.shade900.withValues(alpha: 0.5)
                    : Colors.red.shade50),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isPaused ? Colors.amber : Colors.redAccent,
            width: 1.2,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isPaused ? Colors.amber.shade700 : Colors.redAccent,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              isPaused
                  ? 'PAUSED (${_formatTimerSeconds(elapsed)})'
                  : 'REC ${_formatTimerSeconds(elapsed)}',
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: isPaused
                    ? (isDark ? Colors.amber.shade300 : Colors.amber.shade900)
                    : (isDark ? Colors.red.shade200 : Colors.redAccent),
              ),
            ),
          ],
        ),
      );
    }

    if (record.hasRecording) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isDark
              ? const Color(0xFF064E3B).withValues(alpha: 0.5)
              : AppColors.successBg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.successText,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              'Recording Ready (${record.formattedDurationMMSS} • ${record.formattedFileSize})',
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: AppColors.successText,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            record.status.toLowerCase() == 'pending'
                ? 'Pending Recording'
                : (record.status.isNotEmpty
                      ? '${record.status[0].toUpperCase()}${record.status.substring(1)}'
                      : 'Pending Recording'),
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Theme.of(
                context,
              ).textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }

  /// Live Class Stream URL section (replaced when recorded)
  Widget _buildStreamLinkSection(LiveRecordModel record, bool isDark) {
    final streamUrl = record.liveClassUrl;
    final hasUrl = streamUrl.trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.link_rounded,
                size: 16,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              Text(
                'Live Class Stream URL / Meeting Link',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Theme.of(context).dividerColor),
                  ),
                  child: SelectableText(
                    hasUrl ? streamUrl : 'No live stream URL specified',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: hasUrl
                          ? Theme.of(context).colorScheme.onSurface
                          : Theme.of(context).textTheme.bodyMedium?.color
                                ?.withValues(alpha: 0.5),
                    ),
                    maxLines: 1,
                  ),
                ),
              ),
              if (hasUrl) ...[
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  tooltip: 'Copy Stream Link',
                  onPressed: () => _copyToClipboard(streamUrl),
                ),
                OutlinedButton.icon(
                  onPressed: () => _openLink(streamUrl),
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: const Text('Open Stream'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF6366F1),
                    side: const BorderSide(color: Color(0xFF6366F1)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  /// Bottom action section with dynamic interactive buttons
  Widget _buildBottomActionSection(
    LiveRecordModel record,
    bool isDark,
    bool isRecordingActive,
    bool isPaused,
    bool hasRecordedVideo,
  ) {
    final recordKey = record.id.isNotEmpty ? record.id : record.lessonId;
    final isDeleting = _deletingRecordIds.contains(recordKey);

    return Row(
      children: [
        // Left side: Metadata date, file size, and duration length
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (record.formattedDate.isNotEmpty)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 13,
                    color: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.color?.withValues(alpha: 0.6),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    record.formattedDate,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: Theme.of(
                        context,
                      ).textTheme.bodyMedium?.color?.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
            if (hasRecordedVideo) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0F172A)
                      : const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: const Color(0xFF3B82F6).withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.sd_storage_outlined,
                      size: 13,
                      color: Color(0xFF2563EB),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Size: ${record.formattedFileSize}',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF2563EB),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF064E3B).withValues(alpha: 0.25)
                      : const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: const Color(0xFF10B981).withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.timelapse_rounded,
                      size: 13,
                      color: Color(0xFF059669),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Length: ${record.formattedDurationMMSS}',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF059669),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),

        const Spacer(),

        // Right side: Interactive Recording Actions
        if (isRecordingActive) ...[
          // ── State 1: Recording in progress -> Pause/Resume and Stop buttons
          ElevatedButton.icon(
            onPressed: () => _togglePauseResume(record),
            icon: Icon(
              isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
              size: 18,
            ),
            label: Text(isPaused ? 'Resume' : 'Pause'),
            style: ElevatedButton.styleFrom(
              backgroundColor: isPaused
                  ? Colors.blue.shade700
                  : Colors.amber.shade800,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              elevation: 0,
            ),
          ),
          const SizedBox(width: 10),
          ElevatedButton.icon(
            onPressed: () => _stopRecording(record),
            icon: const Icon(Icons.stop_rounded, size: 18),
            label: const Text('Stop'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              elevation: 0,
            ),
          ),
        ] else if (hasRecordedVideo) ...[
          // ── State 2: Uploaded / Recorded -> Download and Delete buttons
          ElevatedButton.icon(
            onPressed: () => _handleDownload(record),
            icon: const Icon(Icons.download_rounded, size: 18),
            label: const Text('Download'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0284C7),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              elevation: 0,
            ),
          ),
          const SizedBox(width: 10),
          OutlinedButton.icon(
            onPressed: isDeleting ? null : () => _handleDelete(record),
            icon: isDeleting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.redAccent,
                    ),
                  )
                : const Icon(Icons.delete_outline_rounded, size: 18),
            label: const Text('Delete'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.redAccent,
              side: const BorderSide(color: Colors.redAccent),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ] else ...[
          // ── State 3: Not recording yet -> Start Recording button
          ElevatedButton.icon(
            onPressed: () => _startRecording(record),
            icon: const Icon(
              Icons.fiber_manual_record,
              color: Colors.white,
              size: 16,
            ),
            label: const Text('Start Recording'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              elevation: 0,
            ),
          ),
          const SizedBox(width: 10),
          OutlinedButton.icon(
            onPressed: isDeleting ? null : () => _handleDelete(record),
            icon: isDeleting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.redAccent,
                    ),
                  )
                : const Icon(Icons.delete_outline_rounded, size: 18),
            label: const Text('Delete'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.redAccent,
              side: const BorderSide(color: Colors.redAccent),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
