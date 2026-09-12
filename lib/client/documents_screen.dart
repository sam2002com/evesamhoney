import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../httpclient.dart';
import '../localization/app_language_controller.dart';

final HttpClient _httpClient = HttpClient();

Future<Map<String, dynamic>?> _post(Map<String, dynamic> body) async {
  body.addAll({
    "HTTP_USER_AGENT": "ANDROID",
    "act": "get_tourism",
    "imei": Globals.deviceid,
  });
  final headers = {"Content-Type": "application/x-www-form-urlencoded"};
  final response = await _httpClient.postPage(
      "${Globals.server}get_tourism.php", "rid=${jsonEncode(body)}", headers);
  if (response.isEmpty) return null;
  return jsonDecode(response) as Map<String, dynamic>;
}

/// One identity document.
/// Row: 0 id, 1 doc_type, 2 doc_number, 3 issuing_country, 4 expires_on,
///      5 file_path, 6 uploaded_at
class TravellerDocument {
  final String id;
  final String docType;
  final String number;
  final String country;
  final String expiresOn;
  final String path;

  TravellerDocument({
    required this.id,
    required this.docType,
    required this.number,
    required this.country,
    required this.expiresOn,
    required this.path,
  });

  factory TravellerDocument.fromArray(List d) => TravellerDocument(
        id: "${d[0]}",
        docType: "${d[1]}",
        number: "${d[2]}",
        country: d.length > 3 ? "${d[3]}" : "",
        expiresOn: d.length > 4 ? "${d[4]}" : "",
        path: d.length > 5 ? "${d[5]}" : "",
      );

  /// Ninety days, because that is the window most parks and airlines care
  /// about — a passport inside it needs renewing before the trip, not after.
  bool get expiringSoon {
    final v = expiresOn.trim();
    if (v.isEmpty) return false;
    final when = DateTime.tryParse(v);
    if (when == null) return false;
    return when.isBefore(DateTime.now().add(const Duration(days: 90)));
  }
}

const Map<String, String> kDocumentTypes = {
  'passport': 'Passport',
  'national_id': 'National ID',
  'visa': 'Visa',
  'other': 'Other',
};

class DocumentsScreen extends StatefulWidget {
  const DocumentsScreen({Key? key}) : super(key: key);

  @override
  State<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends State<DocumentsScreen> {
  List<TravellerDocument> _docs = [];
  bool _loading = true;
  bool _failed = false;
  bool _saving = false;

  final _kinNames = TextEditingController();
  final _kinRelationship = TextEditingController();
  final _kinMobile = TextEditingController();
  final _kinEmail = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _kinNames.dispose();
    _kinRelationship.dispose();
    _kinMobile.dispose();
    _kinEmail.dispose();
    super.dispose();
  }

