import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

/// A byte range with an optional decoded value. The parser is independent of Flutter.
/// Every byte belongs to a leaf, including reserved/unknown bytes.
class ScrField {
  final String key;
  final int offset, length;
  final String value;
  final List<ScrField> children;
  final int? screen, cardOffset;
  const ScrField(
    this.key,
    this.offset,
    this.length, {
    this.value = '',
    this.children = const [],
    this.screen,
    this.cardOffset,
  });
  int get end => offset + length;
  String get id => '$key@$offset';
  bool contains(int byte) => byte >= offset && byte < end;
}

class ScrCard {
  final bool standard;
  final int screen,
      offset,
      sender,
      port,
      index,
      x,
      y,
      column,
      row,
      width,
      height,
      dvi;
  const ScrCard({
    this.standard = true,
    required this.screen,
    required this.offset,
    required this.sender,
    required this.port,
    required this.index,
    required this.x,
    required this.y,
    required this.column,
    required this.row,
    required this.width,
    required this.height,
    required this.dvi,
  });
  bool get hasGeometry => width > 0 && height > 0;
  bool get connected =>
      sender < 255 && port < 255 && index < 65535 && hasGeometry;
  String get mapping => 'S${sender + 1} P${port + 1} #${index + 1}';
  String get portName => 'S${sender + 1} P${port + 1}';
}

class ScrScreen {
  final int number, offset, length, columns, rows, x, y;
  final bool standard;
  final List<ScrCard> cards;
  final int minX, minY, width, height;
  final List<List<ScrCard>> routes;
  ScrScreen(
    this.number,
    this.offset,
    this.length,
    this.columns,
    this.rows,
    this.x,
    this.y,
    this.cards, {
    this.standard = true,
  }) : minX = _min(cards, (c) => c.x),
       minY = _min(cards, (c) => c.y),
       width = _max(cards, (c) => c.x + c.width) - _min(cards, (c) => c.x),
       height = _max(cards, (c) => c.y + c.height) - _min(cards, (c) => c.y),
       routes = _routes(cards);
  int get connectedCount => cards.where((c) => c.connected).length;
  static int _min(List<ScrCard> cards, int Function(ScrCard) f) =>
      cards
          .where((c) => c.hasGeometry)
          .map(f)
          .fold<int?>(null, (a, b) => a == null ? b : math.min(a, b)) ??
      0;
  static int _max(List<ScrCard> cards, int Function(ScrCard) f) =>
      cards.where((c) => c.hasGeometry).map(f).fold(0, math.max);
  static List<List<ScrCard>> _routes(List<ScrCard> cards) {
    final groups = <(int, int), List<ScrCard>>{};
    for (final card in cards.where((c) => c.connected)) {
      groups.putIfAbsent((card.sender, card.port), () => []).add(card);
    }
    final keys = groups.keys.toList()
      ..sort(
        (a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2),
      );
    return [
      for (final key in keys)
        groups[key]!..sort((a, b) => a.index.compareTo(b.index)),
    ];
  }
}

class ScrIssue implements Exception {
  final String code, detail;
  final int offset;
  const ScrIssue(this.code, this.offset, [this.detail = '']);
  @override
  String toString() => '$code @ ${hexOffset(offset)} $detail';
}

String hexOffset(int number) =>
    '0x${number.toRadixString(16).toUpperCase().padLeft(4, '0')}';

