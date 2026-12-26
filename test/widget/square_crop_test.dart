import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

void main() {
  testWidgets(
    'the system photo picker can remain open longer than a bridge call',
    (tester) async {
      final selection = Completer<String>();
      const channel = MethodChannel('valora/native');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (_) => selection.future);
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final pending = NativeBridge.pickImageResult();
      await tester.pump(const Duration(minutes: 2));
      selection.complete('file:///photo.png');
      expect((await pending).value, 'file:///photo.png');
    },
  );

  test('four corners stay anchored and square on panoramic images', () {
    const size = Size(1000, 100);
    const start = Rect.fromLTWH(.45, 0, .10, 1);
    for (final corner in [
      Alignment.topLeft,
      Alignment.topRight,
      Alignment.bottomLeft,
      Alignment.bottomRight,
    ]) {
      final opposite = Alignment(-corner.x, -corner.y);
      final anchor = opposite.withinRect(start);
      for (final amount in [-1000.0, -32.0, 42.0, 1000.0]) {
        final rect = resizeSquareCrop(
          start,
          size,
          corner,
          Offset(corner.x * amount, 0),
        );
        expect(
          rect.width * size.width,
          closeTo(rect.height * size.height, .00001),
        );
        expect((opposite.withinRect(rect) - anchor).distance, lessThan(.00001));
        expect(rect.top, greaterThanOrEqualTo(0));
        expect(rect.bottom, lessThanOrEqualTo(1));
      }
    }
  });
}
