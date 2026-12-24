import 'package:flutter_test/flutter_test.dart';
import 'package:vexa_studio/models/project.dart';

void main() {
  test('split keeps total length and ignores edge cuts', () {
    const clips = [Clip(0, 1000)];
    final out = splitClip(clips, 0, 400);
    expect(out.length, 2);
    expect(out[0].length + out[1].length, 1000);
    expect(splitClip(clips, 0, 20), same(clips));
  });
}