  String _tr(String s) =>
      AppLanguageController.instance.translateDerivedText(s);

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(_tr(message))));
  }

  Future<void> _load() async {
    if (mounted) setState(() => _failed = false);
    try {
      final decoded = await _post({"do": "load_traveller_documents"});
      if (!mounted) return;
      if (decoded == null || decoded["status"] != "Ok") {
        setState(() {
          _loading = false;
          _failed = true;
        });
        return;
      }
      final kin = List.from(decoded["kin"] ?? []);
      setState(() {
        _docs = List.from(decoded["data"] ?? [])
            .map((e) => TravellerDocument.fromArray(List.from(e)))
            .toList();
        // Only filled on the first load, so a half-typed edit is not wiped by
        // a refresh the traveller did not ask for.
        if (_kinNames.text.isEmpty && kin.isNotEmpty) {
          _kinNames.text = "${kin[0]}";
          _kinRelationship.text = kin.length > 1 ? "${kin[1]}" : "";
          _kinMobile.text = kin.length > 2 ? "${kin[2]}" : "";
          _kinEmail.text = kin.length > 3 ? "${kin[3]}" : "";
        }
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _remove(TravellerDocument d) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_tr('Remove this document?')),
        content: Text(_tr(
            'Your guide will no longer see it. You can upload it again later.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(_tr('Cancel'))),
          TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(_tr('Remove'),
                  style: const TextStyle(color: Color(0xFFC0392B)))),
        ],
      ),
    );
    if (ok != true) return;

    // Taken out of the list straight away and put back if the server
    // disagrees — waiting on a round trip to redraw a tap feels broken.
    final index = _docs.indexOf(d);
    setState(() => _docs.remove(d));

    try {
      final decoded =
          await _post({"do": "remove_traveller_document", "docid": d.id});
      if (!mounted) return;
      if (decoded == null || decoded["status"] != "Ok") {
        setState(() => _docs.insert(index, d));
        _toast('Could not remove that. Please try again.');
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _docs.insert(index, d));
      _toast('Could not remove that. Please try again.');
    }
  }

  Future<void> _openDocument(TravellerDocument d) async {
    final p = d.path.trim();
    if (p.isEmpty) return;
    final url = p.startsWith('http')
        ? p
        : "${Globals.server}${p.replaceFirst('../', '')}";
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      _toast('Could not open that document.');
    }
  }

  Future<void> _saveNextOfKin() async {
    if (_kinNames.text.trim().isEmpty || _kinMobile.text.trim().isEmpty) {
      _toast('An emergency contact needs a name and a phone number.');
      return;
    }
    setState(() => _saving = true);
    try {
      final decoded = await _post({
        "do": "save_next_of_kin",
        "names": _kinNames.text.trim(),
        "relationship": _kinRelationship.text.trim(),
        "mobile": _kinMobile.text.trim(),
        "email": _kinEmail.text.trim(),
      });
      if (!mounted) return;
      setState(() => _saving = false);
      if (decoded != null && decoded["status"] == "Ok") {
        _toast('Saved.');
        FocusScope.of(context).unfocus();
      } else {
        _toast('Could not save that. Please try again.');
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      _toast('Could not save that. Please try again.');
    }
  }

  Future<void> _addDocument() async {
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const _AddDocumentSheet(),
    );
    if (added == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLanguageController.instance;
    return AnimatedBuilder(
      animation: t,
      builder: (context, _) => Scaffold(
        backgroundColor: const Color(0xFFE6EAE6),
        appBar: AppBar(
          backgroundColor: Globals.swatchColor,
          foregroundColor: Colors.white,
          elevation: 0,
          title: Text(_tr('Documents')),
        ),
        floatingActionButton: FloatingActionButton.extended(
          heroTag: "documents_screen_1",
          backgroundColor: Globals.swatchColor,
          foregroundColor: Colors.white,
          onPressed: _addDocument,
          icon: const Icon(Icons.add_a_photo_outlined),
          label: Text(_tr('Add')),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
                  children: [
                    if (_failed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(_tr('Could not load your documents.'),
                            style: const TextStyle(color: Color(0xFFC0392B))),
                      ),
                    _intro(),
                    const SizedBox(height: 12),
                    _documentsCard(),
                    const SizedBox(height: 12),
                    _nextOfKinCard(),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _intro() => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF4EE),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFBFDDCB)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.info_outline_rounded,
                size: 20, color: Color(0xFF0B7A4B)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _tr('Your guide may be asked for these at park gates and hotels.'),
                style: const TextStyle(fontSize: 13, height: 1.35),
              ),
            ),
          ],
        ),
      );

  Widget _card({required String title, required List<Widget> children}) =>
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            ...children,
          ],
        ),
      );

  Widget _documentsCard() => _card(
        title: _tr('Your documents'),
        children: _docs.isEmpty
            ? [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(_tr('Nothing uploaded yet.'),
                      style: TextStyle(color: Colors.grey.shade600)),
                )
              ]
            : _docs.map(_documentRow).toList(),
      );

  Widget _documentRow(TravellerDocument d) {
    final subtitle = [
      if (d.country.trim().isNotEmpty) d.country,
      if (d.expiresOn.trim().isNotEmpty)
        "${_tr('Expires')} ${d.expiresOn}",
    ].join('  ·  ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            d.docType == 'passport'
                ? Icons.menu_book_outlined
                : d.docType == 'visa'
                    ? Icons.approval_outlined
                    : Icons.badge_outlined,
            size: 22,
            color: Colors.grey.shade600,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "${_tr(kDocumentTypes[d.docType] ?? d.docType)}  ·  ${d.number}",
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (subtitle.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(subtitle,
                        style: TextStyle(
                            fontSize: 12, color: Colors.grey.shade600)),
                  ),
                if (d.expiringSoon)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(_tr('expiring soon'),
                        style: const TextStyle(
                            fontSize: 12, color: Color(0xFFC0392B))),
                  ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.open_in_new_rounded, size: 20),
            tooltip: _tr('View'),
            onPressed: () => _openDocument(d),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded,
                size: 20, color: Color(0xFFC0392B)),
            tooltip: _tr('Remove'),
            onPressed: () => _remove(d),
          ),
        ],
      ),
    );
  }

  Widget _field(TextEditingController c, String label,
          {TextInputType? keyboard}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          keyboardType: keyboard,
          decoration: InputDecoration(
            labelText: _tr(label),
            isDense: true,
            border: const OutlineInputBorder(),
          ),
        ),
      );

  Widget _nextOfKinCard() => _card(
        title: _tr('Emergency contact'),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              _tr('Who we should call if something happens on a trip.'),
              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
            ),
          ),
          _field(_kinNames, 'Full name'),
          _field(_kinRelationship, 'Relationship'),
          _field(_kinMobile, 'Mobile', keyboard: TextInputType.phone),
          _field(_kinEmail, 'Email', keyboard: TextInputType.emailAddress),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Globals.swatchColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
              onPressed: _saving ? null : _saveNextOfKin,
              child: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : Text(_tr('Save')),
            ),
          ),
        ],
      );
}

