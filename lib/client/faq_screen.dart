import 'dart:convert';

import 'package:flutter/material.dart';

import '../config.dart';
import '../httpclient.dart';
import '../localization/app_language_controller.dart';

/// Help, read from the server rather than bundled with the app.
///
/// An answer that can only be changed by shipping a build does not get kept
/// current, and the same wording has to serve travellers here, the website and
/// the guides. `audience` is what keeps a guide-only note about pickup
/// procedure away from travellers.
class FaqScreen extends StatefulWidget {
  final String audience;

  const FaqScreen({Key? key, this.audience = 'traveller'}) : super(key: key);

  @override
  State<FaqScreen> createState() => _FaqScreenState();
}

class _FaqScreenState extends State<FaqScreen> {
  final HttpClient _httpClient = HttpClient();

  /// category -> [ [question, answer], ... ]
  final Map<String, List<List<String>>> _grouped = {};
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _failed = false);
    try {
      final body = {
        "HTTP_USER_AGENT": "ANDROID",
        "act": "get_tourism",
        "do": "load_faq",
        "imei": Globals.deviceid,
        "audience": widget.audience,
      };
      final headers = {"Content-Type": "application/x-www-form-urlencoded"};
      final response = await _httpClient.postPage(
          "${Globals.server}get_tourism.php", "rid=${jsonEncode(body)}", headers);

      if (!mounted) return;
      if (response.isEmpty) {
        setState(() {
          _loading = false;
          _failed = true;
        });
        return;
      }
      final decoded = jsonDecode(response) as Map<String, dynamic>;
      if (decoded["status"] != "Ok") {
        setState(() {
          _loading = false;
          _failed = true;
        });
        return;
      }

      _grouped.clear();
      for (final row in List.from(decoded["data"] ?? [])) {
        final r = List.from(row);
        final category =
            "${r.isNotEmpty ? r[0] : ''}".trim().isEmpty ? 'General' : "${r[0]}";
        _grouped.putIfAbsent(category, () => []);
        _grouped[category]!.add(["${r[1]}", "${r[2]}"]);
      }
      setState(() => _loading = false);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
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
          title: Text(t.translateDerivedText('Help')),
        ),
        body: RefreshIndicator(
          onRefresh: _load,
          child: Builder(builder: (context) {
            if (_loading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (_failed) {
              return ListView(children: [
                const SizedBox(height: 120),
                Center(
                    child: Text(
                        t.translateDerivedText('Could not load help just now.'))),
              ]);
            }
            if (_grouped.isEmpty) {
              return ListView(children: [
                const SizedBox(height: 120),
                Center(child: Text(t.translateDerivedText('Nothing here yet.'))),
              ]);
            }
            return ListView(
              padding: const EdgeInsets.all(12),
              children: [
                for (final entry in _grouped.entries)
                  Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    color: Colors.white,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 10, bottom: 2),
                            child: Text(
                              entry.key,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: Globals.swatchColor,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                          for (final qa in entry.value)
                            Theme(
                              // The default divider on an ExpansionTile draws a
                              // line above and below every open item, which
                              // reads as a boxed-in row rather than a list.
                              data: Theme.of(context)
                                  .copyWith(dividerColor: Colors.transparent),
                              child: ExpansionTile(
                                tilePadding: EdgeInsets.zero,
                                childrenPadding:
                                    const EdgeInsets.only(bottom: 12),
                                expandedCrossAxisAlignment:
                                    CrossAxisAlignment.start,
                                title: Text(
                                  qa[0],
                                  style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600),
                                ),
                                children: [
                                  Text(
                                    qa[1],
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      height: 1.5,
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          }),
        ),
      ),
    );
  }
}
