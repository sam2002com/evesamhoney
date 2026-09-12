import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';

import '../component/loading.dart';
import '../config.dart';
import '../httpclient.dart';
import '../localization/app_language_controller.dart';

final HttpClient _httpClient = HttpClient();

/// One complaint as the app sees it.
/// Row: 0 ticket_no, 1 category, 2 subject, 3 details, 4 state, 5 dated,
///      6 timed, 7 unread staff replies
class Complaint {
  final String ticketNo;
  final String category;
  final String subject;
  final String details;
  final String state;
  final String dated;
  final String timed;
  final int unread;

  /// The booking this complaint is about, or empty. Plenty of complaints are
  /// not about a trip at all - a refund query, an app problem - so empty is a
  /// normal value here rather than missing data.
  final String reservationId;

  /// 1-5 once the traveller has rated how the complaint was resolved, empty
  /// until then. Empty on a closed complaint is what triggers the prompt.
  final String rating;

  Complaint({
    required this.ticketNo,
    required this.category,
    required this.subject,
    required this.details,
    required this.state,
    required this.dated,
    required this.timed,
    required this.unread,
    this.reservationId = "",
    this.rating = "",
  });

  /// Closed by staff and never scored.
  bool get awaitingRating => state == "resolved" && rating.trim().isEmpty;

  factory Complaint.fromArray(List d) => Complaint(
        ticketNo: "${d[0]}",
        category: "${d[1]}",
        subject: "${d[2]}",
        details: "${d[3]}",
        state: "${d[4]}",
        dated: "${d[5]}",
        timed: d.length > 6 ? "${d[6]}" : "",
        unread: d.length > 7 ? (int.tryParse("${d[7]}") ?? 0) : 0,
        reservationId: d.length > 8 ? "${d[8]}" : "",
        rating: d.length > 9 ? "${d[9]}" : "",
      );
}

/// One message in a complaint thread.
/// Row: 0 id, 1 sender ('mobile' | 'server'), 2 message, 3 dated, 4 timed
class ComplaintMessage {
  final String id;
  final String sender;
  final String message;
  final String dated;
  final String timed;

  ComplaintMessage({
    required this.id,
    required this.sender,
    required this.message,
    required this.dated,
    required this.timed,
  });

  /// 'mobile' is this traveller; 'server' is the operator's staff.
  bool get isMine => sender == "mobile";

  factory ComplaintMessage.fromArray(List d) => ComplaintMessage(
        id: "${d[0]}",
        sender: "${d[1]}",
        message: "${d[2]}",
        dated: "${d[3]}",
        timed: d.length > 4 ? "${d[4]}" : "",
      );
}

Future<Map<String, dynamic>?> _post(Map<String, dynamic> body) async {
  body.addAll({
    "HTTP_USER_AGENT": "ANDROID",
    "act": "get_tourism",
    "imei": Globals.deviceid,
  });
  final headers = {"Content-Type": "application/x-www-form-urlencoded"};
  final response = await _httpClient.postPage(
      Globals.server + "get_tourism.php", "rid=" + jsonEncode(body), headers);
  if (response.isEmpty) {
    return null;
  }
  return jsonDecode(response) as Map<String, dynamic>;
}

String complaintStateLabel(String state) {
  final t = AppLanguageController.instance;
  switch (state) {
    case 'new':
      return t.translateDerivedText('awaiting review');
    case 'in_progress':
      return t.translateDerivedText('being looked into');
    case 'resolved':
      return t.translateDerivedText('resolved');
    case 'disregarded':
      return t.translateDerivedText('closed without action');
    default:
      return state;
  }
}

Color complaintStateColour(String state) {
  switch (state) {
    case 'new':
      return Colors.orange;
    case 'in_progress':
      return Colors.blue;
    case 'resolved':
      return Colors.green;
    case 'disregarded':
      return Colors.grey;
    default:
      return Globals.swatchColor;
  }
}

/// Tickets the traveller waved away this session. Asking once per launch is a
/// nudge; asking every time they open the screen is nagging, and the rating
/// stays empty either way so the prompt would never stop on its own.
final Set<String> _ratingDeclinedThisSession = <String>{};

