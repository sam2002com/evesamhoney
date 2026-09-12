import 'dart:convert';

import 'package:flutter/material.dart';

import '../config.dart';
import '../httpclient.dart';
import '../localization/app_language_controller.dart';
import 'amenity_list_screen.dart';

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

/// Saves or unsaves in one call.
///
/// A toggle rather than separate add and remove endpoints: the control is a
/// single tap, and two endpoints would disagree about state the moment one
/// request is lost. Returns the state the server now holds, or null if the
/// call did not land — the caller should not assume it flipped.
Future<bool?> toggleFavourite(String entityType, String entityId) async {
  try {
    final decoded = await _post({
      "do": "toggle_favourite",
      "entity_type": entityType,
      "entityid": entityId,
    });
    if (decoded == null || decoded["status"] != "Ok") return null;
    final data = List.from(decoded["data"] ?? []);
    return data.length > 2 && "${data[2]}" == "1";
  } catch (_) {
    return null;
  }
}

/// Just the keys, as 'kind|id', for screens that only need to know whether a
/// card is saved. Cheaper than building the full list on every home load.
Future<Set<String>?> favouriteKeys() async {
  try {
    final decoded = await _post({"do": "load_favourites"});
    if (decoded == null || decoded["status"] != "Ok") return null;
    return List.from(decoded["data"] ?? [])
        .map((e) => "${List.from(e)[0]}|${List.from(e)[1]}")
        .toSet();
  } catch (_) {
    return null;
  }
}

/// One saved item.
/// Row: 0 entity_type, 1 entityid, 2 name, 3 subtitle, 4 photo, 5 saved_at
class Favourite {
  final String entityType;
  final String entityId;
  final String name;
  final String subtitle;
  final String photo;

  Favourite({
    required this.entityType,
    required this.entityId,
    required this.name,
    required this.subtitle,
    required this.photo,
  });

  factory Favourite.fromArray(List d) => Favourite(
        entityType: "${d[0]}",
        entityId: "${d[1]}",
        name: "${d[2]}",
        subtitle: d.length > 3 ? "${d[3]}" : "",
        photo: d.length > 4 ? "${d[4]}" : "",
      );
}

class FavouritesScreen extends StatefulWidget {
  const FavouritesScreen({Key? key}) : super(key: key);

  @override
  State<FavouritesScreen> createState() => _FavouritesScreenState();
}

class _FavouritesScreenState extends State<FavouritesScreen> {
  List<Favourite> _items = [];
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
      final decoded = await _post({"do": "load_favourites"});
      if (!mounted) return;
      if (decoded == null || decoded["status"] != "Ok") {
        setState(() {
          _loading = false;
          _failed = true;
        });
        return;
      }
      setState(() {
        _items = List.from(decoded["data"] ?? [])
            .map((e) => Favourite.fromArray(List.from(e)))
            .toList();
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

  Future<void> _remove(Favourite f) async {
    // Taken out of the list straight away, and put back if the server
    // disagrees — waiting on a round trip to redraw a tap feels broken.
    final index = _items.indexOf(f);
    setState(() => _items.remove(f));

    final now = await toggleFavourite(f.entityType, f.entityId);
    if (!mounted) return;
    if (now == null || now == true) {
      setState(() => _items.insert(index, f));
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(AppLanguageController.instance
            .translateDerivedText('Could not remove that. Please try again.')),
      ));
    }
  }

  String _photoUrl(String path) {
    final p = path.trim();
    if (p.isEmpty) return '';
    if (p.startsWith('http')) return p;
    return "${Globals.server}${p.replaceFirst('../', '')}";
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
          title: Text(t.translateDerivedText('Saved')),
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
                    child: Text(t.translateDerivedText(
                        'Could not load what you saved.'))),
              ]);
            }
            if (_items.isEmpty) {
              return ListView(children: [
                const SizedBox(height: 100),
                Icon(Icons.favorite_border_rounded,
                    size: 46, color: Colors.grey.shade400),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40),
                  child: Text(
                    t.translateDerivedText(
                        'Nothing saved yet. Tap the heart on anything you want to come back to.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey.shade600, height: 1.4),
                  ),
                ),
              ]);
            }
            return ListView.builder(
              padding: appListPadding(context, left: 12, top: 12, right: 12, bottom: 12),
              itemCount: _items.length,
              itemBuilder: (context, i) {
                final f = _items[i];
                final img = _photoUrl(f.photo);
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  color: Colors.white,
                  child: ListTile(
                    leading: img.isEmpty
                        ? Container(
                            width: 52,
                            height: 52,
                            color: Colors.grey.shade200,
                            child: Icon(Icons.image_not_supported_rounded,
                                size: 20, color: Colors.grey.shade500),
                          )
                        : ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: Image.network(img,
                                width: 52,
                                height: 52,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                      width: 52,
                                      height: 52,
                                      color: Colors.grey.shade200,
                                    )),
                          ),
                    title: Text(f.name),
                    subtitle: Text(
                      [
                        t.translateDerivedText(_kindLabel(f.entityType)),
                        f.subtitle
                      ].where((v) => v.trim().isNotEmpty).join('  ·  '),
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.favorite_rounded,
                          color: Color(0xFFC0392B)),
                      tooltip: t.translateDerivedText('Remove'),
                      onPressed: () => _remove(f),
                    ),
                    onTap: f.entityType == 'package'
                        ? null
                        : () => Navigator.of(context).push(MaterialPageRoute(
                              builder: (context) => AmenityListScreen(
                                title: t.translateDerivedText(
                                    f.entityType == 'hotel' ? 'Hotels' : 'Sites'),
                                kind: f.entityType == 'hotel'
                                    ? AmenityKind.hotels
                                    : AmenityKind.sites,
                              ),
                            )),
                  ),
                );
              },
            );
          }),
        ),
      ),
    );
  }

  String _kindLabel(String kind) {
    switch (kind) {
      case 'package':
        return 'Package';
      case 'hotel':
        return 'Hotel';
      case 'site':
        return 'Site';
      case 'vehicle':
        return 'Transport';
      default:
        return kind;
    }
  }
}
