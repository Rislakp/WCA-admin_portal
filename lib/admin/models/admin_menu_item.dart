import 'package:flutter/material.dart';

enum AdminMenuSection {
  overview('OVERVIEW'),
  academics('ACADEMICS'),
  unani('UNANI');

  final String title;
  const AdminMenuSection(this.title);
}

enum AdminMenuItem {
  // Overview
  dashboard(AdminMenuSection.overview, 'Dashboard', Icons.dashboard_rounded),

  // Academics
  queries(
    AdminMenuSection.academics,
    'Queries',
    Icons.pending_actions_rounded,
  ),
  students(AdminMenuSection.academics, ' Students', Icons.people),
  faculty(AdminMenuSection.academics, 'Faculty', Icons.person_rounded),
  courses(AdminMenuSection.academics, 'Courses', Icons.menu_book_rounded),
  liveRecords(
    AdminMenuSection.academics,
    'Live Records',
    Icons.video_library_rounded,
  ),
  grandmocktest(AdminMenuSection.academics, 'Exams', Icons.fact_check_rounded),
  testHistory(
    AdminMenuSection.academics,
    'Test History',
    Icons.history_rounded,
  ),
  subscriptions(
    AdminMenuSection.overview,
    'Subscription Plans',
    Icons.card_membership_rounded,
  ),
  activityHistory(
    AdminMenuSection.overview,
    'Activity History',
    Icons.manage_history_rounded,
  ),

  // UNANI
  unaniExams(AdminMenuSection.unani, 'Exams', Icons.assignment_outlined),
  unaniTestHistory(
    AdminMenuSection.unani,
    'Test History',
    Icons.history_rounded,
  ),
  unaniRankHolders(
    AdminMenuSection.unani,
    'Rank Holders',
    Icons.emoji_events_outlined,
  ),
  unaniReviews(AdminMenuSection.unani, 'Reviews', Icons.rate_review_outlined),
  unaniSubscriptions(
    AdminMenuSection.unani,
    'Subscription Plans',
    Icons.card_membership_rounded,
  );

  final AdminMenuSection section;
  final String label;
  final IconData icon;

  const AdminMenuItem(this.section, this.label, this.icon);
}
