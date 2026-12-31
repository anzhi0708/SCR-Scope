import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'src/explorer.dart';
import 'src/scr_parser.dart';
import 'src/strings.dart';
import 'src/topology.dart';
import 'src/visuals.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(ScrScopeApp(prefs: await SharedPreferences.getInstance()));
}

class ScrScopeApp extends StatefulWidget {
  final SharedPreferences prefs;
  const ScrScopeApp({super.key, required this.prefs});
  @override
  State<ScrScopeApp> createState() => _ScrScopeAppState();
}

class _ScrScopeAppState extends State<ScrScopeApp> {
  late String language = widget.prefs.getString('language') ?? 'zh';
  late ThemeMode theme = ThemeMode.values.firstWhere(
    (t) => t.name == widget.prefs.getString('theme'),
    orElse: () => ThemeMode.system,
  );
  void changeLang(String lang) {
    setState(() => language = lang);
    widget.prefs.setString('language', lang);
  }

  void changeTheme(ThemeMode mode) {
    setState(() => theme = mode);
    widget.prefs.setString('theme', mode.name);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'SCR Scope',
    theme: scopeTheme(Brightness.light),
    darkTheme: scopeTheme(Brightness.dark),
    themeMode: theme,
    locale: Locale(language),
    supportedLocales: const [Locale('zh'), Locale('en'), Locale('ko')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Home(
      language: language,
      theme: theme,
      onLanguage: changeLang,
      onTheme: changeTheme,
    ),
  );
}

ThemeData scopeTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final surface = dark ? const Color(0xff18191c) : const Color(0xffffffff),
      background = dark ? const Color(0xff101114) : const Color(0xfff5f5f7),
      ink = dark ? const Color(0xffededf0) : const Color(0xff1c1c20),
      sub = dark ? const Color(0xffa4a7af) : const Color(0xff6b6e77),
      primary = dark ? const Color(0xffa0bad0) : const Color(0xff52788d),
      border = dark ? const Color(0xff36383e) : const Color(0xffd9dbe1);
  final colors =
      ColorScheme.fromSeed(seedColor: primary, brightness: brightness).copyWith(
        primary: primary,
        onPrimary: dark ? const Color(0xff13171b) : Colors.white,
        surface: surface,
        onSurface: ink,
        onSurfaceVariant: sub,
        outlineVariant: border,
        outline: border,
        surfaceContainerLow: dark
            ? const Color(0xff202125)
            : const Color(0xfff5f6f8),
        surfaceContainer: dark
            ? const Color(0xff242529)
            : const Color(0xffeceef1),
        surfaceContainerHigh: dark
            ? const Color(0xff292b30)
            : const Color(0xffe7e9ed),
      );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(8));
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: colors,
    scaffoldBackgroundColor: background,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: shape,
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
        backgroundColor: ink,
        foregroundColor: surface,
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: shape,
        side: BorderSide(color: border),
        foregroundColor: ink,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
        textStyle: const TextStyle(fontSize: 13),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: primary, shape: shape),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: ink, shape: shape),
    ),
    dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: colors.surfaceContainerLow,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: border),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ink,
      contentTextStyle: TextStyle(color: surface),
      shape: shape,
    ),
  );
}

/// Text wordmark with a serpentine S and a single signal node.
class _ScopeWordmark extends StatelessWidget {
  final bool compact;
  const _ScopeWordmark({required this.compact});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final size = compact ? 19.0 : 23.0;
    final style = TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.8,
      height: 1,
      color: colors.onSurface,
    );
    return Semantics(
      label: 'SCR Scope',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          CustomPaint(
            size: Size(size * .72, size * .76),
            painter: _SignalLetter(colors.onSurface),
          ),
          SizedBox(width: size * .045),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'CR '),
                TextSpan(
                  text: 'Scope',
                  style: TextStyle(color: colors.onSurfaceVariant),
                ),
              ],
            ),
            style: style,
          ),
        ],
      ),
    );
  }
}

