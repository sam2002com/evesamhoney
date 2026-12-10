import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

import '../api/api_client.dart';

/// Helpers shared by the commercial-role screens.

final cApi = ApiClient.instance;
bool cCan(String p) => cApi.session?.can(p) ?? false;
String cToday() {
  final d = DateTime.now();
  return "${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";
}

String cMsg(Object e) => e is ApiException ? e.message : 'Something went wrong. Try again.';

void cToast(BuildContext c, String m) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

String cKg(dynamic v, [String unit = 'kg']) {
  final n = (v is num) ? v.toDouble() : double.tryParse("$v") ?? 0;
  return "${n == n.roundToDouble() ? n.toStringAsFixed(0) : n.toStringAsFixed(2)} $unit";
}

Color cStatusColor(String s) {
  switch (s) {
    case 'released':
      return AppColors.success;
    case 'quarantine':
      return AppColors.warning;
    case 'rejected':
    case 'recalled':
      return AppColors.danger;
    default:
      return AppColors.textSecondary;
  }
}

Widget cChip(String s) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: cStatusColor(s).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
      child: Text(s.replaceAll('_', ' '), style: TextStyle(color: cStatusColor(s), fontSize: 12, fontWeight: FontWeight.w600)),
    );

Future<String?> cAskReason(BuildContext c, String title, {String hint = 'Reason (at least 5 characters)'}) {
  final ctl = TextEditingController();
  return showDialog<String>(
    context: c,
    builder: (d) => AlertDialog(
      title: Text(title),
      content: TextField(controller: ctl, autofocus: true, maxLength: 255, decoration: InputDecoration(labelText: hint)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
        TextButton(
            onPressed: () {
              if (ctl.text.trim().length >= 5) Navigator.pop(d, ctl.text.trim());
            },
            child: const Text('Confirm')),
      ],
    ),
  );
}

/// Pages through a list endpoint; used by lots, deliveries and suppliers.
class CPager {
  final String path;
  final Map<String, String> query;
  CPager(this.path, this.query);
  final rows = <Map>[];
  int page = 0;
  int total = 0;
  bool loading = false;
  String? error;
  bool get more => rows.length < total;

  Future<void> next() async {
    if (loading) return;
    loading = true;
    error = null;
    try {
      final r = await cApi.request("GET", path, query: {...query, 'page': "${page + 1}", 'per_page': '25'});
      page++;
      total = (r['meta']['total'] as num).toInt();
      rows.addAll((r['data'] as List).cast<Map>());
    } catch (e) {
      error = cMsg(e);
    }
    loading = false;
  }

  Future<void> reset() async {
    rows.clear();
    page = 0;
    total = 0;
    await next();
  }
}