class ScrDocument {
  final Uint8List bytes;
  final int? version;
  final List<ScrScreen> screens;
  final List<ScrField> sections;
  final ScrIssue? issue;
  final List<ScrField> leaves = [];
  final Map<String, ScrField> byId = {};
  final Map<String, String> parents = {};
  final Map<int, ScrField> cardFields = {};
  final Map<int, ScrCard> cards = {};
  final List<ScrField> lessons = [];
  ScrDocument(
    this.bytes,
    this.version,
    this.screens,
    this.sections, {
    this.issue,
  }) {
    for (final screen in screens) {
      for (final card in screen.cards) {
        cards[card.offset] = card;
      }
    }
    void visit(ScrField field, String? parent) {
      byId[field.id] = field;
      if (parent != null) parents[field.id] = parent;
      if (field.key == 'card') cardFields[field.offset] = field;
      if (field.children.isEmpty) {
        if (field.length > 0) leaves.add(field);
      }
      for (final child in field.children) {
        visit(child, field.id);
      }
    }

    for (final section in sections) {
      visit(section, null);
    }
    leaves.sort((a, b) => a.offset.compareTo(b.offset));
    lessons.addAll(
      sections.expand((section) {
        if (section.key != 'screenData') return [section];
        return [
          section,
          ...section.children
              .where((f) => f.key == 'screen')
              .expand((f) => [f, ...f.children.where((c) => c.key == 'card')]),
          ...section.children.where((f) => f.key == 'extension'),
        ];
      }),
    );
  }

  /// O(log n) lookup for mouse hover in a virtualized hexadecimal view.
  ScrField? fieldAt(int offset) {
    var lo = 0, hi = leaves.length - 1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1, f = leaves[mid];
      if (offset < f.offset) {
        hi = mid - 1;
      } else if (offset >= f.end) {
        lo = mid + 1;
      } else {
        return f;
      }
    }
    return null;
  }

  Iterable<String> ancestors(ScrField field) sync* {
    var current = parents[field.id];
    while (current != null) {
      yield current;
      current = parents[current];
    }
  }
}

class ScrParser {
  static const maxBytes = 32 * 1024 * 1024, maxCards = 10000, header = 54;
  static ScrDocument inspect(Uint8List bytes) {
    try {
      return _Parser(bytes).parse();
    } on ScrIssue catch (issue) {
      return ScrDocument(bytes, null, [], [
        ScrField('raw', 0, bytes.length),
      ], issue: issue);
    }
  }
}

class _Parser {
  final Uint8List bytes;
  final ByteData data;
  _Parser(this.bytes) : data = ByteData.sublistView(bytes);
  int u8(int p) => bytes[p];
  int u16(int p) => data.getUint16(p, Endian.little);
  int u32(int p) => data.getUint32(p, Endian.little);
  void require(bool ok, int p, [String code = 'invalid', String detail = '']) {
    if (!ok) throw ScrIssue(code, p, detail);
  }

  bool magic(int p, String signature) =>
      p + signature.length <= bytes.length &&
      ascii.decode(
            bytes.sublist(p, p + signature.length),
            allowInvalid: true,
          ) ==
          signature;
  void checksum(int p, int start, int end) {
    var sum = 0;
    for (var i = start; i < end; i++) {
      sum = (sum + bytes[i]) & 0xffff;
    }
    require(
      sum == u16(p),
      p,
      'checksumError',
      '${hexOffset(u16(p))} ≠ ${hexOffset(sum)}',
    );
  }

  ScrField field(
    String key,
    int p,
    int n, {
    String? value,
    int? screen,
    int? card,
  }) => ScrField(
    key,
    p,
    n,
    value:
        value ??
        switch (n) {
          1 => '${u8(p)}',
          2 => '${u16(p)}',
          4 => '${u32(p)}',
          _ => '',
        },
    screen: screen,
    cardOffset: card,
  );
  ScrField raw(int p, int n, {int? screen}) =>
      ScrField('unknown', p, n, screen: screen);
  ScrField sumField(int p) => field('checksum', p, 2, value: hexOffset(u16(p)));
  ScrField group(
    String key,
    int p,
    int n,
    List<ScrField> children, {
    String value = '',
    int? screen,
    int? card,
  }) => ScrField(
    key,
    p,
    n,
    children: children.where((f) => f.length > 0).toList(),
    value: value,
    screen: screen,
    cardOffset: card,
  );

