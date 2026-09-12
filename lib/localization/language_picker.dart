import 'package:flutter/material.dart';

import '../config.dart';
import 'app_language_controller.dart';

/// The language chooser, in one place.
///
/// It was written inside the home page's settings state, which meant the login
/// screen — the one place a traveller most needs it, before they can reach any
/// settings — had no way to show it. Pulled out here so both use the same
/// sheet rather than two that drift apart.
Future<void> showAppLanguageSheet(BuildContext context) async {
  final appLanguage = AppLanguageController.instance;
  await showModalBottomSheet(
    context: context,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                appLanguage.tr('select_language'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              ...AppLanguageController.supportedLanguages.map((item) {
                final isSelected = item.code == appLanguage.languageCode;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? Globals.swatchColor.withValues(alpha: 0.10)
                          : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: Text(item.flag, style: const TextStyle(fontSize: 18)),
                  ),
                  title: Row(
                    children: [
                      Expanded(child: Text(appLanguage.languageLabel(item.code))),
                      if (isSelected)
                        Icon(Icons.check, color: Globals.swatchColor, size: 18),
                    ],
                  ),
                  onTap: () async {
                    await appLanguage.setLanguage(item.code);
                    // The controller is a ChangeNotifier and MyApp listens to
                    // it, so the whole tree relabels itself - no setState from
                    // the caller is needed.
                    if (sheetContext.mounted) {
                      Navigator.of(sheetContext).pop();
                    }
                  },
                );
              }),
            ],
          ),
        ),
      );
    },
  );
}

/// Compact flag-and-code control for screens with no settings menu, such as
/// sign-in and registration.
class LanguagePickerButton extends StatelessWidget {
  final Color foreground;

  const LanguagePickerButton({Key? key, this.foreground = Colors.white})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppLanguageController.instance,
      builder: (context, _) {
        final appLanguage = AppLanguageController.instance;
        final current = AppLanguageController.supportedLanguages.firstWhere(
          (item) => item.code == appLanguage.languageCode,
          orElse: () => AppLanguageController.supportedLanguages.first,
        );
        return InkWell(
          onTap: () => showAppLanguageSheet(context),
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: foreground.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: foreground.withValues(alpha: 0.35)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(current.flag, style: const TextStyle(fontSize: 15)),
                const SizedBox(width: 7),
                Text(
                  current.code.toUpperCase(),
                  style: TextStyle(
                    color: foreground,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 3),
                Icon(Icons.expand_more_rounded, size: 17, color: foreground),
              ],
            ),
          ),
        );
      },
    );
  }
}
