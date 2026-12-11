import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vrent/core/widgets/vrent_ui_states.dart';

Widget host(Widget child) {
  return MaterialApp(home: Scaffold(body: child));
}

void main() {
  testWidgets('loading message is visible', (tester) async {
    await tester.pumpWidget(
      host(const VRentLoadingState(message: 'Loading properties...')),
    );

    expect(find.text('Loading properties...'), findsOneWidget);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('empty property state', (tester) async {
    await tester.pumpWidget(host(VRentFeatureStates.properties()));

    expect(find.text('No properties found'), findsOneWidget);
  });

  testWidgets('empty booking state', (tester) async {
    await tester.pumpWidget(host(VRentFeatureStates.bookings()));

    expect(find.text('No bookings yet'), findsOneWidget);
  });

  testWidgets('retry button invokes callback', (tester) async {
    var retried = false;

    await tester.pumpWidget(
      host(VRentErrorState(onRetry: () => retried = true)),
    );

    await tester.tap(find.text('Try again'));
    await tester.pump();

    expect(retried, isTrue);
  });

  testWidgets('unavailable feature state', (tester) async {
    await tester.pumpWidget(host(VRentFeatureStates.unavailable()));

    expect(find.text('Feature unavailable'), findsOneWidget);
  });

  testWidgets('empty receipts state', (tester) async {
    await tester.pumpWidget(host(VRentFeatureStates.receipts()));

    expect(find.text('No receipts yet'), findsOneWidget);
  });

  testWidgets('action hidden without callback', (tester) async {
    await tester.pumpWidget(host(VRentFeatureStates.properties()));

    expect(find.text('Refresh properties'), findsNothing);
  });

  testWidgets('property skeleton renders', (tester) async {
    await tester.pumpWidget(
      host(
        const Center(
          child: SizedBox(width: 320, child: VRentPropertySkeleton()),
        ),
      ),
    );

    expect(find.byType(VRentPropertySkeleton), findsOneWidget);

    expect(tester.takeException(), isNull);
  });
}