/// Asks the traveller to score how a closed complaint was resolved.
/// Returns the rating that was saved, or null if they dismissed it.
Future<String?> showComplaintRatingDialog(
  BuildContext context,
  Complaint complaint,
) async {
  final t = AppLanguageController.instance;
  var chosen = 0;
  var saving = false;
  String? error;

  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) => AlertDialog(
        title: Text(t.translateDerivedText('How did we do?')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t.translateDerivedText(
                  'Your complaint has been closed. How happy are you with the way it was resolved?'),
              style: const TextStyle(fontSize: 13, height: 1.35),
            ),
            const SizedBox(height: 6),
            Text(
              complaint.ticketNo,
              style: TextStyle(
                fontSize: 11.5,
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (i) {
                final value = i + 1;
                return IconButton(
                  onPressed: saving
                      ? null
                      : () => setDialogState(() {
                            chosen = value;
                            error = null;
                          }),
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  constraints: const BoxConstraints(),
                  icon: Icon(
                    value <= chosen
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    size: 32,
                    color: value <= chosen
                        ? const Color(0xFFF5A623)
                        : Colors.grey.shade400,
                  ),
                );
              }),
            ),
            if (error != null) ...[
              const SizedBox(height: 8),
              Text(
                error!,
                style: const TextStyle(fontSize: 11.5, color: Colors.red),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: saving
                ? null
                : () {
                    _ratingDeclinedThisSession.add(complaint.ticketNo);
                    Navigator.of(dialogContext).pop();
                  },
            child: Text(t.translateDerivedText('not now')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Globals.swatchColor,
              foregroundColor: Colors.white,
            ),
            onPressed: saving
                ? null
                : () async {
                    if (chosen < 1) {
                      setDialogState(() =>
                          error = t.translateDerivedText('Tap a star to rate'));
                      return;
                    }
                    setDialogState(() => saving = true);
                    try {
                      final decoded = await _post({
                        "do": "rate_complaint",
                        "ticket_no": complaint.ticketNo,
                        "rating": "$chosen",
                      });
                      if (decoded == null || decoded["status"] != "Ok") {
                        setDialogState(() {
                          saving = false;
                          error = "${decoded?["statusMessage"] ?? t.translateDerivedText('Could not save your rating')}";
                        });
                        return;
                      }
                    } catch (_) {
                      setDialogState(() {
                        saving = false;
                        error = t.translateDerivedText('Could not save your rating');
                      });
                      return;
                    }
                    if (dialogContext.mounted) {
                      Navigator.of(dialogContext).pop("$chosen");
                    }
                  },
            child: saving
                ? const SizedBox(
                    height: 15,
                    width: 15,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : Text(t.translateDerivedText('submit')),
          ),
        ],
      ),
    ),
  );
}

/// Fetches the traveller's complaints and asks about the first closed one they
/// have not rated yet. For callers with no complaint list already in memory -
/// the home page, which is where most travellers land and may never open the
/// complaints screen again after a ticket closes.
///
/// Silent on failure: a home page has plenty else to show, and a rating prompt
/// is not worth an error in front of someone who came to look at safaris.
Future<void> promptForClosedComplaintRating(BuildContext context) async {
  try {
    final decoded = await _post({"do": "load_my_complaints"});
    if (decoded == null || decoded["status"] != "Ok") return;

    final items = List.from(decoded["data"] ?? [])
        .map((e) => Complaint.fromArray(List.from(e)))
        .toList();

    // Rows arrive newest first, so the last match is the oldest one still
    // unrated - ask about that before anything more recent.
    Complaint? pending;
    for (final c in items) {
      if (c.awaitingRating &&
          !_ratingDeclinedThisSession.contains(c.ticketNo)) {
        pending = c;
      }
    }
    if (pending == null || !context.mounted) return;

    await showComplaintRatingDialog(context, pending);
  } catch (_) {
    // Deliberately ignored - see above.
  }
}

/// List of the traveller's complaints, with a button to raise a new one.
class ComplaintsScreen extends StatefulWidget {
  const ComplaintsScreen({Key? key}) : super(key: key);

  @override
  State<ComplaintsScreen> createState() => _ComplaintsScreenState();
}