class _SignalLetter extends CustomPainter {
  final Color ink;
  const _SignalLetter(this.ink);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 20, size.height / 20);
    final path = Path()
      ..moveTo(17.1, 2.2)
      ..lineTo(7.0, 2.2)
      ..cubicTo(0.5, 2.2, 0.5, 10, 7.0, 10)
      ..lineTo(13.0, 10)
      ..cubicTo(19.5, 10, 19.5, 17.8, 13.0, 17.8)
      ..lineTo(2.2, 17.8);
    canvas.drawPath(
      path,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(
      const Offset(13.0, 17.8),
      2.25,
      Paint()..color = const Color(0xff007aff),
    );
  }

  @override
  bool shouldRepaint(_SignalLetter oldDelegate) => oldDelegate.ink != ink;
}

class Home extends StatefulWidget {
  final String language;
  final ThemeMode theme;
  final ValueChanged<String> onLanguage;
  final ValueChanged<ThemeMode> onTheme;
  const Home({
    super.key,
    required this.language,
    required this.theme,
    required this.onLanguage,
    required this.onTheme,
  });
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  Explorer? explorer;
  PlatformFile? picked;
  bool loading = false, example = true;
  String name = 'sample.scr';
  int tab = 0, operation = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _sample());
  }

  @override
  void dispose() {
    explorer?.dispose();
    super.dispose();
  }

  Future<void> _sample() async {
    await _load(
      () async {
        final data = await rootBundle.load('assets/sample.scr');
        return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      },
      'sample.scr',
      true,
      null,
    );
  }

  Future<void> _pick() async {
    if (loading) return;
    final l = Strings.of(context);
    try {
      final file = await FilePicker.pickFile(
        dialogTitle: l.t('open'),
        // Android's MIME registry does not consistently recognize .scr files.
        type: Platform.isAndroid ? FileType.any : FileType.custom,
        allowedExtensions: Platform.isAndroid ? null : ['scr'],
      );
      if (file != null && mounted) await _readFile(file);
    } catch (e) {
      if (mounted) _message('${l.t('fileError')}: $e');
    }
  }

  Future<void> _readFile(PlatformFile file) async => _load(
    () async {
      final len = await file.length();
      if (len != null && len > ScrParser.maxBytes) {
        throw const ScrIssue('sizeError', 0);
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in file.readAsByteStream()) {
        if (builder.length + chunk.length > ScrParser.maxBytes) {
          throw const ScrIssue('sizeError', 0);
        }
        builder.add(chunk);
      }
      return builder.takeBytes();
    },
    file.name,
    false,
    file,
  );
  Future<void> _load(
    Future<Uint8List> Function() read,
    String nextName,
    bool isSample,
    PlatformFile? file,
  ) async {
    final token = ++operation;
    final l = Strings.of(context);
    setState(() => loading = true);
    explorer?.pause();
    try {
      final parsed = await compute(ScrParser.inspect, await read());
      if (!mounted || token != operation) return;
      final old = explorer;
      setState(() {
        explorer = Explorer(parsed);
        name = nextName;
        example = isSample;
        picked = file;
        loading = false;
        tab = 0;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
    } catch (e) {
      if (mounted && token == operation) {
        setState(() => loading = false);
        _message(e is ScrIssue ? l.t(e.code) : '${l.t('fileError')}: $e');
      }
    }
  }

  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  void _reload() {
    if (example) {
      _sample();
    } else if (picked != null) {
      _readFile(picked!);
    }
  }

  void _settings() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, refresh) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  Strings.of(context).t('settings'),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  Strings.of(context).t('language'),
                  style: TextStyle(color: muted(context)),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final (code, label) in [
                      ('zh', '简体中文'),
                      ('en', 'English'),
                      ('ko', '한국어'),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: widget.language == code,
                        onSelected: (_) {
                          widget.onLanguage(code);
                          refresh(() {});
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  Strings.of(context).t('theme'),
                  style: TextStyle(color: muted(context)),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final mode in ThemeMode.values)
                      ChoiceChip(
                        label: Text(Strings.of(context).t(mode.name)),
                        selected: widget.theme == mode,
                        onSelected: (_) {
                          widget.onTheme(mode);
                          refresh(() {});
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                const Text(
                  'SCR Scope 1.0.0',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Text(
                  Strings.of(context).t('formatBoundary'),
                  style: TextStyle(color: muted(context), fontSize: 12),
                ),
                TextButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    _guide();
                  },
                  icon: const Icon(Icons.help_outline_rounded, size: 17),
                  label: Text(Strings.of(context).t('guide')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _guide() {
    final l = Strings.of(context);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.t('guide')),
        content: Text(l.t('guideText'), style: const TextStyle(height: 1.6)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l.t('close')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = Strings.of(context), e = explorer;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _header(context, l),
            if (loading) const LinearProgressIndicator(minHeight: 2),
            if (e != null) _fileBar(context, l, e),
            Expanded(
              child: e == null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.grid_on_outlined,
                              size: 58,
                              color: muted(context),
                            ),
                            const SizedBox(height: 18),
                            Text(l.t('empty'), textAlign: TextAlign.center),
                            const SizedBox(height: 18),
                            FilledButton.icon(
                              onPressed: _pick,
                              icon: const Icon(
                                Icons.folder_open_outlined,
                                size: 18,
                              ),
                              label: Text(l.t('open')),
                            ),
                          ],
                        ),
                      ),
                    )
                  : LayoutBuilder(
                      builder: (context, b) =>
                          b.maxWidth >= 1100 ? _desktop(e) : _mobile(e, l),
                    ),
            ),
            if (e != null) _lessonBar(context, l, e),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context, Strings l) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      border: Border(bottom: BorderSide(color: lineColor(context))),
    ),
    child: LayoutBuilder(
      builder: (context, b) {
        final compact = b.maxWidth < 650;
        final logo = _ScopeWordmark(compact: compact);
        return Row(
          children: [
            logo,
            const Spacer(),
            if (!compact) ...[
              OutlinedButton.icon(
                onPressed: loading ? null : _sample,
                icon: const Icon(Icons.science_outlined, size: 17),
                label: Text(l.t('sample')),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: loading ? null : _pick,
                icon: const Icon(Icons.folder_open_outlined, size: 17),
                label: Text(l.t('open')),
              ),
              const SizedBox(width: 8),
            ] else ...[
              ToolIcon(
                Icons.science_outlined,
                l.t('sample'),
                loading ? null : _sample,
              ),
              ToolIcon(
                Icons.folder_open_outlined,
                l.t('open'),
                loading ? null : _pick,
              ),
            ],
            if (!compact)
              ToolIcon(Icons.help_outline_rounded, l.t('guide'), _guide),
            ToolIcon(Icons.tune_rounded, l.t('settings'), _settings),
          ],
        );
      },
    ),
  );
  Widget _fileBar(BuildContext context, Strings l, Explorer e) {
    final doc = e.document, issue = doc.issue;
    final compact = MediaQuery.sizeOf(context).width < 520;
    final status = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: issue == null
            ? tinted(context)
            : Theme.of(context).colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        issue == null
            ? 'DSCI ${doc.version} · ${l.t('valid')}'
            : l.t('rawOnly'),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: issue == null
              ? accent(context)
              : Theme.of(context).colorScheme.onErrorContainer,
        ),
      ),
    );
    final fileSize = Text(
      '${doc.bytes.length} B',
      style: mono.copyWith(color: muted(context)),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.description_outlined, color: muted(context), size: 21),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  name,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (!compact) ...[
                const SizedBox(width: 8),
                fileSize,
                const SizedBox(width: 8),
                status,
              ],
              ToolIcon(
                Icons.refresh_rounded,
                l.t('reload'),
                loading ? null : _reload,
              ),
            ],
          ),
          if (compact)
            Padding(
              padding: const EdgeInsets.only(left: 29, bottom: 4),
              child: Wrap(
                spacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [fileSize, status],
              ),
            ),
          if (issue != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '${l.t('badFile')} · ${l.t(issue.code)} · ${hexOffset(issue.offset)} ${issue.detail}',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _desktop(Explorer e) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 260,
          child: ProtocolPane(key: ObjectKey(e), explorer: e),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 6,
          child: Column(
            children: [
              Expanded(
                flex: 6,
                child: TopologyPane(key: ObjectKey(e), explorer: e),
              ),
              const SizedBox(height: 10),
              Expanded(
                flex: 4,
                child: Panel(
                  title: Strings.of(context).t('inspector'),
                  icon: Icons.info_outline,
                  child: Inspector(explorer: e),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 7,
          child: HexPane(key: ObjectKey(e), explorer: e),
        ),
      ],
    ),
  );
  Widget _mobile(Explorer e, Strings l) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 4, 12, 9),
    child: Column(
      children: [
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border.all(color: lineColor(context)),
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.all(3),
          child: Row(
            children: [
              for (final (i, icon, title) in [
                (0, Icons.grid_view_rounded, 'topology'),
                (1, Icons.account_tree_outlined, 'protocol'),
                (2, Icons.data_object_rounded, 'hex'),
              ])
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(7),
                    onTap: () => setState(() => tab = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 130),
                      height: 40,
                      decoration: BoxDecoration(
                        color: tab == i ? tinted(context) : Colors.transparent,
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            icon,
                            size: 16,
                            color: tab == i ? accent(context) : muted(context),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              l.t(title),
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: tab == i
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          flex: 6,
          child: IndexedStack(
            index: tab,
            children: [
              TopologyPane(key: ValueKey('map${e.hashCode}'), explorer: e),
              ProtocolPane(key: ValueKey('tree${e.hashCode}'), explorer: e),
              HexPane(key: ValueKey('hex${e.hashCode}'), explorer: e),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          flex: 3,
          child: Panel(
            title: l.t('inspector'),
            icon: Icons.info_outline,
            actions: [
              ToolIcon(
                Icons.data_object_rounded,
                l.t('showHex'),
                () => setState(() => tab = 2),
              ),
              ToolIcon(
                Icons.grid_view_rounded,
                l.t('showMap'),
                () => setState(() => tab = 0),
              ),
            ],
            child: Inspector(explorer: e),
          ),
        ),
      ],
    ),
  );
  Widget _lessonBar(BuildContext context, Strings l, Explorer e) => Container(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      border: Border(top: BorderSide(color: lineColor(context))),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    child: LayoutBuilder(
      builder: (context, b) => Row(
        children: [
          if (b.maxWidth > 520) ...[
            Icon(Icons.play_circle_outline, size: 18, color: muted(context)),
            const SizedBox(width: 7),
            Text(
              l.t('demo'),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            const SizedBox(width: 8),
          ],
          ToolIcon(
            Icons.skip_previous_rounded,
            l.t('previous'),
            e.document.lessons.isEmpty ? null : e.previous,
          ),
          ValueListenableBuilder(
            valueListenable: e.playing,
            builder: (context, playing, _) => ToolIcon(
              playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
              l.t(playing ? 'pause' : 'play'),
              e.document.lessons.isEmpty
                  ? null
                  : playing
                  ? e.pause
                  : e.play,
            ),
          ),
          ToolIcon(
            Icons.skip_next_rounded,
            l.t('next'),
            e.document.lessons.isEmpty ? null : e.next,
          ),
          Expanded(
            child: ValueListenableBuilder(
              valueListenable: e.lessonIndex,
              builder: (context, i, _) => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    i < 0
                        ? l.t('manual')
                        : '${i + 1}/${e.document.lessons.length}   ${l.t(e.document.lessons[i].key)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: e.document.lessons.isEmpty
                          ? 0
                          : (i + 1) / e.document.lessons.length,
                      minHeight: 3,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          ListenableBuilder(
            listenable: e,
            builder: (context, _) => PopupMenuButton<double>(
              tooltip: l.t('speed'),
              onSelected: e.setSpeed,
              itemBuilder: (context) => [
                for (final n in [.5, 1.0, 2.0])
                  PopupMenuItem(value: n, child: Text('$n×')),
              ],
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Text('${e.speed}×', style: mono),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
