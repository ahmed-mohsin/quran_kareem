import 'package:flutter/material.dart';

import '../theme/app_colors_extension.dart';
import 'responsive_scope.dart';
import 'screen_type.dart';

/// وجهة تنقل رئيسية في الهيكل الأساسي للتطبيق
@immutable
class AppDestination {
  const AppDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// الهيكل المتجاوب العام للتطبيق (Adaptive App Shell):
/// - موبايل رأسي أو قابل للطي بمفصلة عمودية -> شريط تنقل سفلي أنيق (يختفي في وضع القراءة الغامرة)
/// - تابلت أو موبايل أفقي -> شريط جانبي مدمج (NavigationRail)
/// - ماك بوك أو ويب عريض -> قائمة جانبية موسعة (Extended Sidebar) مع هوية التطبيق وأدوات سريعة
class AdaptiveAppShell extends StatelessWidget {
  const AdaptiveAppShell({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
    required this.body,
    this.sidebarFooter,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<AppDestination> destinations;
  final Widget body;
  final Widget? sidebarFooter;

  @override
  Widget build(BuildContext context) {
    final layout = ResponsiveScope.of(context);
    final responsiveController = ResponsiveScope.controllerOf(context);
    final immersive = responsiveController.immersiveReading && selectedIndex == 0;

    return switch (layout.navigationType) {
      NavigationLayoutType.bottomBar => Scaffold(
        body: body,
        bottomNavigationBar: AnimatedSlide(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          offset: immersive ? const Offset(0, 1.2) : Offset.zero,
          child: immersive
              ? const SizedBox.shrink()
              : NavigationBar(
                  selectedIndex: selectedIndex,
                  onDestinationSelected: onDestinationSelected,
                  height: 66,
                  destinations: [
                    for (final dest in destinations)
                      NavigationDestination(
                        icon: Icon(dest.icon),
                        selectedIcon: Icon(dest.selectedIcon),
                        label: dest.label,
                      ),
                  ],
                ),
        ),
      ),
      NavigationLayoutType.compactRail => Scaffold(
        body: Row(
          children: [
            if (!immersive) ...[
              SafeArea(
                left: false,
                child: NavigationRail(
                  selectedIndex: selectedIndex,
                  onDestinationSelected: onDestinationSelected,
                  labelType: NavigationRailLabelType.all,
                  leading: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Icon(
                      Icons.auto_stories_rounded,
                      color: Theme.of(context).colorScheme.primary,
                      size: 28,
                    ),
                  ),
                  trailing: sidebarFooter != null
                      ? Expanded(
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: sidebarFooter,
                            ),
                          ),
                        )
                      : null,
                  destinations: [
                    for (final dest in destinations)
                      NavigationRailDestination(
                        icon: Icon(dest.icon),
                        selectedIcon: Icon(dest.selectedIcon),
                        label: Text(dest.label),
                      ),
                  ],
                ),
              ),
              const VerticalDivider(width: 1),
            ],
            Expanded(child: body),
          ],
        ),
      ),
      NavigationLayoutType.extendedSidebar => Scaffold(
        body: Row(
          children: [
            if (!immersive) ...[
              _ExtendedDesktopSidebar(
                selectedIndex: selectedIndex,
                onDestinationSelected: onDestinationSelected,
                destinations: destinations,
                footer: sidebarFooter,
              ),
              const VerticalDivider(width: 1),
            ],
            Expanded(child: body),
          ],
        ),
      ),
    };
  }
}

class _ExtendedDesktopSidebar extends StatelessWidget {
  const _ExtendedDesktopSidebar({
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
    this.footer,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<AppDestination> destinations;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final customColors = context.colors;
    final layout = ResponsiveScope.of(context);

    return Container(
      width: 248,
      color: customColors.bottomNavBg,
      child: SafeArea(
        left: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // شعار التطبيق وهوية سطح المكتب / الويب
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: colorScheme.primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.auto_stories_rounded,
                        color: colorScheme.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'القرآن الكريم',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'والأذكار اليومية',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              for (int i = 0; i < destinations.length; i++) ...[
                _SidebarItemTile(
                  destination: destinations[i],
                  selected: i == selectedIndex,
                  onTap: () => onDestinationSelected(i),
                ),
                const SizedBox(height: 6),
              ],
              const Spacer(),
              // بطاقة حالة الشاشة الحالية للتأكيد البصري على التجاوب
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest.withValues(
                    alpha: 0.65,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Row(
                  children: [
                    Icon(
                      layout.formFactor.icon,
                      size: 18,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${layout.formFactor.labelAr} • ${layout.mushafSpreadMode.labelAr}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (footer != null) ...[
                const SizedBox(height: 12),
                footer!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarItemTile extends StatelessWidget {
  const _SidebarItemTile({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final AppDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: selected
          ? colorScheme.primary.withValues(alpha: 0.14)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(
                selected ? destination.selectedIcon : destination.icon,
                color: selected
                    ? colorScheme.primary
                    : colorScheme.onSurfaceVariant,
                size: 22,
              ),
              const SizedBox(width: 12),
              Text(
                destination.label,
                style: TextStyle(
                  color: selected ? colorScheme.primary : colorScheme.onSurface,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
