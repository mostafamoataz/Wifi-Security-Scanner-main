import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wifishield/main.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('Feature card is readable and tappable in ${brightness.name}', (tester) async {
      var taps = 0;
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(brightness: brightness),
        home: Scaffold(body: FeatureCard(
          icon: Icons.wifi,
          iconBackground: Colors.blue,
          title: 'Wi-Fi Scanner',
          subtitle: 'Scan nearby Wi-Fi and inspect details.',
          onTap: () => taps++,
        )),
      ));
      expect(find.text('Wi-Fi Scanner'), findsOneWidget);
      await tester.tap(find.text('Wi-Fi Scanner'));
      await tester.pump();
      expect(taps, 1);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('Feature card handles narrow layout and large text', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.linear(2)),
      child: Center(child: SizedBox(width: 320, child: FeatureCard(
        icon: Icons.security,
        iconBackground: Colors.blue,
        title: 'MITM Attack Detection',
        subtitle: 'Detect if someone is intercepting your data',
        onTap: () {},
      ))),
    ))));
    expect(find.text('MITM Attack Detection'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
