import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:judgy/core/mood.dart';
import 'package:judgy/ui/judgy_face.dart';

void main() {
  test('lerp hits both ends and the middle', () {
    const a = FaceParams.happy;
    const b = FaceParams.sad;
    expect(FaceParams.lerp(a, b, 0), a);
    expect(FaceParams.lerp(a, b, 1), b);
    expect(FaceParams.lerp(a, b, 0.5).tear, closeTo(0.5, 1e-9));
  });

  test('every mood has its own in-range face', () {
    final faces = Mood.values.map(FaceParams.forMood).toList();
    expect(faces.toSet().length, Mood.values.length);
    for (final f in faces) {
      expect(f.eyeHeight, inInclusiveRange(0, 1));
      expect(f.lidCover, inInclusiveRange(0, 1));
      expect(f.lidAngle, inInclusiveRange(-1, 1));
      expect(f.glance, inInclusiveRange(-1, 1));
      expect(f.tear, inInclusiveRange(0, 1));
    }
  });

  testWidgets('face renders and blends between moods', (tester) async {
    Widget app(Mood m) =>
        MaterialApp(home: Scaffold(body: Center(child: JudgyFace(mood: m))));
    await tester.pumpWidget(app(Mood.happy));
    expect(find.byType(JudgyFace), findsOneWidget);
    await tester.pumpWidget(app(Mood.done));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump(JudgyFace.blendDuration);
    expect(tester.takeException(), isNull);
    // Let the pending blink timer finish so the test ends cleanly.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 7));
  });
}
