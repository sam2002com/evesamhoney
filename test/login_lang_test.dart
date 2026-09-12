import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:LaQuete/localization/app_language_controller.dart';

/// Every literal the sign-in and registration screens ask for, in every
/// language. A string that falls through untranslated renders as English
/// under a Swahili picker, which is the bug this guards against.
void main() {
  const strings = ['Account Created','Cancel','Check your internet connection','Complete','Confirm password','Create','Create Account','Details error','Email','Enter OTP Code','Enter your password','Error','Explore the beauty of untamed African wilderness.','Forgot password?','Get started!','Have an account?','Hi there! welcome to LaQuete Safaris','I agree to the Terms of Service and Privacy Policy.','Internet connection error','Invalid','Invalid OTP','Invalid email','Invalid email or ID number','Invalid mobile','Join us for an unforgettable journey.','Log In','Login','Login failed','Luxury accommodation and breathtaking views.','Mobile','Mobile ','Names','New User? Create Account','Next','Ok','Password','Password Confirmation','Password and password confirmation did not match','Password error','Password error ','Please enter correct OTP','Please enter correct OTP code','Please enter correct Password and Confirmation','Please enter correct email address','Please enter correct mobile number','Previous','Reset password','Seamless booking and personalized experiences.','Select currency','Send OTP','Sign In','Sign in','Sign-up failed','Skip','Submit','Terms of Service','To create an account, you must agree to the terms of service and the privacy policy','Verify Mobile','Welcome to global La Quete Safaris','You have created your account, please login','Your dream holiday is waiting','Your tour and travel companion'];

  test('every sign-in and sign-up string is translated in every language', () {
    final c = AppLanguageController.instance;
    var failures = 0;
    for (final lang in AppLanguageController.supportedLanguages) {
      if (lang.code == 'en') continue;
      final missing = <String>[];
      for (final s in strings) {
        if (!c.hasDerivedEntry(lang.code, s)) missing.add(s);
      }
      debugPrint('  ${lang.code}: ${strings.length - missing.length}/${strings.length}'
          '${missing.isEmpty ? "" : "  MISSING: ${missing.join(" | ")}"}');
      failures += missing.length;
    }
    expect(failures, 0);
  });
}
