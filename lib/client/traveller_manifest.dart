import 'package:flutter/material.dart';

import '../age_groups.dart';
import '../config.dart';

/// The traveller list every booking screen collects, in one place.
///
/// The amenity booking and the custom booking each carried their own copy of
/// this, and the copies drifted: one worked a traveller's age group out from the
/// operator's age bands (which is what the server prices by) while the other let
/// it be picked against the age just typed; one masked passport numbers in the
/// list and the other printed them; one translated its labels and the other did
/// not. A rule fixed in one screen stayed broken in the other. Now there is one.
///
/// The screens still own their list and decide where a person is added or
/// removed; this file owns what a traveller is, how one is edited, how one is
/// shown, and when one is complete.

class ManifestPersonDraft {
  final TextEditingController names = TextEditingController();
  final TextEditingController nationality = TextEditingController();
  final TextEditingController passport = TextEditingController();
  final TextEditingController age = TextEditingController();
  String ageGroup = "Adult";
  String documentType = "Passport";

  /// The person doing the booking. Tracked on the draft rather than by
  /// position: rows can be deleted, and index 0 would then label somebody
  /// else as the account holder.
  bool isOwner = false;

  void dispose() {
    names.dispose();
    nationality.dispose();
    passport.dispose();
    age.dispose();
  }

  /// The fields as they are now, so a cancelled edit can put them back. The
  /// dialog writes straight to the controllers, so without this a cancelled edit
  /// would already have been applied.
  Map<String, String> snapshot() => {
        "names": names.text,
        "nationality": nationality.text,
        "passport": passport.text,
        "documentType": documentType,
        "age": age.text,
        "ageGroup": ageGroup,
      };

  void restore(Map<String, String> before) {
    names.text = before["names"]!;
    nationality.text = before["nationality"]!;
    passport.text = before["passport"]!;
    documentType = before["documentType"]!;
    age.text = before["age"]!;
    ageGroup = before["ageGroup"]!;
  }
}

/// A traveller is complete when the server has everything it asks for.
bool manifestPersonComplete(ManifestPersonDraft person) =>
    person.names.text.trim().isNotEmpty &&
    person.nationality.text.trim().isNotEmpty &&
    person.passport.text.trim().isNotEmpty &&
    person.age.text.trim().isNotEmpty;

/// A previous traveller's saved details as a draft.
ManifestPersonDraft manifestDraftFrom(
    Map<String, String> person, String defaultDocumentType) {
  final draft = ManifestPersonDraft();
  draft.names.text = person["names"] ?? "";
  draft.nationality.text = person["nationality"] ?? "";
  draft.passport.text = person["passport"] ?? "";
  draft.documentType = person["document_type"] == "ID"
      ? "ID"
      : person["document_type"] == "Passport"
          ? "Passport"
          : defaultDocumentType;
  draft.age.text = person["age"] ?? "";
  final group = (person["agegroup"] ?? "").trim().toLowerCase();
  draft.ageGroup = group == "child"
      ? "Child"
      : group == "infant"
          ? "Infant"
          : "Adult";
  return draft;
}

/// What the server is sent: anybody who has started to be filled in.
List<Map<String, dynamic>> manifestPayload(List<ManifestPersonDraft> manifest) {
  return manifest
      .where(
        (person) =>
            person.names.text.trim().isNotEmpty ||
            person.nationality.text.trim().isNotEmpty ||
            person.passport.text.trim().isNotEmpty ||
            person.age.text.trim().isNotEmpty,
      )
      .map(
        (person) => {
          "names": person.names.text.trim(),
          "nationality": person.nationality.text.trim(),
          "agegroup": person.ageGroup,
          "age": person.age.text.trim(),
          "passport": person.passport.text.trim(),
          "document_type": person.documentType,
        },
      )
      .toList();
}

/// A passport or ID number as it may be shown on a list: the last four only.
String maskedTravellerDocument(String value) {
  final number = value.trim();
  return number.length <= 4 ? '****' : '****${number.substring(number.length - 4)}';
}

/// The choices for a traveller's age group.
///
/// Once the operator's bands are loaded the group is worked out from the age,
/// so the control is left showing that one value and disabled - a list of
/// alternatives would invite somebody to contradict the age they just typed.
List<String> ageGroupChoices(String current) {
  if (AgeGroups.isLoaded) {
    return <String>[current.isEmpty ? AgeGroups.names.first : current];
  }
  final fallback = <String>["Adult", "Child", "Infant"];
  if (current.isNotEmpty && !fallback.contains(current)) {
    fallback.insert(0, current);
  }
  return fallback;
}

