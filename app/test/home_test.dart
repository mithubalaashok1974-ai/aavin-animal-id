import 'package:aavin_animal_id/domain.dart';
import 'package:aavin_animal_id/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('home exposes the offline enrollment and identification actions',
      (tester) async {
    tester.view.physicalSize = const Size(400, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    String? selected;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: HomePage(
          registry: Registry(),
          register: () => selected = 'register',
          identify: () => selected = 'identify',
          showRegistry: () => selected = 'registry',
        ),
      ),
    ));

    expect(find.text('Offline identification ready'), findsOneWidget);
    await tester.tap(find.text('Identify animal'));
    expect(selected, 'identify');
    await tester.ensureVisible(find.text('Register animal'));
    await tester.tap(find.text('Register animal'));
    expect(selected, 'register');
    await tester.ensureVisible(find.text('Animal registry'));
    await tester.tap(find.text('Animal registry'));
    expect(selected, 'registry');
  });
}
