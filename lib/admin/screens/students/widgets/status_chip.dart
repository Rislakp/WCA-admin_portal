import 'package:flutter/material.dart';
import '../subscription/subscription_ui_models.dart';

class StatusChip extends StatelessWidget {
  final String status;

  const StatusChip({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    return WcaStatusBadge(label: status);
  }
}