/// One line per traveller. The detail lives behind a tap.
///
/// A manifest of five people rendered as five expanded forms is a wall of
/// identical boxes to scroll past when all somebody wants is to check who is on
/// the booking - so the card lists names, and editing happens in a dialog.
Widget manifestRowCard({
  required int index,
  required ManifestPersonDraft person,
  required String Function(String) t,
  required VoidCallback onEdit,
  VoidCallback? onRemove,
}) {
  final name = person.names.text.trim();
  final bits = <String>[
    person.ageGroup,
    if (person.nationality.text.trim().isNotEmpty) person.nationality.text.trim(),
    if (person.passport.text.trim().isNotEmpty)
      maskedTravellerDocument(person.passport.text),
  ];
  final detail = person.isOwner ? "You - ${bits.join(" - ")}" : bits.join(" - ");
  final complete = manifestPersonComplete(person);

  return Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: ListTile(
      dense: true,
      onTap: onEdit,
      leading: CircleAvatar(
        radius: 14,
        backgroundColor: Globals.swatchColor.withOpacity(0.12),
        child: Text(
          "${index + 1}",
          style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Globals.swatchColor),
        ),
      ),
      title: Text(
        name.isEmpty ? t("Tap to add details") : name,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          // A missing name is not a name, and should not read like one.
          color: name.isEmpty ? Colors.grey.shade500 : null,
          fontStyle: name.isEmpty ? FontStyle.italic : null,
        ),
      ),
      subtitle: Text(
        // Which traveller is short of something, rather than one complaint
        // about the whole list when the booking is refused.
        complete ? detail : t("Details missing - tap to complete"),
        style: TextStyle(
          fontSize: 14,
          color: complete ? Colors.grey.shade600 : const Color(0xFFC0392B),
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined, size: 20),
            tooltip: t("Edit"),
          ),
          if (onRemove != null)
            IconButton(
              onPressed: onRemove,
              icon: const Icon(Icons.delete_outline, size: 20),
              color: Colors.redAccent,
              tooltip: t("Remove"),
            ),
        ],
      ),
    ),
  );
}

/// The traveller's details, edited in a dialog. True when they were saved.
///
/// The fields write straight to the draft's controllers, so the caller takes a
/// [ManifestPersonDraft.snapshot] first and restores it when this returns
/// anything but true.
Future<bool?> showTravellerDialog({
  required BuildContext context,
  required ManifestPersonDraft person,
  required int index,
  required String defaultDocumentType,
  required String Function(String) t,
}) {
  return showDialog<bool>(
    context: context,
    builder: (BuildContext diagContext) {
      return StatefulBuilder(
        builder: (context, setInner) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            person.isOwner
                ? "${t("Person")} ${index + 1} (${t("you")})"
                : "${t("Person")} ${index + 1}",
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // The age comes first because it decides the group below it.
                TextField(
                  controller: person.age,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: "${t("Age")} *",
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (value) {
                    if (!AgeGroups.isLoaded) return;
                    final group = AgeGroups.forAge(value);
                    // An age that falls in no band leaves the group alone rather
                    // than blanking one somebody already has.
                    if (group.isNotEmpty && group != person.ageGroup) {
                      setInner(() => person.ageGroup = group);
                    } else {
                      setInner(() {});
                    }
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: person.ageGroup,
                  decoration: InputDecoration(
                    labelText: t("Age group"),
                    // Says why the group cannot be picked, once the age is what decides it.
                    helperText: AgeGroups.isLoaded ? t("Worked out from the age") : null,
                    border: const OutlineInputBorder(),
                  ),
                  items: ageGroupChoices(person.ageGroup)
                      .map((g) => DropdownMenuItem(value: g, child: Text(t(g))))
                      .toList(),
                  // Only reachable when the operator's bands have not loaded.
                  // With bands, the group follows the age and is not chosen.
                  onChanged: AgeGroups.isLoaded
                      ? null
                      : (value) => setInner(() => person.ageGroup = value ?? "Adult"),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: person.names,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: "${t("Names")} *",
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: person.nationality,
                  decoration: InputDecoration(
                    labelText: "${t("Nationality")} *",
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: person.documentType,
                  decoration: InputDecoration(
                    labelText: t("Document type"),
                    border: const OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: "ID", child: Text("ID")),
                    DropdownMenuItem(value: "Passport", child: Text("Passport")),
                  ],
                  onChanged: (value) =>
                      setInner(() => person.documentType = value ?? defaultDocumentType),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: person.passport,
                  decoration: InputDecoration(
                    labelText: "${t('${person.documentType} number')} *",
                    helperText: t('Required for traveller identification and booking arrangements.'),
                    helperMaxLines: 3,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(diagContext, false),
              child: Text(t("Cancel")),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Globals.swatchColor),
              onPressed: () => Navigator.pop(diagContext, true),
              child: Text(t("Done"), style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
    },
  );
}
