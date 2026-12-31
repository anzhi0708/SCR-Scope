import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:dot_scr_parser/src/scr_parser.dart';
import 'package:dot_scr_parser/src/explorer.dart';
import 'package:dot_scr_parser/src/strings.dart';

Uint8List sample() => File('assets/sample.scr').readAsBytesSync();
void main() {
  test('verified sample matches original SCR structure and topology', () {
    final d = ScrParser.inspect(sample());
    expect(d.issue, isNull);
    expect(d.bytes.length, 706);
    expect(d.version, 1006);
    expect(d.sections.map((f) => [f.offset, f.length]), [
      [0, 54],
      [54, 128],
      [182, 351],
      [533, 173],
    ]);
    final s = d.screens.single;
    expect(
      [s.columns, s.rows, s.width, s.height, s.connectedCount],
      [4, 2, 512, 256, 8],
    );
    final route = s.routes.single;
    expect(route.map((c) => c.index), List.generate(8, (i) => i));
    expect(route.map((c) => [c.x, c.y]), [
      [384, 0],
      [256, 0],
      [128, 0],
      [0, 0],
      [0, 128],
      [128, 128],
      [256, 128],
      [384, 128],
    ]);
    expect(route.first.offset, 0x1af);
    expect(route.first.mapping, 'S1 P1 #1');
    expect(route.every((c) => c.width == 128 && c.height == 128), isTrue);
  });
  test('all 706 bytes resolve to exactly one leaf with valid ranges', () {
    final d = ScrParser.inspect(sample());
    var end = 0;
    for (final leaf in d.leaves) {
      expect(leaf.offset, end);
      expect(leaf.length, greaterThan(0));
      end = leaf.end;
    }
    expect(end, d.bytes.length);
    for (var i = 0; i < end; i++) {
      expect(d.fieldAt(i)!.contains(i), isTrue);
    }
    final width = d.fieldAt(0x1af + 12)!;
    expect(width.key, 'width');
    expect(width.value, '128');
    expect(width.cardOffset, 0x1af);
    expect(
      d.ancestors(width),
      containsAll(['card@431', 'screen@319', 'screenData@182']),
    );
  });
  test(
    'selecting byte, card, and teaching step uses the same coordinate metadata',
    () {
      final d = ScrParser.inspect(sample()), e = Explorer(d);
      e.selectByte(0x1af + 13, SelectionOrigin.hex);
      expect(e.selection.value!.field.key, 'width');
      expect(e.selectedCard.value, 0x1af);
      e.selectCard(d.screens.single.routes.single.first);
      expect(e.selection.value!.field.offset, 0x1af);
      expect(e.selection.value!.field.length, 17);
      e.jumpLesson(0);
      expect(e.selection.value!.field.key, 'header');
      expect(e.selectedCard.value, isNull);
      e.dispose();
    },
  );
  test(
    'invalid/truncated bytes remain inspectable, never interpreted as geometry',
    () {
      final bad = sample();
      bad[0] = 0;
      final d = ScrParser.inspect(bad);
      expect(d.issue!.code, 'magicError');
      expect(d.screens, isEmpty);
      expect(d.fieldAt(4)!.key, 'raw');
      final corrupt = sample();
      corrupt[0x1af + 12] ^= 1;
      expect(ScrParser.inspect(corrupt).issue!.code, 'checksumError');
      expect(
        ScrParser.inspect(Uint8List.sublistView(sample(), 0, 100)).issue!.code,
        'lengthError',
      );
      expect(ScrParser.inspect(Uint8List(0)).issue!.code, 'sizeError');
    },
  );
  test('unverified version is rejected even with valid checksums', () {
    final b = sample(), p = ByteData.sublistView(b);
    p.setUint16(182, 1007, Endian.little);
    int sum(int a, int z) =>
        b.sublist(a, z).fold<int>(0, (s, v) => (s + v) & 0xffff);
    p.setUint16(184, sum(186, 533), Endian.little);
    p.setUint16(4, sum(6, 533), Endian.little);
    expect(ScrParser.inspect(b).issue!.code, 'versionError');
  });
  test(
    'multiport, disconnected slots and repeated routes match source parser',
    () {
      void checksum(Uint8List bytes) {
        final p = ByteData.sublistView(bytes);
        int sum(int a, int z) =>
            bytes.sublist(a, z).fold<int>(0, (s, v) => (s + v) & 0xffff);
        p.setUint16(184, sum(186, 533), Endian.little);
        p.setUint16(4, sum(6, 533), Endian.little);
      }

      final b = sample();
      for (int i = 0; i < 8; i++) {
        final p = 0x149 + i * 17;
        if (b[p + 2] >= 4) {
          b[p + 1] = 1;
          b[p + 2] -= 4;
        }
      }
      checksum(b);
      final two = ScrParser.inspect(b);
      expect(two.issue, isNull);
      expect(two.screens.single.routes.map((c) => c.length), [4, 4]);
      final empty = sample();
      empty[0x149] = 255;
      checksum(empty);
      expect(ScrParser.inspect(empty).screens.single.connectedCount, 7);
      final repeated = sample();
      repeated[0x14b] = 0;
      checksum(repeated);
      expect(ScrParser.inspect(repeated).issue!.code, 'duplicateError');
    },
  );
  test('DVI graphics resolution is distinct from screen extent', () {
    final d = ScrParser.inspect(sample());
    expect(d.fieldAt(60)!.value, '1475');
    expect(d.fieldAt(62)!.value, '922');
    expect(d.screens.single.width, 512);
  });
  test('all verified fields decode on the original standard sample', () {
    final d = ScrParser.inspect(sample());
    final expected = <int, (String, int, String?)>{
      16: ('headerReserved', 38, null),
      58: ('dviPortCols', 1, '1'),
      59: ('dviPortRows', 1, '1'),
      64: ('dviReserved', 118, null),
      186: ('screenReserved', 6, null),
      192: ('dviOffsetX', 2, '0'),
      194: ('dviOffsetY', 2, '0'),
      208: ('screenReserved', 2, null),
      214: ('screenReserved', 100, null),
      537: ('adjustReserved', 128, null),
      666: ('zoomX', 1, '0'),
      667: ('scaleX', 1, '1'),
      668: ('zoomY', 1, '0'),
      669: ('scaleY', 1, '1'),
      670: ('virtualMap', 1, '0xE4'),
      671: ('screenName', 20, ''),
      691: ('threeD', 1, '0'),
      692: ('adjustReserved', 14, null),
    };
    for (final entry in expected.entries) {
      final f = d.fieldAt(entry.key)!;
      final (key, length, value) = entry.value;
      expect([f.offset, f.key, f.length], [entry.key, key, length]);
      if (value != null) expect(f.value, value);
      for (final locale in ['zh', 'en', 'ko']) {
        final strings = Strings(locale);
        expect(strings.t(key), isNot(key));
        expect(strings.explain(key), isNot(strings.explain('default')));
      }
    }
    expect(d.leaves.where((f) => f.key == 'unknown'), isEmpty);
  });
  test('nonzero reserved bytes, DVI coordinates and UTF-16LE names remain inspectable', () {
    final b = sample(), data = ByteData.sublistView(b);
    b[16] = 7;
    b[58] = 2;
    b[59] = 3;
    b[64] = 5;
    data.setUint16(192, 1234, Endian.little);
    data.setUint16(194, 789, Endian.little);
    for (final (i, unit) in '屏체 A'.codeUnits.indexed) {
      data.setUint16(671 + i * 2, unit, Endian.little);
    }
    b[691] = 1;
    int sum(int a, int z) =>
        b.sublist(a, z).fold<int>(0, (x, y) => (x + y) & 65535);
    data.setUint16(56, sum(58, 182), Endian.little);
    data.setUint16(184, sum(186, 533), Endian.little);
    data.setUint16(535, sum(537, 706), Endian.little);
    data.setUint16(4, sum(6, 533), Endian.little);
    final d = ScrParser.inspect(b);
    expect(d.issue, isNull);
    expect(d.fieldAt(58)!.value, '2');
    expect(d.fieldAt(59)!.value, '3');
    expect(d.fieldAt(192)!.value, '1234');
    expect(d.fieldAt(194)!.value, '789');
    expect(d.fieldAt(671)!.value, '屏체 A');
    expect(d.fieldAt(691)!.value, '1');
    expect(d.bytes[64], 5);
    expect(d.fieldAt(64)!.key, 'dviReserved');
  });
  test(
    'actual complex screen sample has 16-byte records and no JSON extension',
    () {
      final d = ScrParser.inspect(File('test/fixtures/complex.scr').readAsBytesSync());
      expect(d.issue, isNull);
      expect(d.screens.single.standard, isFalse);
      expect(d.screens.single.cards.length, 18);
      expect([d.screens.single.width, d.screens.single.height], [768, 768]);
      expect(
        d.screens.single.routes.single.map((c) => c.index),
        List.generate(18, (i) => i + 1),
      );
      expect(d.screens.single.routes.single.every((c) => c.port == 2), isTrue);
      expect(d.fieldAt(321)!.value, '18');
      expect(d.cardFields[325]!.length, 16);
      expect(d.fieldAt(333)!.key, 'xInPort');
      expect(d.fieldAt(335)!.key, 'yInPort');
      expect(
        d.sections[2].children.where((f) => f.key == 'extension'),
        isEmpty,
      );
      expect(d.leaves.where((f) => f.key == 'unknown'), isEmpty);
      var end = 0;
      for (final leaf in d.leaves) {
        expect(leaf.offset, end);
        end = leaf.end;
      }
      expect(end, 786);
    },
  );
  test('synthetic SSPE v1002 decodes sender and port modulation records', () {
    final source = sample(), start = source.length;
    final b = Uint8List(start + 256 + 3 * 128)..setAll(0, source);
    final data = ByteData.sublistView(b);
    b.setAll(start, 'SSPE'.codeUnits);
    data.setUint16(start + 4, 1002, Endian.little);
    data.setUint16(start + 8, 3 * 128, Endian.little);
    b[start + 10] = 1;
    b[start + 256] = 2;
    b[start + 384] = 1;
    b[start + 512] = 2;
    int sum(int a, int z) =>
        b.sublist(a, z).fold<int>(0, (x, y) => (x + y) & 65535);
    data.setUint16(start + 6, sum(start + 8, b.length), Endian.little);
    final d = ScrParser.inspect(b);
    expect(d.issue, isNull);
    expect(d.fieldAt(start + 4)!.value, '1002');
    expect(d.fieldAt(start + 10)!.value, '1');
    expect(d.fieldAt(start + 256)!.key, 'sspePortCount');
    expect(d.fieldAt(start + 384)!.value, '1');
    expect(d.fieldAt(start + 512)!.value, '2');
    expect(d.leaves.where((f) => f.key == 'unknown'), isEmpty);
    // Inconsistent port count must not read beyond the payload.
    b[start + 256] = 250;
    data.setUint16(start + 6, sum(start + 8, b.length), Endian.little);
    final incomplete = ScrParser.inspect(b);
    expect(incomplete.issue, isNull);
    expect(incomplete.fieldAt(start + 256)!.key, 'unknown');
  });
  test('10000-card synthetic screen respects byte ranges and lookup', () {
    final source = sample();
    const count = 10000,
        blockLength = 10 + 17 * count,
        screenStart = 182,
        blockStart = screenStart + 137,
        extensionOffset = 137 + blockLength,
        screenLength = extensionOffset + 2;
    final b = Uint8List(screenStart + screenLength),
        p = ByteData.sublistView(b);
    b.setRange(0, screenStart + 133, source);
    p.setUint32(10, screenLength, Endian.little);
    p.setUint16(14, 0, Endian.little);
    b[screenStart + 132] = 1;
    p.setUint32(screenStart + 28, extensionOffset, Endian.little);
    p.setUint32(screenStart + 133, blockLength, Endian.little);
    b[blockStart] = 1;
    p.setUint16(blockStart + 6, 100, Endian.little);
    p.setUint16(blockStart + 8, 100, Endian.little);
    for (var i = 0; i < count; i++) {
      final q = blockStart + 10 + i * 17, col = i % 100, row = i ~/ 100;
      p.setUint16(q + 2, i, Endian.little);
      p.setUint16(q + 4, col * 128, Endian.little);
      p.setUint16(q + 6, row * 128, Endian.little);
      p.setUint16(q + 8, col, Endian.little);
      p.setUint16(q + 10, row, Endian.little);
      p.setUint16(q + 12, 128, Endian.little);
      p.setUint16(q + 14, 128, Endian.little);
      b[q + 16] = 255;
    }
    int sum(int a, int z) {
      var s = 0;
      for (var i = a; i < z; i++) {
        s = (s + b[i]) & 0xffff;
      }
      return s;
    }

    p.setUint16(screenStart + 2, sum(screenStart + 4, b.length), Endian.little);
    p.setUint16(4, sum(6, b.length), Endian.little);
    final clock = Stopwatch()..start();
    final d = ScrParser.inspect(b);
    clock.stop();
    expect(d.issue, isNull);
    expect(d.screens.single.cards.length, count);
    expect(d.screens.single.width, 12800);
    expect(d.screens.single.height, 12800);
    expect(d.fieldAt(blockStart + 10 + 17 * 9999 + 14)!.key, 'height');
    expect(d.leaves.last.end, b.length);
    // Timing is observational; no platform-dependent threshold is imposed.
    // ignore: avoid_print
    print('Synthetic 10,000-card parse: ${clock.elapsedMilliseconds} ms');
  });
}
