import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../storage/user_settings_storage.dart';
import 'foldable_info.dart';
import 'responsive_layout_info.dart';
import 'screen_type.dart';

/// متحكم إعدادات العرض المتجاوب (تفضيل الصفحات + وضع القراءة الغامرة + محاكي الشاشات)
class ResponsiveController extends ChangeNotifier {
  ResponsiveController({
    SpreadPreference? initialSpreadPreference,
    bool? initialShowReaderBottomBar,
    bool persist = true,
  }) : _spreadPreference =
           initialSpreadPreference ??
           UserSettingsStorage.instance.spreadPreference,
       _showReaderBottomBar =
           initialShowReaderBottomBar ??
           UserSettingsStorage.instance.showReaderBottomBar,
       _persist = persist;

  final bool _persist;
  SpreadPreference _spreadPreference;
  SimulatedDevicePreset _devicePreset = SimulatedDevicePreset.realDevice;
  bool _immersiveReading = false;
  bool _showReaderBottomBar;

  SpreadPreference get spreadPreference => _spreadPreference;
  SimulatedDevicePreset get devicePreset => _devicePreset;
  bool get immersiveReading => _immersiveReading;
  bool get showReaderBottomBar => _showReaderBottomBar;

  void setSpreadPreference(SpreadPreference preference) {
    if (_spreadPreference == preference) return;
    _spreadPreference = preference;
    notifyListeners();
    if (_persist) {
      unawaited(UserSettingsStorage.instance.setSpreadPreference(preference));
    }
  }

  void setDevicePreset(SimulatedDevicePreset preset) {
    if (_devicePreset == preset) return;
    _devicePreset = preset;
    notifyListeners();
  }

  void toggleImmersiveReading() => setImmersiveReading(!_immersiveReading);

  void setImmersiveReading(bool value) {
    if (_immersiveReading == value) return;
    _immersiveReading = value;
    _applySystemUiMode();
    notifyListeners();
  }

  void setShowReaderBottomBar(bool value) {
    if (_showReaderBottomBar == value) return;
    _showReaderBottomBar = value;
    notifyListeners();
    if (_persist) {
      unawaited(UserSettingsStorage.instance.setShowReaderBottomBar(value));
    }
  }

  void toggleReaderBottomBar() => setShowReaderBottomBar(!_showReaderBottomBar);

  /// إخفاء شريط الحالة وأزرار النظام في وضع ملء الشاشة ليملأ المصحف الشاشة بالكامل
  void _applySystemUiMode() {
    unawaited(
      SystemChrome.setEnabledSystemUIMode(
        _immersiveReading
            ? SystemUiMode.immersiveSticky
            : SystemUiMode.edgeToEdge,
      ),
    );
  }
}

/// مزود بيانات الشاشة المتجاوبة لكافة عناصر الشجرة
class ResponsiveScope extends InheritedWidget {
  const ResponsiveScope({
    super.key,
    required this.info,
    required this.controller,
    required super.child,
  });

  final ResponsiveLayoutInfo info;
  final ResponsiveController controller;

  static ResponsiveLayoutInfo of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ResponsiveScope>();
    assert(scope != null, 'ResponsiveScope not found in widget tree.');
    return scope!.info;
  }

  static ResponsiveController controllerOf(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ResponsiveScope>();
    assert(scope != null, 'ResponsiveScope not found in widget tree.');
    return scope!.controller;
  }

  @override
  bool updateShouldNotify(ResponsiveScope oldWidget) {
    return info != oldWidget.info || controller != oldWidget.controller;
  }
}

/// غلاف جذري يحسب ResponsiveLayoutInfo ويدعم محاكاة الشاشات والأجهزة القابلة للطي بسلاسة
class ResponsiveViewportBuilder extends StatelessWidget {
  const ResponsiveViewportBuilder({
    super.key,
    required this.controller,
    required this.child,
  });

  final ResponsiveController controller;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final mediaQuery = MediaQuery.of(context);
        final realSize = mediaQuery.size;
        final preset = controller.devicePreset;
        final targetSimSize = preset.simulatedSize;
        final isSimulated = targetSimSize != null;

        final effectiveSize = isSimulated
            ? Size(
                targetSimSize.width.clamp(280.0, realSize.width),
                targetSimSize.height.clamp(360.0, realSize.height),
              )
            : realSize;

        final foldable = isSimulated
            ? (preset.simulatesVerticalHinge
                  ? FoldableInfo.simulatedVerticalBook(effectiveSize)
                  : FoldableInfo.none)
            : FoldableInfo.fromDisplayFeatures(
                mediaQuery.displayFeatures,
                realSize,
              );

        final layoutInfo = ResponsiveLayoutInfo.compute(
          size: effectiveSize,
          foldable: foldable,
          spreadPreference: controller.spreadPreference,
          platform: Theme.of(context).platform,
        );

        final hasFrameBorder =
            isSimulated &&
            (effectiveSize.width < realSize.width ||
                effectiveSize.height < realSize.height);

        return ColoredBox(
          color: const Color(0xFF0A0D12),
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              width: effectiveSize.width,
              height: effectiveSize.height,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(hasFrameBorder ? 24 : 0),
                border: hasFrameBorder
                    ? Border.all(
                        color: Colors.white.withValues(alpha: 0.16),
                        width: 2,
                      )
                    : null,
                boxShadow: hasFrameBorder
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.55),
                          blurRadius: 36,
                          spreadRadius: 4,
                        ),
                      ]
                    : null,
              ),
              clipBehavior: hasFrameBorder ? Clip.antiAlias : Clip.none,
              child: MediaQuery(
                data: mediaQuery.copyWith(size: effectiveSize),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ResponsiveScope(
                      info: layoutInfo,
                      controller: controller,
                      child: child,
                    ),
                    if (isSimulated && foldable.isVerticalSeparation)
                      _SimulatedHingeIndicator(foldable: foldable),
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

/// مؤشر بصري خفيف جداً يوضح موضع المفصلة عند تفعيل محاكي الجهاز القابل للطي
class _SimulatedHingeIndicator extends StatelessWidget {
  const _SimulatedHingeIndicator({required this.foldable});

  final FoldableInfo foldable;

  @override
  Widget build(BuildContext context) {
    final bounds = foldable.featureBounds;
    if (bounds == null) return const SizedBox.shrink();

    return Positioned(
      left: bounds.left,
      top: 0,
      width: bounds.width,
      height: bounds.height,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.black.withValues(alpha: 0.18),
                Colors.white.withValues(alpha: 0.06),
                Colors.black.withValues(alpha: 0.24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
