import 'package:flutter_test/flutter_test.dart';
import 'package:smart_lawyer/sync/merge_rule.dart';

void main() {
  test('التعديل الأحدث يكسب', () {
    expect(
      shouldApply(localTs: 100, localDevice: 'a', incomingTs: 200, incomingDevice: 'b'),
      isTrue,
    );
  });

  test('التعديل الأقدم ما يكسبش', () {
    expect(
      shouldApply(localTs: 200, localDevice: 'a', incomingTs: 100, incomingDevice: 'b'),
      isFalse,
    );
  });

  test('لو الوقت متساوي يكسب الجهاز الأكبر معرفاً', () {
    expect(
      shouldApply(localTs: 100, localDevice: 'a', incomingTs: 100, incomingDevice: 'b'),
      isTrue,
    );
    expect(
      shouldApply(localTs: 100, localDevice: 'b', incomingTs: 100, incomingDevice: 'a'),
      isFalse,
    );
  });

  test('لو الصف مش موجود محلياً يتطبق', () {
    expect(
      shouldApply(localTs: null, localDevice: null, incomingTs: 1, incomingDevice: 'x'),
      isTrue,
    );
  });
}
