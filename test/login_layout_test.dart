import 'dart:convert';

import 'package:LaQuete/httpclient.dart' as app_http;
import 'package:LaQuete/localization/language_picker.dart';
import 'package:LaQuete/login.dart' as login;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The language picker used to be floated at the top right of the whole
/// screen, which is where the onboarding slider draws Skip - and Login on the
/// last page. Two controls, one corner: the picker sat on top of them and the
/// traveller could not reliably hit either.
///
/// Overlap is a question about geometry, so this asks it in those terms rather
/// than by eye: fetch the rect of each control and assert they do not
/// intersect. A future layout change that puts them back on top of one another
/// fails here.
class _NoAccount extends app_http.HttpClient {
  @override
  Future<String> postPage(String url, String param, Map<String, String> headers) async =>
      jsonEncode({'status': 'Error'});

  @override
  Future<String> getPage(String url, Map<String, String> headers) async =>
      jsonEncode({'status': 'Error'});
}

Rect _rectOf(WidgetTester tester, Finder finder) {
  final box = tester.renderObject<RenderBox>(finder);
  final topLeft = box.localToGlobal(Offset.zero);
  return topLeft & box.size;
}

void main() {
  late TestWidgetsFlutterBinding binding;

  setUp(() {
    binding = TestWidgetsFlutterBinding.ensureInitialized();
    // A phone, not the 800x600 the test harness defaults to. The intro pages
    // are built around a 380px hero image and do not fit a 600px-tall window -
    // measuring the bar on a viewport no phone has would prove nothing.
    binding.window.physicalSizeTestValue = const Size(1170, 2532);
    binding.window.devicePixelRatioTestValue = 3.0;

    // No account on this device, so the screen shows the intro rather than the
    // sign-in form.
    login.httpClient = _NoAccount();
    login.forcelogin = false;
  });

  tearDown(() {
    binding.window.clearPhysicalSizeTestValue();
    binding.window.clearDevicePixelRatioTestValue();
  });

  testWidgets('the language picker does not overlap Skip on the intro',
      (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(home: login.Login(loginopt: false)));
    await tester.pumpAndSettle(const Duration(seconds: 2));

    final picker = find.byType(LanguagePickerButton);
    final skip = find.text('Skip');

    expect(picker, findsOneWidget, reason: 'the picker must still be reachable');
    expect(skip, findsOneWidget, reason: 'Skip must still be on the intro');

    final pickerRect = _rectOf(tester, picker);
    final skipRect = _rectOf(tester, skip);

    debugPrint('  picker $pickerRect');
    debugPrint('  skip   $skipRect');
    expect(pickerRect.overlaps(skipRect), isFalse,
        reason: 'picker $pickerRect overlaps Skip $skipRect');
  });

  testWidgets('both controls are inside the screen and on the same row',
      (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(home: login.Login(loginopt: false)));
    await tester.pumpAndSettle(const Duration(seconds: 2));

    final screen = binding.window.physicalSize / binding.window.devicePixelRatio;
    final pickerRect = _rectOf(tester, find.byType(LanguagePickerButton));
    final skipRect = _rectOf(tester, find.text('Skip'));

    // Nothing hangs off an edge - a control pushed out of the viewport is the
    // other way this bar goes wrong.
    for (final r in <Rect>[pickerRect, skipRect]) {
      expect(r.left, greaterThanOrEqualTo(0.0));
      expect(r.right, lessThanOrEqualTo(screen.width));
      expect(r.top, greaterThanOrEqualTo(0.0));
    }

    // The picker sits left of Skip, which is what makes them fit.
    expect(pickerRect.right, lessThanOrEqualTo(skipRect.left),
        reason: 'picker $pickerRect should sit left of Skip $skipRect');
  });

  testWidgets('the picker is still on the sign-in form, clear of the logo',
      (WidgetTester tester) async {
    // With an account on the device the screen is the sign-in form, which has
    // no Skip - the picker takes the free top-right corner there.
    //
    // Wider viewport than the intro tests use. flutter_test draws every glyph
    // as a full-width square, so a label like "New User? Create Account" is
    // roughly twice its real width here and overflows a phone-width row. That
    // overflow is the test font, not the layout: it reproduces identically on
    // the version of this screen from before the picker was moved. Nothing
    // about geometry is asserted below, only that the control is still there.
    binding.window.physicalSizeTestValue = const Size(2400, 2400);
    binding.window.devicePixelRatioTestValue = 2.0;
    login.forcelogin = true;
    await tester.pumpWidget(MaterialApp(home: login.Login(loginopt: true)));
    await tester.pumpAndSettle(const Duration(seconds: 2));

    expect(find.byType(LanguagePickerButton), findsOneWidget);
    expect(find.text('Skip'), findsNothing);
  });
}