class _ComplaintsScreenState extends State<ComplaintsScreen> {
  List<Complaint> _items = [];
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }
    try {
      final decoded = await _post({"do": "load_my_complaints"});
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
            .map((e) => Complaint.fromArray(List.from(e)))
            .toList();
        _loading = false;
      });
      _promptForRating();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  /// Catches the traveller who never reopens a thread after it closes. One
  /// ticket at a time - the oldest unrated - so a backlog does not become a
  /// stack of dialogs.
  Future<void> _promptForRating() async {
    if (!mounted) return;
    Complaint? pending;
    for (final c in _items) {
      if (c.awaitingRating &&
          !_ratingDeclinedThisSession.contains(c.ticketNo)) {
        pending = c;
      }
    }
    if (pending == null) return;

    final saved = await showComplaintRatingDialog(context, pending);
    if (saved != null && mounted) {
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLanguageController.instance;

    return Scaffold(
      backgroundColor: const Color(0xFFE6EAE6),
      appBar: AppBar(
        backgroundColor: Globals.swatchColor,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(t.translateDerivedText('my complaints')),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: "complaints_screen_1",
        backgroundColor: Globals.swatchColor2,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_comment_rounded),
        label: Text(t.translateDerivedText('raise a complaint')),
        onPressed: () async {
          final raised = await Navigator.of(context).push<bool>(
            MaterialPageRoute(builder: (context) => const NewComplaintScreen()),
          );
          if (raised == true) {
            _load();
          }
        },
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? Center(child: LoadingAnimation(24))
            : _failed
                ? _message(
                    Icons.wifi_off_rounded,
                    Colors.red.shade400,
                    t.translateDerivedText(
                        'could not reach the server. pull down to try again'))
                : _items.isEmpty
                    ? _message(
                        Icons.sentiment_satisfied_alt_rounded,
                        Colors.grey,
                        t.translateDerivedText(
                            'no complaints raised. if something goes wrong on your trip, tell us here'))
                    : ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(0, 12, 0, 90),
                        itemCount: _items.length,
                        itemBuilder: (context, i) => _card(_items[i]),
                      ),
      ),
    );
  }

  /// Empty and error states stay scrollable so pull-to-refresh still works.
  Widget _message(IconData icon, Color colour, String text) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 140),
        Icon(icon, size: 56, color: colour),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade700, height: 1.4),
          ),
        ),
      ],
    );
  }

  Widget _card(Complaint c) {
    final colour = complaintStateColour(c.state);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: c.unread > 0 ? colour.withValues(alpha: 0.35) : Colors.grey.shade200,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => ComplaintThreadScreen(complaint: c),
              ),
            );
            _load();
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        c.subject,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                      ),
                    ),
                    if (c.unread > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.redAccent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          "${c.unread}",
                          style: const TextStyle(
                              color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _pill(c.ticketNo, Colors.grey.shade100, Colors.grey.shade800),
                    _pill(c.category, Globals.swatchColor.withValues(alpha: 0.10),
                        Globals.swatchColor),
                    _pill(complaintStateLabel(c.state), colour.withValues(alpha: 0.12), colour),
                    if (c.reservationId.isNotEmpty)
                      _pill("${AppLanguageController.instance.translateDerivedText('booking')} #${c.reservationId}",
                          Colors.blue.withValues(alpha: 0.10), Colors.blue.shade700),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  "${c.dated} ${c.timed}",
                  style: TextStyle(fontSize: 10.5, color: Colors.grey.shade500),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pill(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(
        text,
        style: TextStyle(color: fg, fontSize: 10, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Raise a new complaint.
class NewComplaintScreen extends StatefulWidget {
  /// Set when the traveller taps "report a problem" on a booking, so staff
  /// open the complaint beside that trip. Left empty for a general complaint.
  final String bookingId;
  const NewComplaintScreen({Key? key, this.bookingId = ""}) : super(key: key);

  @override
  State<NewComplaintScreen> createState() => _NewComplaintScreenState();
}

class _NewComplaintScreenState extends State<NewComplaintScreen> {
  final TextEditingController _subject = TextEditingController();
  final TextEditingController _details = TextEditingController();
  List<String> _categories = [];
  String? _category;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  @override
  void dispose() {
    _subject.dispose();
    _details.dispose();
    super.dispose();
  }

  /// Categories come from the server so staff can change them in settings
  /// without an app release.
  Future<void> _loadCategories() async {
    try {
      final decoded = await _post({"do": "load_complaint_categories"});
      if (!mounted) return;
      setState(() {
        _categories = decoded != null && decoded["status"] == "Ok"
            ? List.from(decoded["data"] ?? []).map((e) => "$e").toList()
            : [];
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submit() async {
    final t = AppLanguageController.instance;
    if (_category == null) {
      _snack(t.translateDerivedText('choose a category'));
      return;
    }
    if (_subject.text.trim().isEmpty) {
      _snack(t.translateDerivedText('tell us briefly what the problem is'));
      return;
    }
    if (_details.text.trim().isEmpty) {
      _snack(t.translateDerivedText('please describe what happened'));
      return;
    }

    setState(() => _saving = true);
    try {
      final decoded = await _post({
        "do": "submit_complaint",
        "category": _category,
        "subject": _subject.text.trim(),
        "details": _details.text.trim(),
        "reservationid": widget.bookingId,
      });
      if (!mounted) return;
      setState(() => _saving = false);

      if (decoded == null || decoded["status"] != "Ok") {
        _snack(decoded?["statusMessage"]?.toString() ??
            t.translateDerivedText('could not send your complaint'));
        return;
      }

      final ticket = "${(decoded["data"] as List).first}";
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: Text(t.translateDerivedText('complaint received')),
          content: Text(
            "${t.translateDerivedText('your reference is')} $ticket. "
            "${t.translateDerivedText('we will reply in the app and you can follow it up there')}",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(t.translateDerivedText('ok')),
            ),
          ],
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        _snack(t.translateDerivedText('could not send your complaint'));
      }
    }
  }

  void _snack(String m) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLanguageController.instance;

    return Scaffold(
      backgroundColor: const Color(0xFFE6EAE6),
      appBar: AppBar(
        backgroundColor: Globals.swatchColor,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(t.translateDerivedText('raise a complaint')),
      ),
      body: _loading
          ? Center(child: LoadingAnimation(24))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.bookingId.isNotEmpty) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Globals.swatchColor.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.link_rounded, size: 18, color: Globals.swatchColor),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              "${t.translateDerivedText('about your booking')} #${widget.bookingId}",
                              style: TextStyle(fontSize: 12, color: Globals.swatchColor),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  _label(t.translateDerivedText('what is this about')),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: _category,
                        hint: Text(t.translateDerivedText('choose a category')),
                        items: _categories
                            .map((c) => DropdownMenuItem(
                                  value: c,
                                  child: Text(t.translateDerivedText(c)),
                                ))
                            .toList(),
                        onChanged: (v) => setState(() => _category = v),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _label(t.translateDerivedText('subject')),
                  _field(_subject, t.translateDerivedText('one line, e.g. room was not ready'), 1),
                  const SizedBox(height: 16),
                  _label(t.translateDerivedText('what happened')),
                  _field(_details,
                      t.translateDerivedText('give us the details so we can put it right'), 6),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _saving ? null : _submit,
                      icon: const Icon(Icons.send_rounded),
                      label: Text(_saving
                          ? t.translateDerivedText('sending')
                          : t.translateDerivedText('submit complaint')),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Globals.swatchColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
      );

  Widget _field(TextEditingController c, String hint, int lines) => TextField(
        controller: c,
        maxLines: lines,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(fontSize: 13, color: Colors.grey.shade500),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: Colors.grey.shade200),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: Colors.grey.shade200),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: Globals.swatchColor),
          ),
        ),
      );
}

