import 'package:flutter/material.dart';

import 'app/quran_kareem_app.dart';
import 'core/storage/user_settings_storage.dart';
import 'features/quran/data/tafsir_offline_manager.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await UserSettingsStorage.instance.init();
  await TafsirOfflineManager.instance.init();
  runApp(const QuranKareemApp());
}
