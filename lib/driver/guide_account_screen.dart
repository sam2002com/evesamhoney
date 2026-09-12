import 'dart:convert';

import 'package:flutter/material.dart';

import '../config.dart';
import '../httpclient.dart';
import '../localization/app_language_controller.dart';
import '../component/app_background.dart';
import '../component/page_header.dart';
import '../localization/language_picker.dart';

/// Account screen for a tour guide or driver.
///
/// They are `client` rows like travellers, so the same profile_update.php
/// endpoints serve them — there was simply no screen calling them from this
/// side of the app, which left a guide unable to correct their own phone
/// number or change a password after a staff reset.
class GuideAccountScreen extends StatefulWidget {
  const GuideAccountScreen({Key? key}) : super(key: key);

  @override
  State<GuideAccountScreen> createState() => _GuideAccountScreenState();
}

class _GuideAccountScreenState extends State<GuideAccountScreen> {
  final HttpClient httpClient = HttpClient();

  final TextEditingController _names = TextEditingController();
  final TextEditingController _mobile = TextEditingController();
  final TextEditingController _email = TextEditingController();

  final TextEditingController _current = TextEditingController();
  final TextEditingController _newPass = TextEditingController();
  final TextEditingController _confirm = TextEditingController();

  bool _savingProfile = false;
  bool _savingPassword = false;

  @override
  void initState() {
    super.initState();
    _names.text = Globals.names;
    _mobile.text = Globals.mobile;
    _email.text = Globals.email;
  }

  @override
  void dispose() {
    _names.dispose();
    _mobile.dispose();
    _email.dispose();
    _current.dispose();
    _newPass.dispose();
    _confirm.dispose();
    super.dispose();
  }

  String _t(String value) =>
      AppLanguageController.instance.translateDerivedText(value);

  Future<Map<String, dynamic>?> _post(Map<String, dynamic> body) async {
    body.addAll({
      "HTTP_USER_AGENT": "ANDROID",
      "imei": Globals.deviceid,
    });
    final headers = {"Content-Type": "application/x-www-form-urlencoded"};
    final response = await httpClient.postPage(
      "${Globals.server}profile_update.php",
      "rid=${jsonEncode(body)}",
      headers,
    );
    if (response.isEmpty) return null;
    return jsonDecode(response) as Map<String, dynamic>;
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  /// Each field is its own endpoint, so they are sent one at a time and the
  /// first failure stops the rest — a half-saved profile is worse than none.
  Future<void> _saveProfile() async {
    final names = _names.text.trim();
    final mobile = _mobile.text.trim();
    final email = _email.text.trim();

    if (names.isEmpty || mobile.isEmpty || email.isEmpty) {
      _say(_t('Name, mobile and email are all needed.'));
      return;
    }

    setState(() => _savingProfile = true);
    try {
      for (final step in [
        {"act": "update_names", "names": names},
        {"act": "update_mobile", "mobile": mobile},
        {"act": "update_email", "email": email},
      ]) {
        final decoded = await _post(Map<String, dynamic>.from(step));
        if (decoded == null || decoded["status"] != "Ok") {
          _say(decoded?["statusMessage"]?.toString() ??
              _t('Could not save your details'));
          setState(() => _savingProfile = false);
          return;
        }
      }
      Globals.names = names;
      Globals.mobile = mobile;
      Globals.email = email;
      _say(_t('Saved.'));
    } catch (e) {
      _say("Error: $e");
    }
    if (mounted) setState(() => _savingProfile = false);
  }

  Future<void> _changePassword() async {
    final current = _current.text;
    final next = _newPass.text;
    final confirm = _confirm.text;

    if (current.isEmpty || next.isEmpty || confirm.isEmpty) {
      _say(_t('Fill in all three password fields.'));
      return;
    }
    if (next != confirm) {
      _say(_t('The two passwords do not match.'));
      return;
    }
    if (next.length < 6) {
      _say(_t('Use a password of at least 6 characters.'));
      return;
    }

    setState(() => _savingPassword = true);
    try {
      // current_password is required by the endpoint: it used to accept a
      // bare email and change whichever account that named.
      final decoded = await _post({
        "act": "update_password",
        "password": next,
        "current_password": current,
      });
      if (decoded == null || decoded["status"] != "Ok") {
        _say(decoded?["statusMessage"]?.toString() ??
            _t('Could not change your password'));
      } else {
        _current.clear();
        _newPass.clear();
        _confirm.clear();
        _say(_t('Password changed.'));
      }
    } catch (e) {
      _say("Error: $e");
    }
    if (mounted) setState(() => _savingPassword = false);
  }

  Widget _field(String label, TextEditingController controller,
      {bool obscure = false, TextInputType? type}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        obscureText: obscure,
        keyboardType: type,
        decoration: InputDecoration(
          labelText: _t(label),
          border: const OutlineInputBorder(),
          isDense: true,
        ),
      ),
    );
  }

  Widget _card(String title, List<Widget> children) {
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_t(title),
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.bold)),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppLanguageController.instance,
      builder: (context, _) => Scaffold(
        backgroundColor: AppBackground.ground,
        // Transparent over the banner, which carries the title instead.
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          elevation: 0,
          actions: const [
            Padding(
              padding: EdgeInsets.only(right: 8),
              child: Center(child: LanguagePickerButton()),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            PageHeader(
              title: _t('Account'),
              subtitle: Globals.names,
              trailing: const PageHeaderAvatar(),
            ),
            const SizedBox(height: 16),
            _card('Your details', [
              _field('Full name', _names),
              _field('Mobile', _mobile, type: TextInputType.phone),
              _field('Email', _email, type: TextInputType.emailAddress),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Globals.swatchColor,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: _savingProfile ? null : _saveProfile,
                  child: _savingProfile
                      ? const SizedBox(
                          height: 16,
                          width: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : Text(_t('Save')),
                ),
              ),
            ]),
            _card('Change password', [
              _field('Current password', _current, obscure: true),
              _field('New password', _newPass, obscure: true),
              _field('Confirm new password', _confirm, obscure: true),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Globals.swatchColor,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: _savingPassword ? null : _changePassword,
                  child: _savingPassword
                      ? const SizedBox(
                          height: 16,
                          width: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : Text(_t('Change password')),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