/// The conversation on one complaint: what was reported, what staff replied,
/// and a box to follow it up.
class ComplaintThreadScreen extends StatefulWidget {
  final Complaint complaint;
  const ComplaintThreadScreen({Key? key, required this.complaint}) : super(key: key);

  @override
  State<ComplaintThreadScreen> createState() => _ComplaintThreadScreenState();
}

class _ComplaintThreadScreenState extends State<ComplaintThreadScreen> {
  final TextEditingController _reply = TextEditingController();
  final ScrollController _scroll = ScrollController();
  List<ComplaintMessage> _messages = [];
  String _state = "";
  String _rating = "";
  bool _loading = true;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _state = widget.complaint.state;
    _load();
  }

  @override
  void dispose() {
    _reply.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final decoded = await _post({
        "do": "load_complaint_thread",
        "ticket_no": widget.complaint.ticketNo,
      });
      if (!mounted) return;
      setState(() {
        if (decoded != null && decoded["status"] == "Ok") {
          _messages = List.from(decoded["data"] ?? [])
              .map((e) => ComplaintMessage.fromArray(List.from(e)))
              .toList();
          final s = "${decoded["state"] ?? ""}";
          if (s.isNotEmpty) _state = s;
            _rating = "${decoded["rating"] ?? ""}";
        }
        _loading = false;
      });
      _toBottom();
      _maybeAskForRating();
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  /// Opening a closed thread is the moment the traveller is actually looking
  /// at how it was handled, so it is the best time to ask.
  Future<void> _maybeAskForRating() async {
    if (!mounted) return;
    if (_state != "resolved" || _rating.trim().isNotEmpty) return;
    if (_ratingDeclinedThisSession.contains(widget.complaint.ticketNo)) return;

    final saved = await showComplaintRatingDialog(
      context,
      Complaint(
        ticketNo: widget.complaint.ticketNo,
        category: widget.complaint.category,
        subject: widget.complaint.subject,
        details: widget.complaint.details,
        state: _state,
        dated: widget.complaint.dated,
        timed: widget.complaint.timed,
        unread: 0,
        reservationId: widget.complaint.reservationId,
        rating: _rating,
      ),
    );
    if (saved != null && mounted) {
      setState(() => _rating = saved);
    }
  }

  Future<void> _send() async {
    final text = _reply.text.trim();
    if (text.isEmpty || _sending) {
      return;
    }
    setState(() => _sending = true);
    try {
      final decoded = await _post({
        "do": "post_complaint_message",
        "ticket_no": widget.complaint.ticketNo,
        "message": text,
      });
      if (!mounted) return;
      setState(() => _sending = false);
      if (decoded != null && decoded["status"] == "Ok") {
        _reply.clear();
        await _load();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(decoded?["statusMessage"]?.toString() ??
              AppLanguageController.instance
                  .translateDerivedText('could not send your message')),
        ));
      }
    } catch (_) {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLanguageController.instance;
    final colour = complaintStateColour(_state);

    return Scaffold(
      backgroundColor: const Color(0xFFE6EAE6),
      appBar: AppBar(
        backgroundColor: Globals.swatchColor,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.complaint.ticketNo, style: const TextStyle(fontSize: 15)),
            Text(
              complaintStateLabel(_state),
              style: const TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: colour.withValues(alpha: 0.10),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Text(
              "${widget.complaint.category} — ${widget.complaint.subject}",
              style: TextStyle(fontSize: 12, color: colour, fontWeight: FontWeight.w700),
            ),
          ),
          Expanded(
            child: _loading
                ? Center(child: LoadingAnimation(24))
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.builder(
                      controller: _scroll,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(14),
                      itemCount: _messages.length,
                      itemBuilder: (context, i) => _bubble(_messages[i]),
                    ),
                  ),
          ),
          // A resolved ticket stays readable but is no longer a conversation.
          if (_state == "resolved" || _state == "disregarded")
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              color: Colors.white,
              child: Text(
                t.translateDerivedText(
                    'this complaint is closed. raise a new one if you still need help'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            )
          else
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 12),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _reply,
                        minLines: 1,
                        maxLines: 4,
                        decoration: InputDecoration(
                          hintText: t.translateDerivedText('write a reply'),
                          hintStyle: TextStyle(fontSize: 13, color: Colors.grey.shade500),
                          filled: true,
                          fillColor: Colors.grey.shade50,
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(22),
                            borderSide: BorderSide(color: Colors.grey.shade200),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(22),
                            borderSide: BorderSide(color: Colors.grey.shade200),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      onPressed: _sending ? null : _send,
                      icon: Icon(Icons.send_rounded, color: Globals.swatchColor),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _bubble(ComplaintMessage m) {
    final mine = m.isMine;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
            maxWidth: min(MediaQuery.of(context).size.width * 0.78, 520.0)),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: mine ? Globals.swatchColor : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(mine ? 16 : 4),
            bottomRight: Radius.circular(mine ? 4 : 16),
          ),
          border: mine ? null : Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              m.message,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: mine ? Colors.white : Colors.grey.shade900,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              "${m.dated} ${m.timed}",
              style: TextStyle(
                fontSize: 9.5,
                color: mine ? Colors.white70 : Colors.grey.shade500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