/// The add sheet is its own widget so the picked file and the typed fields
/// live and die with the sheet — a cancelled upload leaves nothing behind on
/// the screen underneath.
class _AddDocumentSheet extends StatefulWidget {
  const _AddDocumentSheet({Key? key}) : super(key: key);

  @override
  State<_AddDocumentSheet> createState() => _AddDocumentSheetState();
}

class _AddDocumentSheetState extends State<_AddDocumentSheet> {
  String _type = 'passport';
  final _number = TextEditingController();
  final _country = TextEditingController();
  DateTime? _expires;
  File? _file;
  bool _uploading = false;

  @override
  void dispose() {
    _number.dispose();
    _country.dispose();
    super.dispose();
  }

  String _tr(String s) =>
      AppLanguageController.instance.translateDerivedText(s);

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(_tr(message))));
  }

  /// Camera or gallery rather than a file browser: on a phone the natural way
  /// to get a passport into the app is to photograph the page. PDFs are still
  /// accepted, but through the web portal where a file picker belongs.
  Future<void> _pick(ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        // Generous, because a document has to stay readable at a gate, but
        // still well under the 5MB the server accepts.
        maxWidth: 2000,
        maxHeight: 2000,
        imageQuality: 88,
      );
      if (picked == null || !mounted) return;
      setState(() => _file = File(picked.path));
    } catch (_) {
      _toast('Could not open the camera.');
    }
  }

  Future<void> _pickExpiry() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _expires ?? DateTime(now.year + 1, now.month, now.day),
      firstDate: DateTime(now.year - 20),
      lastDate: DateTime(now.year + 30),
    );
    if (picked != null && mounted) setState(() => _expires = picked);
  }

  String get _expiresValue => _expires == null
      ? ''
      : "${_expires!.year.toString().padLeft(4, '0')}-"
          "${_expires!.month.toString().padLeft(2, '0')}-"
          "${_expires!.day.toString().padLeft(2, '0')}";

  Future<void> _upload() async {
    if (_number.text.trim().isEmpty) {
      _toast('Enter the document number.');
      return;
    }
    if (_file == null) {
      _toast('Add a photo of the document.');
      return;
    }
    setState(() => _uploading = true);

    final error = await _httpClient.travellerDocumentUpload(
      "${Globals.server}send_traveller_document.php",
      _file!,
      _type,
      _number.text.trim(),
      _country.text.trim(),
      _expiresValue,
    );

    if (!mounted) return;
    setState(() => _uploading = false);
    if (error.isEmpty) {
      Navigator.of(context).pop(true);
    } else {
      _toast(error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return AnimatedBuilder(
      animation: AppLanguageController.instance,
      builder: (context, _) => Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Text(_tr('Add a document'),
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  value: _type,
                  isDense: true,
                  decoration: InputDecoration(
                    labelText: _tr('Type'),
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                  items: kDocumentTypes.entries
                      .map((e) => DropdownMenuItem(
                            value: e.key,
                            child: Text(_tr(e.value)),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _type = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _number,
                  decoration: InputDecoration(
                    labelText: _tr('Document number'),
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _country,
                  decoration: InputDecoration(
                    labelText: _tr('Issuing country'),
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                InkWell(
                  onTap: _pickExpiry,
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: _tr('Expires on'),
                      isDense: true,
                      border: const OutlineInputBorder(),
                    ),
                    child: Text(
                      _expiresValue.isEmpty
                          ? _tr('Not set')
                          : _expiresValue,
                      style: TextStyle(
                        color: _expiresValue.isEmpty
                            ? Colors.grey.shade600
                            : null,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                if (_file != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(_file!,
                          height: 140,
                          width: double.infinity,
                          fit: BoxFit.cover),
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed:
                            _uploading ? null : () => _pick(ImageSource.camera),
                        icon: const Icon(Icons.photo_camera_outlined, size: 18),
                        label: Text(_tr('Camera')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _uploading
                            ? null
                            : () => _pick(ImageSource.gallery),
                        icon: const Icon(Icons.image_outlined, size: 18),
                        label: Text(_tr('Gallery')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(_tr('A clear photo of the page, up to 5MB.'),
                    style:
                        TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Globals.swatchColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    onPressed: _uploading ? null : _upload,
                    child: _uploading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : Text(_tr('Upload')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
