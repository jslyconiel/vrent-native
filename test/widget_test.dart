import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:vrent/core/theme/app_theme.dart';
import 'package:vrent/features/intro/intro_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('VRent introduction screen test', (WidgetTester tester) async {
    bool getStartedPressed = false;

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        home: IntroScreen(
          onGetStarted: () {
            getStartedPressed = true;
          },
        ),
      ),
    );

    // Wait for entrance animations.
    await tester.pumpAndSettle();

    // Verify the introduction screen.
    expect(find.byType(IntroScreen), findsOneWidget);

    // VRent appears in both the header and footer.
    expect(find.text('VRent'), findsNWidgets(2));

    // Verify the premium introduction headings.
    expect(find.text('More than\na room.'), findsOneWidget);

    expect(find.text('A place to belong.'), findsOneWidget);

    // Verify the Get Started button.
    final getStartedButton = find.text('Get Started');

    expect(getStartedButton, findsOneWidget);

    // Scroll to the button if necessary.
    await tester.ensureVisible(getStartedButton);
    await tester.pumpAndSettle();

    // Test the navigation callback.
    await tester.tap(getStartedButton);
    await tester.pumpAndSettle();

    expect(getStartedPressed, isTrue);
  });

  testWidgets('VRent Sign in button test', (WidgetTester tester) async {
    bool signInPressed = false;

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        home: IntroScreen(
          onGetStarted: () {
            signInPressed = true;
          },
        ),
      ),
    );

    await tester.pumpAndSettle();

    final signInButton = find.text('Sign in');

    expect(signInButton, findsOneWidget);

    await tester.ensureVisible(signInButton);
    await tester.tap(signInButton);
    await tester.pumpAndSettle();

    expect(signInPressed, isTrue);
  });
}