  ScrField adjustmentRecord(int p, int screen) {
    final nameUnits = [for (var i = 0; i < 20; i += 2) u16(p + 5 + i)];
    while (nameUnits.isNotEmpty && nameUnits.last == 0) {
      nameUnits.removeLast();
    }
    return group(
      'adjustRecord',
      p,
      40,
      [
        field('zoomX', p, 1, screen: screen),
        field('scaleX', p + 1, 1, screen: screen),
        field('zoomY', p + 2, 1, screen: screen),
        field('scaleY', p + 3, 1, screen: screen),
        field(
          'virtualMap',
          p + 4,
          1,
          screen: screen,
          value:
              '0x${u8(p + 4).toRadixString(16).toUpperCase().padLeft(2, '0')}',
        ),
        ScrField(
          'screenName',
          p + 5,
          20,
          screen: screen,
          value: String.fromCharCodes(nameUnits),
        ),
        field('threeD', p + 25, 1, screen: screen),
        ScrField('adjustReserved', p + 26, 14, screen: screen),
      ],
      screen: screen,
      value: '$screen',
    );
  }

  List<ScrField> modulationFields(int start, int count) {
    final fields = <ScrField>[];
    var pos = start;
    for (var i = 0; i < count && pos < bytes.length; i++) {
      final ports = u8(pos), length = 128 * (ports + 1);
      // The vendor writer may allocate inconsistent lengths for heterogeneous
      // sender port counts. Preserve incomplete data without inventing fields.
      if (pos + length > bytes.length) break;
      fields.add(
        group('sspeSender', pos, length, [
          field('sspePortCount', pos, 1),
          ScrField('sspeReserved', pos + 1, 127),
          for (var j = 0; j < ports; j++)
            group('sspePort', pos + 128 * (j + 1), 128, [
              field('sspeMode', pos + 128 * (j + 1), 1),
              ScrField('sspeReserved', pos + 128 * (j + 1) + 1, 127),
            ], value: '${j + 1}'),
        ], value: '${i + 1}'),
      );
      pos += length;
    }
    if (pos < bytes.length) fields.add(raw(pos, bytes.length - pos));
    return fields;
  }

