import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'explorer.dart';
import 'scr_parser.dart';
import 'strings.dart';

Color lineColor(BuildContext c) => Theme.of(c).colorScheme.outlineVariant;
Color accent(BuildContext c) => Theme.of(c).colorScheme.primary;
Color muted(BuildContext c) => Theme.of(c).colorScheme.onSurfaceVariant;
Color tinted(BuildContext c) => accent(c).withValues(alpha: .13);
const mono = TextStyle(
  fontFamily: 'monospace',
  fontSize: 12,
  fontFeatures: [FontFeature.tabularFigures()],
);

class Panel extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;
  final List<Widget> actions;
  const Panel({
    super.key,
    required this.title,
    required this.icon,
    required this.child,
    this.actions = const [],
  });
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      border: Border.all(color: lineColor(context)),
      borderRadius: BorderRadius.circular(13),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        SizedBox(
          height: 49,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Icon(icon, size: 17, color: muted(context)),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ...actions,
              ],
            ),
          ),
        ),
        Divider(height: 1, color: lineColor(context)),
        Expanded(child: child),
      ],
    ),
  );
}

class ToolIcon extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  const ToolIcon(this.icon, this.label, this.onPressed, {super.key});
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    onPressed: onPressed,
    icon: Icon(icon, size: 18),
    visualDensity: VisualDensity.compact,
    constraints: const BoxConstraints(minWidth: 37, minHeight: 37),
  );
}

class HexPane extends StatefulWidget {
  final Explorer explorer;
  const HexPane({super.key, required this.explorer});
  @override
  State<HexPane> createState() => _HexPaneState();
}

class _HexPaneState extends State<HexPane> {
  final ScrollController scroll = ScrollController();
  int columns = 16;
  static const rowHeight = 29.0;
  Explorer get explorer => widget.explorer;
  @override
  void initState() {
    super.initState();
    explorer.selection.addListener(_selection);
  }

