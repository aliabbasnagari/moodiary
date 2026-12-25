import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:moodiary/widgets/reveal.dart';

void main() {
  testWidgets('Reveal isolates its stagger animation in a repaint boundary',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Reveal(child: Text('card')),
    ));
    await tester.pump();

    expect(
      find.descendant(
        of: find.byType(Reveal),
        matching: find.byType(RepaintBoundary),
      ),
      findsOneWidget,
    );
  });
}