import 'package:flutter/material.dart';

import 'app_language_controller.dart';

extension AppLocalizationHelpers on BuildContext {
  AppLanguageController get appLanguage => AppLanguageController.instance;
}