  @override
  void didUpdateWidget(covariant HexPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.explorer != explorer) {
      oldWidget.explorer.selection.removeListener(_selection);
      explorer.selection.addListener(_selection);
      if (scroll.hasClients) scroll.jumpTo(0);
    }
  }

  @override
  void dispose() {
    explorer.selection.removeListener(_selection);
    scroll.dispose();
    super.dispose();
  }

  void _selection() {
    final sel = explorer.selection.value;
    if (sel == null || sel.origin == SelectionOrigin.hex) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          explorer.selection.value != sel ||
          !scroll.hasClients ||
          !scroll.position.hasContentDimensions)
        return;
      final target = sel.byte ~/ columns * rowHeight;
      final pos = scroll.position;
      if (target < pos.pixels ||
          target + rowHeight > pos.pixels + pos.viewportDimension) {
        scroll.jumpTo(
          (target - pos.viewportDimension * .28).clamp(
            0.0,
            pos.maxScrollExtent,
          ),
        );
      }
    });
  }

  Future<void> _jump() async {
    final l = Strings.of(context);
    final text = await showDialog<String>(
      context: context,
      builder: (context) => _OffsetDialog(
        initial: hexOffset(explorer.selection.value?.byte ?? 0),
      ),
    );
    if (!mounted || text == null) return;
    final n = int.tryParse(
      text.trim().replaceFirst(RegExp(r'^0x', caseSensitive: false), ''),
      radix: 16,
    );
    if (n == null || n < 0 || n >= explorer.document.bytes.length) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.t('badOffset'))));
      return;
    }
    explorer.selectByte(n, SelectionOrigin.jump);
  }

  @override
  Widget build(BuildContext context) {
    final l = Strings.of(context), doc = explorer.document;
    return Panel(
      title: l.t('hex'),
      icon: Icons.data_object_rounded,
      actions: [ToolIcon(Icons.my_location_outlined, l.t('jump'), _jump)],
      child: LayoutBuilder(
        builder: (context, bounds) {
          final nextCols = bounds.maxWidth >= 530 ? 16 : 8;
          if (nextCols != columns) {
            columns = nextCols;
            WidgetsBinding.instance.addPostFrameCallback((_) => _selection());
          }
          final rows = (doc.bytes.length + columns - 1) ~/ columns;
          return Column(
            children: [
              Container(
                height: 34,
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                padding: const EdgeInsets.only(left: 12, right: 12),
                child: Row(
                  children: [
                    Text(
                      l.t('offset'),
                      style: mono.copyWith(color: muted(context)),
                    ),
                    const Spacer(),
                    Text(
                      'HEX   ·   ${l.t('ascii')}',
                      style: mono.copyWith(color: muted(context)),
                    ),
                    const SizedBox(width: 28),
                  ],
                ),
              ),
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: Scrollbar(
                        controller: scroll,
                        thumbVisibility: true,
                        child: ListView.builder(
                          controller: scroll,
                          itemExtent: rowHeight,
                          itemCount: rows,
                          itemBuilder: (context, i) => _HexRow(
                            explorer: explorer,
                            start: i * columns,
                            columns: columns,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 32,
                      child: LayoutBuilder(
                        builder: (context, b) {
                          return GestureDetector(
                            onTapDown: (e) => _miniJump(
                              e.localPosition.dy,
                              b.maxHeight,
                              rows,
                            ),
                            onVerticalDragUpdate: (e) => _miniJump(
                              e.localPosition.dy,
                              b.maxHeight,
                              rows,
                            ),
                            onVerticalDragStart: (e) => _miniJump(
                              e.localPosition.dy,
                              b.maxHeight,
                              rows,
                            ),
                            child: MouseRegion(
                              cursor: SystemMouseCursors.click,
                              child: AnimatedBuilder(
                                animation: Listenable.merge([
                                  scroll,
                                  explorer.selection,
                                ]),
                                builder: (context, _) => CustomPaint(
                                  size: Size(32, b.maxHeight),
                                  painter: _MiniPainter(
                                    doc,
                                    explorer.selection.value,
                                    scroll.hasClients &&
                                            scroll.position.hasPixels
                                        ? scroll.offset
                                        : 0,
                                    scroll.hasClients &&
                                            scroll.position.hasViewportDimension
                                        ? scroll.position.viewportDimension
                                        : b.maxHeight,
                                    rows * rowHeight,
                                    accent(context),
                                    lineColor(context),
                                    Theme.of(context).brightness,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              ValueListenableBuilder(
                valueListenable: explorer.selection,
                builder: (context, sel, _) => Container(
                  height: 34,
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: lineColor(context))),
                  ),
                  child: Text(
                    sel == null
                        ? '${doc.bytes.length} ${l.t('bytes')}'
                        : '${hexOffset(sel.byte)}  ·  ${l.t(sel.field.key)}  ·  ${sel.field.length} ${l.t('bytes')}',
                    style: mono,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _miniJump(double y, double h, int rows) {
    if (scroll.hasClients && h > 0) {
      scroll.jumpTo(
        ((y / h) * rows * rowHeight - scroll.position.viewportDimension / 2)
            .clamp(0.0, scroll.position.maxScrollExtent),
      );
    }
  }
}

class _HexRow extends StatelessWidget {
  final Explorer explorer;
  final int start, columns;
  const _HexRow({
    required this.explorer,
    required this.start,
    required this.columns,
  });
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, b) {
      final width = b.maxWidth, offsetWidth = 78.0;
      final asciiWidth = (columns * 8.0 + 8).clamp(60.0, 144.0);
      final byteWidth = ((width - offsetWidth - asciiWidth - 12) / columns)
          .clamp(14.0, 30.0);
      final asciiStart = offsetWidth + columns * byteWidth + 8;
      int? at(Offset point) {
        final x = point.dx;
        final i = x >= offsetWidth && x < offsetWidth + columns * byteWidth
            ? (x - offsetWidth) ~/ byteWidth
            : x >= asciiStart && x < asciiStart + columns * 8
            ? (x - asciiStart) ~/ 8
            : -1;
        return i >= 0 && start + i < explorer.document.bytes.length
            ? start + i
            : null;
      }

      void select(Offset p) {
        final n = at(p);
        if (n != null) explorer.selectByte(n, SelectionOrigin.hex);
      }

      return MouseRegion(
        cursor: SystemMouseCursors.click,
        onHover: (e) => select(e.localPosition),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (e) => select(e.localPosition),
          child: ValueListenableBuilder(
            valueListenable: explorer.selection,
            builder: (context, sel, _) => CustomPaint(
              size: Size(width, 29),
              painter: _HexPainter(
                explorer.document.bytes,
                start,
                columns,
                byteWidth,
                offsetWidth,
                asciiStart,
                sel,
                Theme.of(context).colorScheme,
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _HexPainter extends CustomPainter {
  final List<int> bytes;
  final int start, columns;
  final double bw, ow, aw;
  final FieldSelection? sel;
  final ColorScheme colors;
  _HexPainter(
    this.bytes,
    this.start,
    this.columns,
    this.bw,
    this.ow,
    this.aw,
    this.sel,
    this.colors,
  );
  void text(
    Canvas c,
    String text,
    Offset p,
    Color color, {
    double size = 12.0,
    bool bold = false,
  }) {
    final t = TextPainter(
      text: TextSpan(
        text: text,
        style: mono.copyWith(
          color: color,
          fontSize: size,
          fontWeight: bold ? FontWeight.w600 : null,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    t.paint(c, p);
  }

  @override
  void paint(Canvas c, Size size) {
    if (start ~/ columns % 2 == 1) {
      c.drawRect(
        Offset.zero & size,
        Paint()..color = colors.surfaceContainerLow.withValues(alpha: .55),
      );
    }
    text(
      c,
      start.toRadixString(16).toUpperCase().padLeft(8, '0'),
      const Offset(8, 7),
      colors.onSurfaceVariant,
      size: 11.5,
    );
    for (var i = 0; i < columns && start + i < bytes.length; i++) {
      final n = start + i,
          b = bytes[n],
          x = ow + i * bw,
          selected = sel?.field.contains(n) ?? false,
          active = sel?.byte == n;
      if (selected) {
        final fill = colors.primary.withValues(alpha: active ? .31 : .13);
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x + 1, 2, bw - 2, 25),
            const Radius.circular(4),
          ),
          Paint()..color = fill,
        );
        c.drawRect(Rect.fromLTWH(aw + i * 8, 3, 8, 23), Paint()..color = fill);
      }
      text(
        c,
        b.toRadixString(16).toUpperCase().padLeft(2, '0'),
        Offset(x + math.max(0, (bw - 14) / 2), 7),
        active ? colors.primary : colors.onSurface,
        size: 11.5,
        bold: active,
      );
      text(
        c,
        b >= 32 && b <= 126 ? String.fromCharCode(b) : '·',
        Offset(aw + i * 8, 7),
        active ? colors.primary : colors.onSurfaceVariant,
        size: 11.5,
        bold: active,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HexPainter old) {
    if (old.colors != colors ||
        old.bytes != bytes ||
        old.bw != bw ||
        old.start != start ||
        old.columns != columns ||
        old.aw != aw)
      return true;
    final end = start + columns;
    bool intersects(FieldSelection? value) =>
        value != null && value.field.offset < end && value.field.end > start;
    bool activeInRow(FieldSelection? value) =>
        value != null && value.byte >= start && value.byte < end;
    // A hover usually affects at most two rows. The rest keep their painted pixels.
    if (old.sel?.field.id != sel?.field.id &&
        (intersects(old.sel) || intersects(sel)))
      return true;
    return old.sel?.byte != sel?.byte &&
        (activeInRow(old.sel) || activeInRow(sel));
  }
}

class _OffsetDialog extends StatefulWidget {
  final String initial;
  const _OffsetDialog({required this.initial});
  @override
  State<_OffsetDialog> createState() => _OffsetDialogState();
}

class _OffsetDialogState extends State<_OffsetDialog> {
  late final TextEditingController controller =
      TextEditingController(text: widget.initial)
        ..selection = TextSelection(
          baseOffset: 0,
          extentOffset: widget.initial.length,
        );
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = Strings.of(context);
    return AlertDialog(
      title: Text(l.t('jump')),
      content: TextField(
        controller: controller,
        autofocus: true,
        style: mono,
        enableSuggestions: false,
        autocorrect: false,
        keyboardType: TextInputType.visiblePassword,
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9A-Fa-fxX]')),
        ],
        onSubmitted: (s) => Navigator.pop(context, s),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.t('cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, controller.text),
          child: Text(l.t('go')),
        ),
      ],
    );
  }
}

class _MiniPainter extends CustomPainter {
  final ScrDocument doc;
  final FieldSelection? sel;
  final double scroll, viewport, total;
  final Color primary, border;
  final Brightness brightness;
  _MiniPainter(
    this.doc,
    this.sel,
    this.scroll,
    this.viewport,
    this.total,
    this.primary,
    this.border,
    this.brightness,
  );
  @override
  void paint(Canvas c, Size size) {
    final n = math.max(doc.bytes.length, 1), h = size.height;
    final palette = brightness == Brightness.dark
        ? [
            const Color(0xff7c838f),
            const Color(0xff8b9d9c),
            const Color(0xff829db8),
            const Color(0xffa293a2),
          ]
        : [
            const Color(0xffc1c6cf),
            const Color(0xffb7c9c4),
            const Color(0xffa5b8cc),
            const Color(0xffc8bdcc),
          ];
    for (var i = 0; i < doc.sections.length; i++) {
      final f = doc.sections[i];
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            5,
            f.offset / n * h,
            22,
            math.max(2, f.length / n * h - 1),
          ),
          const Radius.circular(2),
        ),
        Paint()..color = palette[i % palette.length],
      );
    }
    if (sel != null) {
      final f = sel!.field;
      c.drawRect(
        Rect.fromLTWH(3, f.offset / n * h, 26, math.max(3, f.length / n * h)),
        Paint()..color = primary.withValues(alpha: .8),
      );
    }
    if (total > 0) {
      final top = (scroll / total * h).clamp(0.0, h),
          height = math.min(
            h,
            math.max(15.0, math.min(h - top, viewport / total * h)),
          );
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(2, math.min(top, h - height), 28, height),
        const Radius.circular(3),
      );
      c.drawRRect(r, Paint()..color = primary.withValues(alpha: .12));
      c.drawRRect(
        r,
        Paint()
          ..color = primary
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MiniPainter old) =>
      old.scroll != scroll ||
      old.viewport != viewport ||
      old.sel != sel ||
      old.doc != doc ||
      old.primary != primary ||
      old.brightness != brightness;
}

class ProtocolPane extends StatefulWidget {
  final Explorer explorer;
  const ProtocolPane({super.key, required this.explorer});
  @override
  State<ProtocolPane> createState() => _ProtocolPaneState();
}

class _ProtocolPaneState extends State<ProtocolPane> {
  final expanded = <String>{};
  final scroll = ScrollController();
  final List<(ScrField, int)> visible = [];
  final positions = <String, int>{};
  static const height = 43.0;
  Explorer get ex => widget.explorer;
  @override
  void initState() {
    super.initState();
    _reset();
    ex.selection.addListener(_onSelection);
  }

  void _reset() {
    expanded.clear();
    for (final field in ex.document.sections) {
      expanded.add(field.id);
    }
    _flatten();
  }

  void _flatten() {
    visible.clear();
    positions.clear();
    void walk(ScrField f, int depth) {
      positions[f.id] = visible.length;
      visible.add((f, depth));
      if (expanded.contains(f.id)) {
        for (final child in f.children) {
          walk(child, depth + 1);
        }
      }
    }

    for (final f in ex.document.sections) {
      walk(f, 0);
    }
  }

  void _onSelection() {
    final selection = ex.selection.value;
    if (selection == null) return;
    var changed = false;
    for (final id in ex.document.ancestors(selection.field)) {
      changed = expanded.add(id) || changed;
    }
    if (changed) {
      setState(_flatten);
    }
    if (selection.origin != SelectionOrigin.tree) {
      _reveal(selection, retry: changed);
    }
  }

  void _reveal(FieldSelection selection, {required bool retry}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || ex.selection.value != selection || !scroll.hasClients)
        return;
      final index = positions[selection.field.id];
      if (index == null) return;
      final pos = scroll.position;
      if (!pos.hasContentDimensions) {
        if (retry) _reveal(selection, retry: false);
        return;
      }
      final p = index * height;
      if (p < pos.pixels || p + height > pos.pixels + pos.viewportDimension) {
        scroll.jumpTo((p - height * 2).clamp(0.0, pos.maxScrollExtent));
        // Expanding ancestors can change the sliver extent after this layout.
        // One subsequent frame ensures the selected row is actually visible.
        if (retry) _reveal(selection, retry: false);
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void didUpdateWidget(covariant ProtocolPane old) {
    super.didUpdateWidget(old);
    if (old.explorer != ex) {
      old.explorer.selection.removeListener(_onSelection);
      _reset();
      ex.selection.addListener(_onSelection);
    }
  }

  @override
  void dispose() {
    ex.selection.removeListener(_onSelection);
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = Strings.of(context);
    return Panel(
      title: l.t('protocol'),
      icon: Icons.account_tree_outlined,
      actions: [
        ToolIcon(
          Icons.unfold_less,
          l.t('collapse'),
          () => setState(() {
            expanded.clear();
            _flatten();
          }),
        ),
      ],
      child: Scrollbar(
        controller: scroll,
        child: ListView.builder(
          controller: scroll,
          itemExtent: height,
          itemCount: visible.length,
          itemBuilder: (c, i) {
            final (f, depth) = visible[i];
            return ValueListenableBuilder(
              valueListenable: ex.selection,
              builder: (context, sel, _) => InkWell(
                onTap: () {
                  if (f.children.isNotEmpty && !expanded.contains(f.id)) {
                    setState(() {
                      expanded.add(f.id);
                      _flatten();
                    });
                  }
                  ex.select(f, SelectionOrigin.tree);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 100),
                  color: sel?.field.id == f.id
                      ? tinted(context)
                      : Colors.transparent,
                  padding: EdgeInsets.only(left: 6 + depth * 12.0, right: 8),
                  child: Row(
                    children: [
                      if (f.children.isNotEmpty)
                        SizedBox(
                          width: 24,
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              expanded.contains(f.id)
                                  ? Icons.keyboard_arrow_down
                                  : Icons.keyboard_arrow_right,
                              size: 16,
                            ),
                            onPressed: () => setState(() {
                              if (!expanded.remove(f.id)) expanded.add(f.id);
                              _flatten();
                            }),
                          ),
                        )
                      else
                        const SizedBox(width: 24),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${l.t(f.key)}${f.key == 'card' || f.key == 'screen' ? '  ${f.value}' : ''}',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: f.children.isNotEmpty
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                            ),
                            Text(
                              '${hexOffset(f.offset)}  ·  ${f.length} B${f.children.isEmpty && f.value.isNotEmpty ? '  ·  ${f.value}' : ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: mono.copyWith(
                                fontSize: 10.5,
                                color: muted(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (sel?.field.id == f.id)
                        Icon(Icons.circle, size: 7, color: accent(context)),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class Inspector extends StatelessWidget {
  final Explorer explorer;
  const Inspector({super.key, required this.explorer});
  @override
  Widget build(BuildContext context) {
    final l = Strings.of(context);
    return ValueListenableBuilder(
      valueListenable: explorer.selection,
      builder: (context, sel, _) {
        if (sel == null) {
          return Padding(
            padding: const EdgeInsets.all(14),
            child: Text(
              l.t('selectHint'),
              style: TextStyle(color: muted(context), fontSize: 13),
            ),
          );
        }
        final f = sel.field, bytes = explorer.document.bytes;
        final raw = bytes
            .sublist(f.offset, math.min(f.end, f.offset + 64))
            .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
            .join(' ');
        final card = f.cardOffset == null
            ? null
            : explorer.document.cards[f.cardOffset];
        return SingleChildScrollView(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l.t(f.key),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 17,
                      ),
                    ),
                  ),
                  Text(
                    '${hexOffset(f.offset)} · ${f.length} B',
                    style: mono.copyWith(color: accent(context)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                l.explain(f.key),
                style: TextStyle(
                  color: muted(context),
                  fontSize: 12.5,
                  height: 1.5,
                ),
              ),
              if (f.value.isNotEmpty) ...[
                const SizedBox(height: 9),
                Text(
                  '${l.t('value')}  ${f.value}',
                  maxLines: 5,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
              if (card != null) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    _badge(
                      context,
                      card.connected ? card.mapping : l.t('disconnected'),
                    ),
                    _badge(context, '${card.width} × ${card.height} px'),
                    _badge(context, 'X ${card.x}, Y ${card.y}'),
                    _badge(
                      context,
                      card.standard
                          ? '${l.t('layout')} ${card.row + 1}, ${card.column + 1}'
                          : '${l.t('xInPort')} ${card.column}, ${l.t('yInPort')} ${card.row}',
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l.t('rawValue'),
                      style: TextStyle(color: muted(context), fontSize: 12),
                    ),
                  ),
                  ToolIcon(
                    Icons.copy_rounded,
                    l.t('copy'),
                    () => _copy(context, f, bytes),
                  ),
                ],
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SelectableText(
                  raw + (f.length > 64 ? ' …' : ''),
                  style: mono,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _badge(BuildContext c, String t) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(
      color: tinted(c),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(t, style: const TextStyle(fontSize: 11.5)),
  );
  void _copy(BuildContext context, ScrField f, List<int> bytes) {
    final l = Strings.of(context);
    final raw = bytes
        .sublist(f.offset, math.min(f.end, f.offset + 65536))
        .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
        .join(' ');
    Clipboard.setData(ClipboardData(text: raw));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          f.length > 65536 ? '${l.t('copied')} (64 KiB)' : l.t('copied'),
        ),
      ),
    );
  }
}
