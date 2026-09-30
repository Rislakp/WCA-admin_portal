import 'package:flutter/material.dart';
import '../admin/widgets/common/app_shimmer.dart';

class LoadingWidget extends StatelessWidget {
  const LoadingWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return const AdminCardListShimmer(itemCount: 5);
  }
}
