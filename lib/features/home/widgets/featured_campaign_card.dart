import 'package:flutter/material.dart';
import 'package:rexo_marketplace/core/icons/app_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/cached_image.dart';
import '../../../core/widgets/glass/glass.dart';

/// View model for a discover-style campaign card.
class FeaturedCampaignData {
  final String id;
  final String title;
  final String category; // e.g. "Clipping"
  final String imageUrl;
  final bool private;
  final List<String> platforms; // e.g. ["instagram","tiktok"]
  final int filled;
  final int slots;
  final String budgetText; // e.g. "₹10,000"
  final String rateText; // e.g. "₹2,500 / 1M"

  const FeaturedCampaignData({
    required this.id,
    required this.title,
    required this.category,
    required this.imageUrl,
    required this.private,
    required this.platforms,
    required this.filled,
    required this.slots,
    required this.budgetText,
    required this.rateText,
  });
}

/// A campaign brief with optional cover, creator rate and slot occupancy.
class FeaturedCampaignCard extends StatelessWidget {
  final FeaturedCampaignData data;
  final bool saved;
  final VoidCallback onTap;
  final VoidCallback onToggleSave;

  const FeaturedCampaignCard({
    super.key,
    required this.data,
    required this.saved,
    required this.onTap,
    required this.onToggleSave,
  });

  @override
  Widget build(BuildContext context) {
    final capped = data.slots > 0;
    final filled = capped ? data.filled.clamp(0, data.slots) : 0;
    return GlassCard.bare(
      onTap: onTap,
      borderRadius: AppRadius.allLg,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (data.imageUrl.isNotEmpty)
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
            child: AspectRatio(
              aspectRatio: 2.15,
              child: CachedImage(
                imageUrl: data.imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_) => ColoredBox(
                  color: AppColors.primaryBg,
                  child: Center(child: Text(data.category, style: AppTextStyles.title2)),
                ),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 10, 0),
          child: Row(children: [
            Expanded(child: Text(data.category.toUpperCase(), maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.caption1.copyWith(
                color: AppColors.primary, fontWeight: FontWeight.w800, letterSpacing: 1.1,
              ),
            )),
            _PlatformRow(platforms: data.platforms.take(4).toList(), private: data.private),
            IconButton(
              tooltip: saved ? 'Remove from saved' : 'Save campaign',
              onPressed: onToggleSave,
              icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border,
                color: saved ? AppColors.primary : AppColors.textSecondary),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(data.title, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: AppTextStyles.title3.copyWith(fontSize: 20, height: 1.18,
                letterSpacing: -0.55, color: AppColors.textPrimary, fontWeight: FontWeight.w700)),
            const Divider(height: 28, color: AppColors.separator),
            Row(children: [
              Expanded(child: _amount('Per creator', data.rateText, AppColors.primary)),
              AppSpacing.gapMd,
              Expanded(child: _amount('Budget', data.budgetText, AppColors.textPrimary)),
              const Icon(Icons.arrow_forward_rounded, size: 20, color: AppColors.textSecondary),
            ]),
            if (capped) ...[
              AppSpacing.gapLg,
              LinearProgressIndicator(
                value: filled / data.slots, minHeight: 3,
                color: AppColors.primary, backgroundColor: AppColors.surfaceAlt,
              ),
              AppSpacing.gapSm,
              Text('$filled of ${data.slots} slots filled',
                style: AppTextStyles.caption1.copyWith(color: AppColors.textSecondary)),
            ],
          ]),
        ),
      ]),
    );
  }

  Widget _amount(String label, String value, Color color) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: AppTextStyles.caption1.copyWith(color: AppColors.textSecondary)),
      AppSpacing.gapXs,
      FittedBox(fit: BoxFit.scaleDown, child: Text(value, maxLines: 1,
        style: AppTextStyles.headline.copyWith(color: color, fontWeight: FontWeight.w700))),
    ]);
  }
}

/// Lock badge plus one icon per platform.
class _PlatformRow extends StatelessWidget {
  const _PlatformRow({required this.platforms, required this.private});

  final List<String> platforms;
  final bool private;

  /// Real brand marks. Previously TikTok showed a generic music note and X,
  /// Twitter and Facebook all showed the same globe, so three platforms were
  /// indistinguishable on a card.
  static IconData _platformIcon(String p) {
    switch (p.toLowerCase()) {
      case 'instagram':
        return AppIcons.instagram;
      case 'tiktok':
        return AppIcons.tiktok;
      case 'youtube':
        return AppIcons.youtube;
      case 'x':
      case 'twitter':
        return AppIcons.x;
      case 'facebook':
        return AppIcons.facebook;
      case 'linkedin':
        return AppIcons.linkedin;
      default:
        return AppIcons.global;
    }
  }

  @override
  Widget build(BuildContext context) {
    final icons = <Widget>[];
    if (private) {
      icons.add(const Icon(AppIcons.lock_1, size: 15, color: AppColors.error));
      icons.add(const SizedBox(width: 6));
    }
    for (final p in platforms) {
      icons.add(
        Icon(_platformIcon(p), size: 15, color: AppColors.textSecondary),
      );
      icons.add(const SizedBox(width: 6));
    }
    if (icons.isEmpty) return const SizedBox.shrink();
    return Row(mainAxisSize: MainAxisSize.min, children: icons);
  }
}
