import 'package:flutter/material.dart';
import 'package:homeopathy/admin/providers/course_management_provider.dart';
import 'package:homeopathy/admin/screen/course/widget/course_content_section.dart';
import 'package:homeopathy/admin/screen/course/widget/course_hero_card.dart';
import 'package:homeopathy/admin/screen/course/widget/course_progress_card.dart';
import 'package:homeopathy/admin/screen/course/widget/demo_video_card.dart';
import 'package:homeopathy/admin/screen/course/widget/quick_actions_card.dart';
import 'package:homeopathy/admin/screen/course/widget/top_header.dart';
import 'package:homeopathy/admin/screen/course/widget/version_history_card.dart';
import 'package:provider/provider.dart';
import 'package:homeopathy/admin/widgets/common/app_shimmer.dart';
import 'package:homeopathy/models/demo_video_model.dart';
import 'package:homeopathy/services/demo_video_api_service.dart';

class CourseDetailsScreen extends StatefulWidget {
  final String courseId;

  const CourseDetailsScreen({super.key, required this.courseId});

  @override
  State<CourseDetailsScreen> createState() => _CourseDetailsScreenState();
}

class _CourseDetailsScreenState extends State<CourseDetailsScreen> {
  DemoVideo? _demoVideo;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<CourseManagementNotifier>(
        context,
        listen: false,
      ).fetchCourseDetails(widget.courseId);
      _fetchDemoVideo();
    });
  }

  Future<void> _fetchDemoVideo() async {
    try {
      final videos = await DemoVideoApiService().getDemoVideosByCourse(
        widget.courseId,
      );
      if (!mounted) return;
      setState(() {
        _demoVideo = videos.isEmpty ? null : videos.first;
      });
    } catch (error) {
      debugPrint(
        'Failed to load demo video for course ${widget.courseId}: $error',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CourseManagementNotifier>();
    final isDesktop = MediaQuery.of(context).size.width >= 1024;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: provider.isLoading && provider.selectedCourseData == null
          ? const AdminDetailsShimmer()
          : provider.selectedCourseData == null
          ? const Center(
              child: Text(
                'Failed to load course details.',
                style: TextStyle(
                  color: Colors.red,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
            )
          : Column(
              children: [
                CourseDetailsHeader(
                  courseTitle: provider.selectedCourseData!.title,
                  onBack: () => Navigator.of(context).pop(),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24.0),
                    child: isDesktop
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 7,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    CourseHeroCard(
                                      course: provider.selectedCourseData!,
                                    ),
                                    const SizedBox(height: 24),
                                    CourseContentSection(
                                      course: provider.selectedCourseData!,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 24),
                              Expanded(
                                flex: 3,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    DemoVideoCard(
                                      demo: _demoVideo,
                                      demoVideoId: _demoVideo?.id,
                                      courseId: widget.courseId,
                                      title: _demoVideo?.title,
                                      duration: _demoVideo?.duration,
                                      thumbnailUrl: _demoVideo?.thumbnailUrl,
                                      videoUrl: _demoVideo?.videoUrl,
                                    ),
                                    const SizedBox(height: 24),
                                    CourseProgressCard(
                                      totalLessons: provider
                                          .selectedCourseData!
                                          .modules
                                          .fold<int>(
                                            0,
                                            (sum, m) => sum + m.lessons.length,
                                          ),
                                      publishedLessons: provider
                                          .selectedCourseData!
                                          .modules
                                          .fold<int>(
                                            0,
                                            (sum, m) =>
                                                sum +
                                                m.lessons
                                                    .where(
                                                      (l) =>
                                                          l.status
                                                              .toLowerCase() ==
                                                          'published',
                                                    )
                                                    .length,
                                          ),
                                    ),
                                    const SizedBox(height: 24),
                                    VersionHistoryCard(
                                      history: provider.versionHistory,
                                      errorMessage:
                                          provider.versionHistoryErrorMessage,
                                    ),
                                    const SizedBox(height: 24),
                                    QuickActionsCard(
                                      course: provider.selectedCourseData!,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              CourseHeroCard(
                                course: provider.selectedCourseData!,
                              ),
                              const SizedBox(height: 24),
                              DemoVideoCard(
                                demo: _demoVideo,
                                demoVideoId: _demoVideo?.id,
                                courseId: widget.courseId,
                                title: _demoVideo?.title,
                                duration: _demoVideo?.duration,
                                thumbnailUrl: _demoVideo?.thumbnailUrl,
                                videoUrl: _demoVideo?.videoUrl,
                              ),
                              const SizedBox(height: 24),
                              CourseProgressCard(
                                totalLessons: provider
                                    .selectedCourseData!
                                    .modules
                                    .fold<int>(
                                      0,
                                      (sum, m) => sum + m.lessons.length,
                                    ),
                                publishedLessons: provider
                                    .selectedCourseData!
                                    .modules
                                    .fold<int>(
                                      0,
                                      (sum, m) =>
                                          sum +
                                          m.lessons
                                              .where(
                                                (l) =>
                                                    l.status.toLowerCase() ==
                                                    'published',
                                              )
                                              .length,
                                    ),
                              ),
                              const SizedBox(height: 24),
                              CourseContentSection(
                                course: provider.selectedCourseData!,
                              ),
                              const SizedBox(height: 24),
                              VersionHistoryCard(
                                history: provider.versionHistory,
                                errorMessage:
                                    provider.versionHistoryErrorMessage,
                              ),
                              const SizedBox(height: 24),
                              QuickActionsCard(
                                course: provider.selectedCourseData!,
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
    );
  }
}
