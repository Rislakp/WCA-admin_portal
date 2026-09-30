import 'package:flutter/material.dart';
import '../../../widgets/common/app_shimmer.dart';

class LoadingWidget extends StatelessWidget {
  final String? message;

  const LoadingWidget({super.key, this.message});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: message ?? 'Loading',
      child: const AdminCardListShimmer(itemCount: 5),
    );
  }
}
