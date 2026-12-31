import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dot_scr_parser/main.dart';
import 'package:dot_scr_parser/src/explorer.dart';
import 'package:dot_scr_parser/src/scr_parser.dart';
import 'package:dot_scr_parser/src/strings.dart';
import 'package:dot_scr_parser/src/topology.dart';
import 'package:dot_scr_parser/src/visuals.dart';

void main() {
  for (final (locale, brightness) in [
    ('zh', Brightness.light),
    ('en', Brightness.dark),
    ('ko', Brightness.light),
  ]) {
    testWidgets('three panes $locale ${brightness.name} share selection', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final doc = ScrParser.inspect(
            File('assets/sample.scr').readAsBytesSync(),
          ),
          e = Explorer(doc);
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(locale),
          supportedLocales: const [Locale('zh'), Locale('en'), Locale('ko')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: scopeTheme(brightness),
          home: Scaffold(
            body: Row(
              children: [
                SizedBox(width: 280, child: ProtocolPane(explorer: e)),
                Expanded(
                  child: Column(
                    children: [
                      Expanded(child: TopologyPane(explorer: e)),
                      Expanded(child: Inspector(explorer: e)),
                    ],
                  ),
                ),
                Expanded(child: HexPane(explorer: e)),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final hexBounds = tester.getRect(find.byType(HexPane));
      await tester.tapAt(hexBounds.topLeft + const Offset(88, 98));
      await tester.pumpAndSettle();
      expect(e.selection.value!.field.key, 'magic');
      e.selectByte(0x1af + 12, SelectionOrigin.hex);
      await tester.pumpAndSettle();
      expect(e.selectedCard.value, 0x1af);
      expect(find.text('S1 P1 #1'), findsWidgets);
      final tree = find.byType(ProtocolPane);
      final row = find.descendant(
        of: tree,
        matching: find.text(Strings(locale).t('width')),
      );
      expect(row, findsWidgets);
      expect(
        tester.getRect(tree).contains(tester.getCenter(row.first)),
        isTrue,
      );
      expect(tester.takeException(), isNull);
      e.selectCard(doc.cards[0x149]!);
      await tester.pumpAndSettle();
      expect(e.selection.value!.byte, 0x149);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      e.dispose();
    });
  }
  testWidgets('Android-sized workspace, tab switching and settings', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: const [Locale('zh'), Locale('en'), Locale('ko')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: scopeTheme(Brightness.light),
        home: Home(
          language: 'zh',
          theme: ThemeMode.light,
          onLanguage: (_) {},
          onTheme: (_) {},
        ),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 750));
    });
    await tester.pumpAndSettle();
    expect(find.text('sample.scr'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('十六进制').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('设置'));
    await tester.pumpAndSettle();
    expect(find.text('简体中文'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
