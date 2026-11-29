import 'package:flutter/material.dart';

import '../storage/user_settings_storage.dart';
import '../theme/app_colors_extension.dart';
import '../theme/app_theme.dart';
import '../utils/hijri_date.dart';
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
/// - موبايل رأسي -> شريط تنقل سفلي أنيق (يختفي في وضع القراءة الغامرة)
/// - تابلت أو قابل للطي مفتوح أو موبايل أفقي -> شريط جانبي مدمج (NavigationRail) على اليمين في RTL
/// - ماك بوك أو ويب عريض -> قائمة جانبية موسعة (Extended Sidebar) مع هوية التطبيق وأدوات سريعة
class AdaptiveAppShell extends StatelessWidget {
  const AdaptiveAppShell({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
    required this.body,
    this.sidebarFooter,
    this.compactRailFooter,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<AppDestination> destinations;
  final Widget body;
  final Widget? sidebarFooter;

  /// نسخة مدمجة من التذييل تناسب عرض الشريط الجانبي الضيق (مثلاً زر أيقونة فقط)
  final Widget? compactRailFooter;

  @override
  Widget build(BuildContext context) {
    final layout = ResponsiveScope.of(context);
    final responsiveController = ResponsiveScope.controllerOf(context);
    final immersive =
        responsiveController.immersiveReading && selectedIndex == 0;

    return switch (layout.navigationType) {
      NavigationLayoutType.bottomBar => Scaffold(
        body: immersive
            ? body
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _CompactHijriHeaderStrip(),
                  Expanded(
                    child: MediaQuery.removePadding(
                      context: context,
                      removeTop: true,
                      child: body,
                    ),
                  ),
                ],
              ),
        bottomNavigationBar: AnimatedSlide(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          offset: immersive ? const Offset(0, 1.2) : Offset.zero,
          child: immersive
              ? const SizedBox.shrink()
              : _navPanelTheme(
                  context,
                  child: NavigationBar(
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
      ),
      NavigationLayoutType.compactRail => Scaffold(
        body: Row(
          children: [
            if (!immersive) ...[
              _navPanelTheme(
                context,
                child: _startSideSafeArea(
                  context,
                  child: NavigationRail(
                    selectedIndex: selectedIndex,
                    onDestinationSelected: onDestinationSelected,
                    labelType: NavigationRailLabelType.all,
                    minWidth: _railWidth,
                    leading: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: _AppBrandIcon(size: 34, borderRadius: 10),
                    ),
                    trailing: (compactRailFooter ?? sidebarFooter) != null
                        ? Expanded(
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 16),
                                child: compactRailFooter ?? sidebarFooter,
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
              ),
              const VerticalDivider(width: 1),
            ],
            Expanded(
              child: _removeStartPadding(
                context,
                enabled: !immersive,
                child: Padding(
                  // في وضع الكتاب نصف المفتوح: نعوّض عرض الشريط الجانبي من الجهة المقابلة
                  // حتى يبقى كعب المصحف منطبقاً على المفصلة الفيزيائية في منتصف الشاشة.
                  padding: EdgeInsetsDirectional.only(
                    end:
                        (!immersive &&
                            layout.foldable.isVerticalSeparation &&
                            layout.foldable.isHalfOpenedBookPosture)
                        ? _railWidth + 1
                        : 0,
                  ),
                  child: (!immersive && layout.screenSize.height >= 500)
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const _CompactHijriHeaderStrip(),
                            Expanded(
                              child: MediaQuery.removePadding(
                                context: context,
                                removeTop: true,
                                child: body,
                              ),
                            ),
                          ],
                        )
                      : body,
                ),
              ),
            ),
          ],
        ),
      ),
      NavigationLayoutType.extendedSidebar => Scaffold(
        body: Row(
          children: [
            if (!immersive) ...[
              _navPanelTheme(
                context,
                child: _ExtendedDesktopSidebar(
                  selectedIndex: selectedIndex,
                  onDestinationSelected: onDestinationSelected,
                  destinations: destinations,
                  footer: sidebarFooter,
                ),
              ),
              const VerticalDivider(width: 1),
            ],
            Expanded(
              child: _removeStartPadding(
                context,
                enabled: !immersive,
                child: body,
              ),
            ),
          ],
        ),
      ),
    };
  }

  static const double _railWidth = 80;

  /// تطبيق ثيم القوائم الجانبية الخاص (مثل الأخضر الداكن في وضع المدينة)
  static Widget _navPanelTheme(BuildContext context, {required Widget child}) {
    final navTheme = AppTheme.navPanelThemeFor(Theme.of(context));
    if (navTheme == null) return child;
    final navBg = navTheme.extension<AppCustomColors>()?.bottomNavBg;
    return Theme(
      data: navTheme,
      // تلوين المنطقة الآمنة المجاورة للشريط بنفس لونه أيضاً
      child: navBg == null ? child : ColoredBox(color: navBg, child: child),
    );
  }

  /// منطقة آمنة تراعي فقط جهة البداية (اليمين في RTL) التي يلتصق بها الشريط الجانبي
  static Widget _startSideSafeArea(
    BuildContext context, {
    required Widget child,
  }) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return SafeArea(left: !isRtl, right: isRtl, child: child);
  }

  /// إزالة الهامش الآمن لجهة البداية من المحتوى لأن الشريط الجانبي استهلكه بالفعل
  /// (يمنع ظهور فراغ فارغ بين المحتوى والشريط الجانبي)
  static Widget _removeStartPadding(
    BuildContext context, {
    required bool enabled,
    required Widget child,
  }) {
    if (!enabled) return child;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return MediaQuery.removePadding(
      context: context,
      removeLeft: !isRtl,
      removeRight: isRtl,
      child: child,
    );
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
        left: Directionality.of(context) != TextDirection.rtl,
        right: Directionality.of(context) == TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // شعار التطبيق وهوية سطح المكتب / الويب
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    const _AppBrandIcon(size: 40, borderRadius: 12),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'مؤمن',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'القرآن الكريم والأذكار',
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
              const SizedBox(height: 14),
              const _HijriDateSidebarCard(),
              const SizedBox(height: 16),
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
              if (footer != null) ...[const SizedBox(height: 12), footer!],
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

/// بطاقة التاريخ والشهر الهجري في القائمة الرئيسية لسطح المكتب والويب
class _HijriDateSidebarCard extends StatelessWidget {
  const _HijriDateSidebarCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final customColors = context.colors;

    return ValueListenableBuilder<int>(
      valueListenable: UserSettingsStorage.instance.hijriDayOffsetNotifier,
      builder: (context, dayOffset, _) {
        final hijri = HijriDate.today(dayOffset: dayOffset);

        return Material(
          color: customColors.pillBg,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            key: const ValueKey('main_menu_hijri_card'),
            borderRadius: BorderRadius.circular(14),
            onTap: () => _showHijriDateDialog(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: customColors.cardBorder),
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: customColors.navActive.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.nights_stay_rounded,
                      size: 18,
                      color: customColors.navActive,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          hijri.formattedAr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: customColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${hijri.weekdayNameAr} • ${hijri.gregorianFormattedAr}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: customColors.textMuted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// شريط هادئ مدمج لعرض التاريخ والشهر الهجري أعلى الشاشة على الموبايل والتابلت
class _CompactHijriHeaderStrip extends StatelessWidget {
  const _CompactHijriHeaderStrip();

  @override
  Widget build(BuildContext context) {
    final customColors = context.colors;
    final theme = Theme.of(context);

    return ValueListenableBuilder<int>(
      valueListenable: UserSettingsStorage.instance.hijriDayOffsetNotifier,
      builder: (context, dayOffset, _) {
        final hijri = HijriDate.today(dayOffset: dayOffset);

        return Material(
          color: customColors.bottomNavBg,
          child: SafeArea(
            bottom: false,
            child: InkWell(
              key: const ValueKey('compact_hijri_bar'),
              onTap: () => _showHijriDateDialog(context),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: customColors.divider),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.nights_stay_rounded,
                      size: 14,
                      color: customColors.navActive,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        hijri.fullFormattedAr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: customColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      Icons.expand_more_rounded,
                      size: 15,
                      color: customColors.textMuted,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

Future<void> _showHijriDateDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final theme = Theme.of(dialogContext);
      final customColors = dialogContext.colors;

      return Dialog(
        constraints: const BoxConstraints(maxWidth: 380),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: ValueListenableBuilder<int>(
          valueListenable: UserSettingsStorage.instance.hijriDayOffsetNotifier,
          builder: (context, dayOffset, _) {
            final hijri = HijriDate.today(dayOffset: dayOffset);
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.nights_stay_rounded,
                        color: customColors.navActive,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'التقويم الهجري',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: customColors.pillBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: customColors.cardBorder),
                    ),
                    child: Column(
                      children: [
                        Text(
                          hijri.fullFormattedAr,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: customColors.navActive,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          hijri.gregorianFormattedAr,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: customColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'تعديل التاريخ الهجري حسب رؤية الهلال:',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: customColors.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final offset in const [-2, -1, 0, 1, 2])
                        ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            offset == 0
                                ? 'قياسي'
                                : (offset > 0 ? '+$offset' : '$offset'),
                          ),
                          selected: dayOffset == offset,
                          onSelected: (_) {
                            UserSettingsStorage.instance.setHijriDayOffset(
                              offset,
                            );
                          },
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      );
    },
  );
}

/// أيقونة شعار تطبيق مؤمن في الشريط الجانبي مع بديل احتياطي عند تعذر تحميل الصورة
class _AppBrandIcon extends StatelessWidget {
  const _AppBrandIcon({required this.size, required this.borderRadius});

  final double size;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Image.asset(
        'assets/icon/mumin_icon.png',
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: colorScheme.primary.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(borderRadius),
          ),
          child: Icon(
            Icons.auto_stories_rounded,
            color: colorScheme.primary,
            size: size * 0.62,
          ),
        ),
      ),
    );
  }
}