  ScrDocument parse() {
    require(
      bytes.length >= ScrParser.header && bytes.length <= ScrParser.maxBytes,
      0,
      'sizeError',
    );
    require(magic(0, 'DSCI'), 0, 'magicError');
    final dviLength = u32(6), screenLength = u32(10), adjustLength = u16(14);
    final start = ScrParser.header + dviLength,
        end = start + screenLength,
        adjustEnd = end + adjustLength;
    require(
      dviLength >= 10 && screenLength >= 137 && adjustEnd <= bytes.length,
      6,
      'lengthError',
    );
    checksum(4, 6, end);
    checksum(56, 58, start);
    checksum(start + 2, start + 4, end);
    if (adjustLength != 0) {
      require(adjustLength >= 133, end, 'lengthError');
      checksum(end + 2, end + 4, adjustEnd);
    }
    if (adjustEnd < bytes.length) {
      require(
        bytes.length - adjustEnd >= 256 &&
            magic(adjustEnd, 'SSPE') &&
            u16(adjustEnd + 8) == bytes.length - adjustEnd - 256,
        adjustEnd,
        'trailingError',
      );
      checksum(adjustEnd + 6, adjustEnd + 8, bytes.length);
    }
    final version = u16(start);
    require(version == 1006, start, 'versionError', '$version');
    final count = u8(start + 132),
        tableEnd = 133 + 4 * count,
        ext = u32(start + 28);
    require(count > 0 && tableEnd <= screenLength, start + 132, 'lengthError');
    if (adjustLength != 0) {
      require(
        u8(end + 132) == count && adjustLength == 133 + count * 40,
        end + 132,
        'lengthError',
      );
    }
    final lengths = [for (int i = 0; i < count; i++) u32(start + 133 + i * 4)];
    final blocksEnd = tableEnd + lengths.fold(0, (a, b) => a + b);
    require(blocksEnd <= screenLength, start + 133, 'lengthError');
    // NovaLCT GetDVIExtends returns null for a pointer at or beyond the
    // section end. The complex-screen fixture has exactly complete blocks and no JSON.
    final hasExtension = ext < screenLength;
    require(
      hasExtension
          ? ext == blocksEnd && ext <= screenLength - 2
          : blocksEnd == screenLength,
      start + 28,
      'lengthError',
    );
    final extLen = hasExtension ? u16(start + ext) : 0;
    if (hasExtension) {
      require(ext + 2 + extLen == screenLength, start + ext, 'lengthError');
    }
    if (extLen > 0) {
      try {
        require(
          jsonDecode(utf8.decode(bytes.sublist(start + ext + 2, end))) is List,
          start + ext,
          'jsonError',
        );
      } on FormatException {
        throw ScrIssue('jsonError', start + ext + 2);
      }
    }
    final headerFields = [
      field('magic', 0, 4, value: 'DSCI'),
      sumField(4),
      field('dviLength', 6, 4),
      field('screenLength', 10, 4),
      field('adjustLength', 14, 2),
      ScrField('headerReserved', 16, 38),
    ];
    final dviFields = [
      field('version', 54, 2),
      sumField(56),
      if (u16(54) == 1001) ...[
        field('dviPortCols', 58, 1),
        field('dviPortRows', 59, 1),
        field('dviWidth', 60, 2),
        field('dviHeight', 62, 2),
        if (dviLength == 128)
          ScrField('dviReserved', 64, 118)
        else
          raw(64, dviLength - 10),
      ] else
        raw(58, dviLength - 4),
    ];
    final screenFields = <ScrField>[
      field('version', start, 2),
      sumField(start + 2),
      ScrField('screenReserved', start + 4, 6),
      group('legacyDviOffsets', start + 10, 16, [
        for (var i = 0; i < 4; i++)
          group('legacyDviOffset', start + 10 + i * 4, 4, [
            field('dviOffsetX', start + 10 + i * 4, 2),
            field('dviOffsetY', start + 12 + i * 4, 2),
          ], value: '${i + 1}'),
      ]),
      ScrField('screenReserved', start + 26, 2),
      field(
        'extensionOffset',
        start + 28,
        4,
        value: hasExtension ? '$ext (${hexOffset(start + ext)})' : '$ext',
      ),
      ScrField('screenReserved', start + 32, 100),
      field('screenCount', start + 132, 1),
      group('lengthTable', start + 133, 4 * count, [
        for (var i = 0; i < count; i++)
          field('blockLength', start + 133 + i * 4, 4, screen: i + 1),
      ]),
    ];
    final screens = <ScrScreen>[];
    var pos = start + tableEnd, totalCards = 0;
    for (var i = 0; i < count; i++) {
      final length = lengths[i], number = i + 1;
      require(
        length >= 6 && pos + length <= start + blocksEnd,
        pos,
        'lengthError',
      );
      final type = u8(pos), standard = type == 1;
      require(standard || type == 2, pos, 'typeError', '$type');
      final recordHeader = standard ? 10 : 6;
      final recordLength = standard ? 17 : 16;
      require(length >= recordHeader, pos, 'lengthError');
      final cols = standard ? u16(pos + 6) : 0;
      final rows = standard ? u16(pos + 8) : 0;
      final num = standard ? cols * rows : u32(pos + 2);
      require(
        num > 0 &&
            (!standard || (cols > 0 && rows > 0)) &&
            length == recordHeader + num * recordLength,
        pos + 2,
        'lengthError',
      );
      totalCards += num;
      require(totalCards <= ScrParser.maxCards, pos + 2, 'cardLimit');
      final cards = <ScrCard>[],
          children = <ScrField>[
            field('screenType', pos, 1, screen: number),
            field('virtualMode', pos + 1, 1, screen: number),
            if (standard) ...[
              field('originX', pos + 2, 2, screen: number),
              field('originY', pos + 4, 2, screen: number),
              field('columns', pos + 6, 2, screen: number),
              field('rows', pos + 8, 2, screen: number),
            ] else
              field('cardCount', pos + 2, 4, screen: number),
          ];
      final slots = <(int, int)>{}, routes = <(int, int, int)>{};
      for (var j = 0; j < num; j++) {
        final p = pos + recordHeader + j * recordLength;
        final card = ScrCard(
          standard: standard,
          screen: number,
          offset: p,
          sender: u8(p),
          port: u8(p + 1),
          index: u16(p + 2),
          x: u16(p + 4),
          y: u16(p + 6),
          column: u16(p + 8),
          row: u16(p + 10),
          width: u16(p + 12),
          height: u16(p + 14),
          dvi: standard ? u8(p + 16) : 255,
        );
        if (card.connected) {
          if (standard) {
            require(
              card.column < cols &&
                  card.row < rows &&
                  slots.add((card.column, card.row)),
              p,
              'duplicateError',
            );
          }
          require(
            routes.add((card.sender, card.port, card.index)),
            p,
            'duplicateError',
          );
        }
        cards.add(card);
        final fields = <ScrField>[];
        for (final (key, delta, size) in <(String, int, int)>[
          ('sender', 0, 1),
          ('port', 1, 1),
          ('connectIndex', 2, 2),
          ('pixelX', 4, 2),
          ('pixelY', 6, 2),
          (standard ? 'column' : 'xInPort', 8, 2),
          (standard ? 'row' : 'yInPort', 10, 2),
          ('width', 12, 2),
          ('height', 14, 2),
          if (standard) ('dviIndex', 16, 1),
        ]) {
          fields.add(field(key, p + delta, size, screen: number, card: p));
        }
        children.add(
          group(
            'card',
            p,
            recordLength,
            fields,
            value: card.connected ? card.mapping : '—',
            screen: number,
            card: p,
          ),
        );
      }
      screens.add(
        ScrScreen(
          number,
          pos,
          length,
          cols,
          rows,
          standard ? u16(pos + 2) : 0,
          standard ? u16(pos + 4) : 0,
          cards,
          standard: standard,
        ),
      );
      screenFields.add(
        group(
          'screen',
          pos,
          length,
          children,
          value: standard ? '$number  ·  $cols × $rows' : '$number  ·  $num',
          screen: number,
        ),
      );
      pos += length;
    }
    if (hasExtension) {
      screenFields.add(
        group('extension', start + ext, 2 + extLen, [
          field('jsonLength', start + ext, 2),
          if (extLen > 0)
            ScrField(
              'json',
              start + ext + 2,
              extLen,
              value: utf8.decode(bytes.sublist(start + ext + 2, end)),
            ),
        ]),
      );
    }
    final sections = <ScrField>[
      group('header', 0, 54, headerFields),
      group('dvi', 54, dviLength, dviFields),
      group('screenData', start, screenLength, screenFields),
    ];
    if (adjustLength > 0) {
      sections.add(
        group('adjustment', end, adjustLength, [
          field('version', end, 2),
          sumField(end + 2),
          if (u16(end) == 1002)
            ScrField('adjustReserved', end + 4, 128)
          else
            raw(end + 4, 128),
          field('screenCount', end + 132, 1),
          for (var i = 0; i < count; i++)
            if (u16(end) == 1002)
              adjustmentRecord(end + 133 + i * 40, i + 1)
            else
              raw(end + 133 + i * 40, 40, screen: i + 1),
        ]),
      );
    }
    if (adjustEnd < bytes.length) {
      sections.add(
        group('sspe', adjustEnd, bytes.length - adjustEnd, [
          field('magic', adjustEnd, 4, value: 'SSPE'),
          field('version', adjustEnd + 4, 2),
          sumField(adjustEnd + 6),
          field('sspeLength', adjustEnd + 8, 2),
          if (u16(adjustEnd + 4) == 1002) ...[
            field('sspeSenderCount', adjustEnd + 10, 1),
            ScrField('sspeReserved', adjustEnd + 11, 245),
            ...modulationFields(adjustEnd + 256, u8(adjustEnd + 10)),
          ] else
            raw(adjustEnd + 10, bytes.length - adjustEnd - 10),
        ]),
      );
    }
    return ScrDocument(bytes, version, screens, sections);
  }
}
