import 'package:flutter/material.dart';

enum AdminMenuSection {
  overview('OVERVIEW'),
  Academics('ACADEMICS'),
  unani('UNANI');

  final String title;
  const AdminMenuSection(this.title);
}

enum AdminMenuItem {
  // Overview
  dashboard(AdminMenuSection.overview, 'Dashboard', Icons.dashboard_rounded),

  // Academics
  students(AdminMenuSection.Academics, ' Students', Icons.people,),
   faculty(AdminMenuSection.Academics, 'Faculty', Icons.person_rounded),
  courses(AdminMenuSection.Academics, 'Courses', Icons.menu_book_rounded),
  liveRecords(AdminMenuSection.Academics, 'Live Records', Icons.video_library_rounded),
  grandmocktest(AdminMenuSection.Academics, 'Exams', Icons.fact_check_rounded),
  testHistory(AdminMenuSection.Academics, 'Test History', Icons.history_rounded),
  subscriptions(AdminMenuSection.overview, 'Subscription Plans', Icons.card_membership_rounded),

  // UNANI
  unaniExams(AdminMenuSection.unani, 'Exams', Icons.assignment_outlined),
  unaniTestHistory(AdminMenuSection.unani, 'Test History', Icons.history_rounded),
  unaniSubscriptions(AdminMenuSection.unani, 'Subscription Plans', Icons.card_membership_rounded),
  unaniRankHolders(AdminMenuSection.unani, 'Rank Holders', Icons.emoji_events_outlined);
  unaniRankHolders(AdminMenuSection.unani, 'Rank Holders', Icons.emoji_events_outlined),
  unaniReviews(AdminMenuSection.unani, 'Reviews', Icons.rate_review_outlined),
  unaniSubscriptions(AdminMenuSection.unani, 'Subscription Plans', Icons.card_membership_rounded);


  final AdminMenuSection section;
  final String label;
  final IconData icon;

  const AdminMenuItem(this.section, this.label, this.icon);
}

