import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

import '../config.dart';
import 'honey_api.dart';
import 'honey_entities.dart';
import '../component/app_tile.dart';
import '../component/honeycomb.dart';

void _toast(BuildContext c, String m) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

class CrudListScreen extends StatefulWidget {
  final HoneyEntity entity;
  const CrudListScreen({Key? key, required this.entity}) : super(key: key);

  @override
  State<CrudListScreen> createState() => _CrudListScreenState();
}

class _CrudListScreenState extends State<CrudListScreen> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  String? _error;
  String _q = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await honeyCall('list', {"entity": widget.entity.name});
      _rows = List<Map<String, dynamic>>.from(
          (data as List).map((e) => Map<String, dynamic>.from(e)));
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _open([Map<String, dynamic>? row]) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => CrudFormScreen(entity: widget.entity, row: row)));
    if (saved == true) _load();
  }

  Future<void> _delete(Map<String, dynamic> row) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Delete ${widget.entity.singular}?'),
        content: Text(row[widget.entity.titleKey]?.toString() ?? ''),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await honeyCall(
          'delete', {"entity": widget.entity.name, "id": row['id']});
      _load();
    } catch (e) {
      if (mounted) _toast(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.entity;
    final shown = _rows.where((r) {
      if (_q.isEmpty) return true;
      return r.values.any((v) => v.toString().toLowerCase().contains(_q));
    }).toList();
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), 
          title: Text(e.title), backgroundColor: Globals.swatchColor),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Globals.swatchColor,
        onPressed: () => _open(),
        child: const Icon(Icons.add),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: TextField(
            decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search',
                border: OutlineInputBorder()),
            onChanged: (v) => setState(() => _q = v.toLowerCase()),
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(
                      child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_error!),
                            TextButton(
                                onPressed: _load, child: const Text('Retry'))
                          ]))
                  : shown.isEmpty
                      ? Center(child: Text('No ${e.title.toLowerCase()} yet'))
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.separated(
                            itemCount: shown.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1),
                            itemBuilder: (c, i) {
                              final r = shown[i];
                              return AppTile(
                                title: Text(r[e.titleKey]?.toString() ?? ''),
                                subtitle:
                                    Text(r[e.subtitleKey]?.toString() ?? ''),
                                onTap: () => _open(r),
                                trailing: IconButton(
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () => _delete(r),
                                ),
                              );
                            },
                          ),
                        ),
        ),
      ]),
    );
  }
}

class CrudFormScreen extends StatefulWidget {
  final HoneyEntity entity;
  final Map<String, dynamic>? row;
  const CrudFormScreen({Key? key, required this.entity, this.row})
      : super(key: key);

  @override
  State<CrudFormScreen> createState() => _CrudFormScreenState();
}

