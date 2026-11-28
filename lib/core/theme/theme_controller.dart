import 'dart:async';

import 'package:flutter/material.dart';

import '../storage/user_settings_storage.dart';
import 'app_theme_mode.dart';

/// متحكم الحالة الخاص بالثيم الموحد (النهاري / الليلي / ميدنايت / Chromatic / Mono)
class ThemeController extends ChangeNotifier {
  ThemeController({AppThemeMode? initialMode, bool persist = true})
    : _mode = initialMode ?? UserSettingsStorage.instance.themeMode,
      _persist = persist;

  final bool _persist;
  AppThemeMode _mode;

  AppThemeMode get mode => _mode;

  void setMode(AppThemeMode newMode) {
    if (_mode == newMode) return;
    _mode = newMode;
    notifyListeners();
    if (_persist) {
      unawaited(UserSettingsStorage.instance.setThemeMode(newMode));
    }
  }

  void cycleMode() {
    final nextIndex = (_mode.index + 1) % AppThemeMode.values.length;
    setMode(AppThemeMode.values[nextIndex]);
  }
}

/// مزود (InheritedNotifier) للوصول السريع إلى ThemeController في أي شاشة
class ThemeScope extends InheritedNotifier<ThemeController> {
  const ThemeScope({
    super.key,
    required ThemeController controller,
    required super.child,
  }) : super(notifier: controller);

  static ThemeController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ThemeScope>();
    assert(scope != null, 'ThemeScope not found in widget tree.');
    return scope!.notifier!;
  }
}
