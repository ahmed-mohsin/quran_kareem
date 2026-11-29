import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';

import 'app/quran_kareem_app.dart';
import 'core/storage/user_settings_storage.dart';
import 'features/quran/audio/audio_offline_manager.dart';
import 'features/quran/data/tafsir_offline_manager.dart';

Future<void> main() async {
  final widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);
  await UserSettingsStorage.instance.init();
  await TafsirOfflineManager.instance.init();
  await AudioOfflineManager.instance.init(
    initialReciterId: UserSettingsStorage.instance.audioReciterId,
  );
  FlutterNativeSplash.remove();
  runApp(const QuranKareemApp());
  unawaited(TafsirOfflineManager.instance.startSilentInitialDownloadIfNeeded());
}
