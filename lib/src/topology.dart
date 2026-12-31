import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'explorer.dart';
import 'scr_parser.dart';
import 'strings.dart';
import 'visuals.dart';

class TopologyPane extends StatefulWidget {
  final Explorer explorer;
  const TopologyPane({super.key, required this.explorer});
  @override
  State<TopologyPane> createState() => _TopologyPaneState();
}

class _TopologyPaneState extends State<TopologyPane> {
  final transform = TransformationController();
  bool wiring = true;
  int? lastHover;
  void fit() => transform.value = Matrix4.identity();
  void zoom(double amount) {
    final current = transform.value.getMaxScaleOnAxis(),
        next = (current * amount).clamp(.5, 12.0);
    transform.value = Matrix4.diagonal3Values(next, next, 1);
  }

  @override
  void initState() {
    super.initState();
    widget.explorer.screenIndex.addListener(fit);
  }

  @override
  void didUpdateWidget(covariant TopologyPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.explorer != widget.explorer) {
      oldWidget.explorer.screenIndex.removeListener(fit);
      widget.explorer.screenIndex.addListener(fit);
      fit();
    }
  }

  @override
  void dispose() {
    widget.explorer.screenIndex.removeListener(fit);
    transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = Strings.of(context), ex = widget.explorer, doc = ex.document;
    return Panel(
      title: l.t('topology'),
      icon: Icons.grid_view_rounded,
      actions: [
        ToolIcon(
          wiring ? Icons.route_rounded : Icons.route_outlined,
          l.t('wiring'),
          () => setState(() => wiring = !wiring),
        ),
        ToolIcon(Icons.remove_rounded, l.t('zoomOut'), () => zoom(.8)),
        ToolIcon(Icons.add_rounded, l.t('zoomIn'), () => zoom(1.25)),
        ToolIcon(Icons.fit_screen_outlined, l.t('fit'), fit),
      ],
      child: doc.screens.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  l.t('noGeometry'),
                  style: TextStyle(color: muted(context)),
                ),
              ),
            )
          : ValueListenableBuilder(
              valueListenable: ex.screenIndex,
              builder: (context, index, _) {
                final screen = doc.screens[index];
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<int>(
                                isDense: true,
                                isExpanded: true,
                                value: index,
                                onChanged: (n) {
                                  if (n != null) ex.chooseScreen(n);
                                },
                                items: [
                                  for (var i = 0; i < doc.screens.length; i++)
                                    DropdownMenuItem(
                                      value: i,
                                      child: Text(
                                        '${l.t('screen')} ${i + 1}',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${screen.width} × ${screen.height}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            screen.standard
                                ? '${screen.columns} × ${screen.rows}'
                                : '${screen.cards.length} ${l.t('cards')}',
                            style: TextStyle(
                              color: muted(context),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, b) {
                          if (screen.width <= 0 || screen.height <= 0) {
                            return Center(child: Text(l.t('noGeometry')));
                          }
                          final factor = math.max(
                            .001,
                            math.min(
                              (b.maxWidth - 34) / screen.width,
                              (b.maxHeight - 34) / screen.height,
                            ),
                          );
                          final ox = (b.maxWidth - screen.width * factor) / 2,
                              oy = (b.maxHeight - screen.height * factor) / 2;
                          Rect rectFor(ScrCard c) {
                            final w = c.width * factor, h = c.height * factor;
                            final gap = math.min(6.0, math.min(w, h) * .09);
                            return Rect.fromLTWH(
                              ox + (c.x - screen.minX) * factor + gap,
                              oy + (c.y - screen.minY) * factor + gap,
                              math.max(0, w - gap * 2),
                              math.max(0, h - gap * 2),
                            );
                          }

                          final positions = {
                            for (final card in screen.cards.where(
                              (c) => c.hasGeometry,
                            ))
                              card: rectFor(card),
                          };
                          void inspect(Offset point) {
                            for (final entry in positions.entries) {
                              if (entry.value.contains(point)) {
                                if (lastHover != entry.key.offset) {
                                  lastHover = entry.key.offset;
                                  ex.selectCard(entry.key);
                                }
                                return;
                              }
                            }
                            lastHover = null;
                          }

                          return ClipRect(
                            child: InteractiveViewer(
                              transformationController: transform,
                              minScale: .5,
                              maxScale: 12,
                              boundaryMargin: const EdgeInsets.all(150),
                              child: MouseRegion(
                                cursor: SystemMouseCursors.click,
                                onHover: (e) => inspect(e.localPosition),
                                onExit: (_) => lastHover = null,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTapDown: (e) {
                                    lastHover = null;
                                    inspect(e.localPosition);
                                  },
                                  child: RepaintBoundary(
                                    child: ValueListenableBuilder(
                                      valueListenable: ex.selectedCard,
                                      builder: (context, selected, _) =>
                                          CustomPaint(
                                            size: Size(b.maxWidth, b.maxHeight),
                                            painter: _TopologyPainter(
                                              screen,
                                              positions,
                                              selected,
                                              wiring,
                                              Theme.of(context).colorScheme,
                                            ),
                                          ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 5, 12, 11),
                      child: Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: accent(context),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Text(
                            '${screen.connectedCount} / ${screen.cards.length} ${l.t('connected')}',
                            style: TextStyle(
                              color: muted(context),
                              fontSize: 11.5,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            wiring ? l.t('wiring') : '',
                            style: TextStyle(
                              color: muted(context),
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }
}

class _TopologyPainter extends CustomPainter {
  final ScrScreen screen;
  final Map<ScrCard, Rect> positions;
  final int? selected;
  final bool wiring;
  final ColorScheme colors;
  _TopologyPainter(
    this.screen,
    this.positions,
    this.selected,
    this.wiring,
    this.colors,
  );
  Color get ink => colors.onSurface;
  List<Color> get palette => colors.brightness == Brightness.dark
      ? [
          const Color(0xff8ba9bb),
          const Color(0xffa4b7a6),
          const Color(0xffb1a2c0),
          const Color(0xffbca994),
          const Color(0xffb8a2a9),
        ]
      : [
          const Color(0xff668b9e),
          const Color(0xff799385),
          const Color(0xff9388a1),
          const Color(0xffa9957e),
          const Color(0xffa18892),
        ];
  void label(
    Canvas canvas,
    String value,
    Rect rect,
    Color color,
    double size, {
    bool strong = false,
    double offset = 0,
  }) {
    final p = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(
          fontSize: size,
          color: color,
          fontWeight: strong ? FontWeight.w600 : FontWeight.normal,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: math.max(0, rect.width - 5));
    p.paint(
      canvas,
      Offset(
        rect.center.dx - p.width / 2,
        rect.center.dy - p.height / 2 + offset,
      ),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()..color = colors.outlineVariant.withValues(alpha: .5);
    for (double x = 12; x < size.width; x += 18) {
      for (double y = 12; y < size.height; y += 18) {
        canvas.drawCircle(Offset(x, y), .65, grid);
      }
    }
    final portColors = <String, Color>{};
    for (var i = 0; i < screen.routes.length; i++) {
      final route = screen.routes[i];
      final color = palette[i % palette.length];
      if (route.isNotEmpty) portColors[route.first.portName] = color;
      if (wiring) {
        for (var j = 1; j < route.length; j++) {
          if (route[j].index == route[j - 1].index + 1) {
            final a = positions[route[j - 1]], b = positions[route[j]];
            if (a != null && b != null) {
              drawArrow(
                canvas,
                a,
                b,
                color,
                selected == route[j - 1].offset || selected == route[j].offset,
              );
            }
          }
        }
      }
    }
    for (final entry in positions.entries) {
      final card = entry.key,
          r = entry.value,
          chosen = selected == card.offset,
          port = portColors[card.portName] ?? colors.outlineVariant;
      final rr = RRect.fromRectAndRadius(
        r,
        Radius.circular(math.min(8, math.min(r.width, r.height) * .1)),
      );
      canvas.drawRRect(
        rr,
        Paint()
          ..color = chosen
              ? colors.primary.withValues(alpha: .23)
              : card.connected
              ? Color.alphaBlend(port.withValues(alpha: .11), colors.surface)
              : colors.surfaceContainerLow,
      );
      canvas.drawRRect(
        rr,
        Paint()
          ..color = chosen
              ? colors.primary
              : port.withValues(alpha: card.connected ? .8 : .45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = chosen ? 2.4 : 1,
      );
      if (r.width >= 26 && r.height >= 18) {
        final enough = r.width >= 72 && r.height >= 46;
        label(
          canvas,
          card.connected ? (enough ? card.mapping : '#${card.index + 1}') : '—',
          r,
          chosen ? colors.primary : ink,
          math.min(13, math.max(8, r.width / 8)),
          strong: true,
          offset: enough ? -8 : 0,
        );
        if (enough) {
          label(
            canvas,
            '${card.width} × ${card.height}',
            r,
            colors.onSurfaceVariant,
            math.min(11, r.width / 9),
            offset: 10,
          );
        }
      }
      if (card.connected && card.index == 0 && r.width >= 22) {
        canvas.drawCircle(
          r.topRight + const Offset(-6, 6),
          3,
          Paint()..color = port,
        );
      }
    }
  }

  void drawArrow(Canvas c, Rect a, Rect b, Color color, bool active) {
    final direction = b.center - a.center, length = direction.distance;
    if (length < .1) return;
    final v = direction / length;
    double edge(Rect r) => math.min(
      r.width / (2 * math.max(.00001, v.dx.abs())),
      r.height / (2 * math.max(.00001, v.dy.abs())),
    );
    final start = a.center + v * edge(a),
        end = b.center - v * edge(b),
        gap = (end - start).distance;
    if (gap < 1) return;
    final normal = Offset(-v.dy, v.dx),
        head = math.min(6.0, gap * .65),
        paint = Paint()
          ..color = active ? colors.primary : color
          ..strokeWidth = active ? 2.3 : 1.5;
    c.drawLine(start, end, paint);
    c.drawPath(
      Path()
        ..moveTo(end.dx, end.dy)
        ..lineTo(
          (end - v * head + normal * head * .45).dx,
          (end - v * head + normal * head * .45).dy,
        )
        ..lineTo(
          (end - v * head - normal * head * .45).dx,
          (end - v * head - normal * head * .45).dy,
        )
        ..close(),
      Paint()..color = paint.color,
    );
  }

  @override
  bool shouldRepaint(covariant _TopologyPainter old) =>
      old.selected != selected ||
      old.wiring != wiring ||
      old.colors != colors ||
      old.positions != positions;
}
