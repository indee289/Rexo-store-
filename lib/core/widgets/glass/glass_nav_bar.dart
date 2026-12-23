import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';

/// One destination in a [GlassNavBar].
class GlassNavItem {
  const GlassNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.badgeCount,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int? badgeCount;
}

/// Fixed destinations with full-width hit targets and a slim active rule.
class GlassNavBar extends StatelessWidget {
  const GlassNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<GlassNavItem> items;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      child: SafeArea(
        top: false,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: Row(
            children: [
              for (int i = 0; i < items.length; i++)
                Expanded(child: _destination(items[i], i)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _destination(GlassNavItem item, int index) {
    final active = currentIndex == index;
    final ink = active ? AppColors.primary : AppColors.textSecondary;
    return Semantics(
      selected: active,
      button: true,
      child: InkWell(
        onTap: () => onTap(index),
        child: SizedBox(
          height: 68,
          child: Column(children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              color: AppColors.primary,
              width: active ? 32 : 0,
              height: 3,
            ),
            const SizedBox(height: 9),
            Badge(
              isLabelVisible: (item.badgeCount ?? 0) > 0,
              label: Text('${item.badgeCount ?? 0}'),
              child: Icon(active ? item.activeIcon : item.icon, size: 23, color: ink),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(item.label, maxLines: 1, style: AppTextStyles.caption1.copyWith(
                  color: ink, fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                )),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
