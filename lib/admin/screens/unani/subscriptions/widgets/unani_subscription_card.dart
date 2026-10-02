import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:homeopathy/admin/screens/unani/subscriptions/models/unani_subscription_model.dart';
import 'delete_unani_subscription_dialog.dart';
import 'edit_unani_subscription_dialog.dart';

// --- Design Tokens (White Coat Academy Editorial Palette) ---
const Color _burgundy = Color(0xFF711322);
const Color _navy = Color(0xFF17222F);
const Color _gold = Color(0xFFBD851E);
const Color _cream = Color(0xFFFAF7F4);
const Color _cardBg = Color(0xFFFFFFFF);
const Color _border = Color(0xFFEDE8E3);
const Color _textPrimary = Color(0xFF17222F);
const Color _textMuted = Color(0xFF6B7280);
const Color _green = Color(0xFF15803D);

class UnaniSubscriptionCard extends StatefulWidget {
  final UnaniSubscriptionModel plan;
  final Function(UnaniSubscriptionModel) onUpdate;
  final Function(UnaniSubscriptionModel) onDelete;

  const UnaniSubscriptionCard({
    super.key,
    required this.plan,
    required this.onUpdate,
    required this.onDelete,
  });

  @override
  State<UnaniSubscriptionCard> createState() => _UnaniSubscriptionCardState();
}

class _UnaniSubscriptionCardState extends State<UnaniSubscriptionCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.plan;
    final isPopular = p.isPopular;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      cursor: SystemMouseCursors.click,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0.0, _isHovered ? -6.0 : 0.0, 0.0),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _isHovered ? _gold.withValues(alpha: 0.55) : _border,
            width: 1.4,
          ),
          boxShadow: [
            BoxShadow(
              color: _burgundy.withValues(alpha: _isHovered ? 0.10 : 0.05),
              blurRadius: _isHovered ? 28 : 14,
              offset: _isHovered ? const Offset(0, 10) : const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _HeaderBar(plan: p, isPopular: isPopular),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _PriceRow(plan: p),
                      const SizedBox(height: 12),
                      if (p.description.trim().isNotEmpty) ...[
                        Text(
                          p.description,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: _textMuted,
                            height: 1.45,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 14),
                      ],
                      Container(height: 1, color: _border),
                      const SizedBox(height: 14),
                      Text(
                        "What's included",
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.9,
                          color: _gold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Expanded(child: _FeatureList(features: p.features)),
                    ],
                  ),
                ),
              ),
              _AdminActionBar(
                plan: p,
                onUpdate: widget.onUpdate,
                onDelete: widget.onDelete,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// --- Header Bar ---
class _HeaderBar extends StatelessWidget {
  final UnaniSubscriptionModel plan;
  final bool isPopular;

  const _HeaderBar({required this.plan, required this.isPopular});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isPopular
              ? [_burgundy, const Color(0xFF4A0E1A)]
              : [_navy, const Color(0xFF0F1922)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: plan.isActive
                      ? const Color(0xFF15803D).withValues(alpha: 0.25)
                      : Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: plan.isActive
                        ? const Color(0xFF4ADE80).withValues(alpha: 0.5)
                        : Colors.white.withValues(alpha: 0.2),
                    width: 0.8,
                  ),
                ),
                child: Text(
                  plan.isActive ? 'Active' : 'Inactive',
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                    color: plan.isActive
                        ? const Color(0xFF4ADE80)
                        : Colors.white.withValues(alpha: 0.6),
                  ),
                ),
              ),
              if (isPopular) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: _gold.withValues(alpha: 0.20),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _gold.withValues(alpha: 0.55),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.star_rounded,
                        size: 9,
                        color: _gold.withValues(alpha: 0.9),
                      ),
                      const SizedBox(width: 3),
                      Text(
                        'POPULAR',
                        style: GoogleFonts.inter(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: _gold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Text(
            plan.planName,
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: -0.3,
              height: 1.15,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            plan.billingCycle,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Colors.white.withValues(alpha: 0.60),
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

// --- Price Row ---
class _PriceRow extends StatelessWidget {
  final UnaniSubscriptionModel plan;
  const _PriceRow({required this.plan});

  @override
  Widget build(BuildContext context) {
    final suffix = plan.billingSuffix?.trim() ?? '';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          'Rs.',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: _burgundy,
          ),
        ),
        const SizedBox(width: 2),
        Text(
          plan.price.toStringAsFixed(0),
          style: GoogleFonts.inter(
            fontSize: 36,
            fontWeight: FontWeight.w900,
            color: _navy,
            letterSpacing: -1.0,
            height: 1.0,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          suffix.isNotEmpty ? suffix : '/ ${plan.billingCycle.toLowerCase()}',
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: _textMuted,
          ),
        ),
      ],
    );
  }
}

// --- Feature List ---
class _FeatureList extends StatelessWidget {
  final List<String> features;
  const _FeatureList({required this.features});

  @override
  Widget build(BuildContext context) {
    if (features.isEmpty) {
      return Text(
        'No features listed.',
        style: GoogleFonts.inter(fontSize: 12, color: _textMuted),
      );
    }
    return ListView.builder(
      physics: const NeverScrollableScrollPhysics(),
      itemCount: features.length,
      itemBuilder: (_, i) => Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 1),
              width: 17,
              height: 17,
              decoration: BoxDecoration(
                color: const Color(0xFFDCFCE7),
                shape: BoxShape.circle,
                border: Border.all(
                  color: _green.withValues(alpha: 0.35),
                  width: 0.8,
                ),
              ),
              child: const Icon(Icons.check, size: 10, color: _green),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                features[i],
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  color: _textPrimary,
                  height: 1.4,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --- Admin Action Bar ---
class _AdminActionBar extends StatelessWidget {
  final UnaniSubscriptionModel plan;
  final Function(UnaniSubscriptionModel) onUpdate;
  final Function(UnaniSubscriptionModel) onDelete;

  const _AdminActionBar({
    required this.plan,
    required this.onUpdate,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: _cream,
        border: Border(top: BorderSide(color: _border, width: 1)),
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (ctx) => UnaniEditSubscriptionDialog(
                    plan: plan,
                    onUpdate: onUpdate,
                  ),
                );
              },
              icon: const Icon(Icons.edit_outlined, size: 15),
              label: Text(
                'Edit Plan',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: _burgundy,
                side: BorderSide(color: _burgundy.withValues(alpha: 0.35)),
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            height: 40,
            width: 40,
            child: IconButton(
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (ctx) => UnaniDeleteSubscriptionDialog(
                    planName: plan.planName,
                    onDelete: () => onDelete(plan),
                  ),
                );
              },
              icon: const Icon(Icons.delete_outline_rounded, size: 17),
              tooltip: 'Delete Plan',
              color: const Color(0xFFEF4444),
              padding: EdgeInsets.zero,
              style: IconButton.styleFrom(
                backgroundColor: const Color(
                  0xFFEF4444,
                ).withValues(alpha: 0.10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
