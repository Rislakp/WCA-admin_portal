import 'package:flutter/material.dart';
import 'app_shimmer.dart';

class AdminLoadingState extends StatelessWidget {
  const AdminLoadingState({super.key});

  @override
  Widget build(BuildContext context) {
    return const AdminCardListShimmer(itemCount: 5);
  }
}
