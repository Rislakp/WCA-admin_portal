import 'package:flutter/material.dart';

enum AdminMenuSection {
  overview('OVERVIEW'),
  unani('UNANI');

  final String title;
  const AdminMenuSection(this.title);
}

enum AdminMenuItem {
  // Overview
  dashboard(AdminMenuSection.overview, 'Dashboard', Icons.dashboard_rounded),

  // Academics
  students(AdminMenuSection.overview, ' Students', Icons.people,),
  courses(AdminMenuSection.overview, 'Courses', Icons.menu_book_rounded),
  liveRecords(AdminMenuSection.overview, 'Live Records', Icons.video_library_rounded),
  faculty(AdminMenuSection.overview, 'Faculty', Icons.person_rounded),
  grandmocktest(AdminMenuSection.overview, 'Exams', Icons.fact_check_rounded),
  testHistory(AdminMenuSection.overview, 'Test History', Icons.history_rounded),
  subscriptions(AdminMenuSection.overview, 'Subscription Plans', Icons.card_membership_rounded),

  // UNANI
  unaniCourses(AdminMenuSection.unani, 'Courses', Icons.book_outlined),
  unaniExams(AdminMenuSection.unani, 'Exams', Icons.assignment_outlined),
  unaniTestHistory(AdminMenuSection.unani, 'Test History', Icons.history),
  unaniRankHistory(AdminMenuSection.unani, 'Rank ', Icons.history);
  
  // unaniRange(AdminMenuSection.unani,'Range', 'Range', Icons.rank_rounded);

  final AdminMenuSection section;
  final String label;
  final IconData icon;

  const AdminMenuItem(this.section, this.label, this.icon);
}