class _CrudFormScreenState extends State<CrudFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _c = {};
  final Map<String, List<Map<String, dynamic>>> _options = {};
  final Map<String, String?> _selected = {};
  final Map<String, bool> _toggles = {};
  String? _imagePath;
  String? _imageB64;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final row = widget.row ?? {};
    for (final f in widget.entity.fields) {
      switch (f.type) {
        case FieldType.select:
          _selected[f.key] = row[f.key]?.toString();
          _loadOptions(f);
          break;
        case FieldType.toggle:
          _toggles[f.key] = row[f.key]?.toString() == '1';
          break;
        case FieldType.gps:
          _c[f.key] = TextEditingController(text: row[f.key]?.toString() ?? '');
          _c[f.key2!] =
              TextEditingController(text: row[f.key2]?.toString() ?? '');
          break;
        case FieldType.image:
          break;
        default:
          _c[f.key] = TextEditingController(text: row[f.key]?.toString() ?? '');
      }
    }
  }

  Future<void> _loadOptions(HoneyField f) async {
    try {
      final data = await honeyCall('lookup', {"entity": f.lookup});
      _options[f.key] = List<Map<String, dynamic>>.from(
          (data as List).map((e) => Map<String, dynamic>.from(e)));
    } catch (_) {
      _options[f.key] = [];
    }
    if (mounted) setState(() {});
  }

  Future<void> _locate(HoneyField f) async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        if (mounted) _toast(context, 'Location permission denied');
        return;
      }
      final p = await Geolocator.getCurrentPosition();
      _c[f.key]!.text = p.latitude.toStringAsFixed(6);
      _c[f.key2!]!.text = p.longitude.toStringAsFixed(6);
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) _toast(context, 'Could not get location');
    }
  }

  Future<void> _pickImage() async {
    final x = await ImagePicker()
        .pickImage(source: ImageSource.camera, maxWidth: 1024, imageQuality: 70);
    if (x == null) return;
    final bytes = await File(x.path).readAsBytes();
    setState(() {
      _imagePath = x.path;
      _imageB64 = base64Encode(bytes);
    });
  }

  Future<void> _pickDate(TextEditingController ctl) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(ctl.text) ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 5),
    );
    if (d != null) {
      ctl.text = d.toIso8601String().substring(0, 10);
      setState(() {});
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final values = <String, dynamic>{};
    for (final f in widget.entity.fields) {
      switch (f.type) {
        case FieldType.select:
          values[f.key] = _selected[f.key] ?? '';
          break;
        case FieldType.toggle:
          values[f.key] = _toggles[f.key] == true ? '1' : '0';
          break;
        case FieldType.gps:
          values[f.key] = _c[f.key]!.text.trim();
          values[f.key2!] = _c[f.key2]!.text.trim();
          break;
        case FieldType.image:
          if (_imageB64 != null) values['image_b64'] = _imageB64;
          break;
        default:
          values[f.key] = _c[f.key]!.text.trim();
      }
    }
    setState(() => _saving = true);
    try {
      await honeyCall('save', {
        "entity": widget.entity.name,
        "id": widget.row?['id'],
        "values": values,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        _toast(context, e.toString());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.entity;
    return Scaffold(
      appBar: AppBar(flexibleSpace: const HoneycombBar(), 
        title: Text('${widget.row == null ? 'New' : 'Edit'} ${e.singular}'),
        backgroundColor: Globals.swatchColor,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final f in e.fields) ...[
              _field(f),
              const SizedBox(height: 12),
            ],
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: Globals.swatchColor,
                  minimumSize: const Size.fromHeight(48)),
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Save', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  String? _req(HoneyField f, String? v) =>
      f.required && (v == null || v.trim().isEmpty)
          ? '${f.label} is required'
          : null;

  Widget _field(HoneyField f) {
    switch (f.type) {
      case FieldType.select:
        final opts = _options[f.key];
        return DropdownButtonFormField<String>(
          value: opts != null &&
                  opts.any((o) => o['id'].toString() == _selected[f.key])
              ? _selected[f.key]
              : null,
          isExpanded: true,
          decoration: InputDecoration(
              labelText: f.label, border: const OutlineInputBorder()),
          items: [
            for (final o in opts ?? const <Map<String, dynamic>>[])
              DropdownMenuItem(
                  value: o['id'].toString(),
                  child: Text(o['label'].toString(),
                      overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) => setState(() => _selected[f.key] = v),
          validator: (v) => _req(f, v),
        );
      case FieldType.toggle:
        return SwitchListTile(
          title: Text(f.label),
          value: _toggles[f.key] == true,
          onChanged: (v) => setState(() => _toggles[f.key] = v),
        );
      case FieldType.date:
        return TextFormField(
          controller: _c[f.key],
          readOnly: true,
          decoration: InputDecoration(
              labelText: f.label,
              border: const OutlineInputBorder(),
              suffixIcon: const Icon(Icons.calendar_today)),
          onTap: () => _pickDate(_c[f.key]!),
          validator: (v) => _req(f, v),
        );
      case FieldType.gps:
        return Row(children: [
          Expanded(
            child: TextFormField(
              controller: _c[f.key],
              keyboardType: const TextInputType.numberWithOptions(
                  decimal: true, signed: true),
              decoration: const InputDecoration(
                  labelText: 'Latitude', border: OutlineInputBorder()),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextFormField(
              controller: _c[f.key2],
              keyboardType: const TextInputType.numberWithOptions(
                  decimal: true, signed: true),
              decoration: const InputDecoration(
                  labelText: 'Longitude', border: OutlineInputBorder()),
            ),
          ),
          IconButton(
              icon: const Icon(Icons.my_location), onPressed: () => _locate(f)),
        ]);
      case FieldType.image:
        final existing = widget.row?[f.key]?.toString() ?? '';
        return Row(children: [
          SizedBox(
            width: 80,
            height: 80,
            child: _imagePath != null
                ? Image.file(File(_imagePath!), fit: BoxFit.cover)
                : existing.isNotEmpty
                    ? Image.network('${Globals.server}$existing',
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            const Icon(Icons.broken_image))
                    : const Icon(Icons.image_outlined, size: 48),
          ),
          const SizedBox(width: 12),
          OutlinedButton.icon(
              onPressed: _pickImage,
              icon: const Icon(Icons.camera_alt),
              label: Text(f.label)),
        ]);
      default:
        final num = f.type == FieldType.number;
        return TextFormField(
          controller: _c[f.key],
          keyboardType: num
              ? const TextInputType.numberWithOptions(decimal: true)
              : f.type == FieldType.email
                  ? TextInputType.emailAddress
                  : f.type == FieldType.phone
                      ? TextInputType.phone
                      : TextInputType.text,
          decoration: InputDecoration(
              labelText: f.label, border: const OutlineInputBorder()),
          validator: (v) => _req(f, v),
        );
    }
  }
}
