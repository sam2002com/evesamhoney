import 'package:flutter/material.dart';

import '../config.dart';
import '../localization/app_language_controller.dart';

/// The "you have a trip running" prompt, shared by the traveller and the guide.
///
/// Both surfaces want the same thing on first load — the trip that is actually
/// happening, one tap away — so they share the sheet and differ only in the
/// wording and where the button goes.
Future<void> showActiveTripSheet(
  BuildContext context, {
  required String heading,
  required String packageName,
  required String dateRange,
  required String openLabel,
  required VoidCallback onOpen,
}) {
  final appLanguage = AppLanguageController.instance;
  return showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 46,
                height: 5,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Row(
              children: [
                Icon(Icons.explore_rounded, color: Globals.swatchColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    heading,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(packageName, style: const TextStyle(fontSize: 15)),
            if (dateRange.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  dateRange,
                  style:
                      TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
                ),
              ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Globals.swatchColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  onOpen();
                },
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                label: Text(openLabel),
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.of(sheetContext).pop(),
                child: Text(appLanguage.translateDerivedText('not now')),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
