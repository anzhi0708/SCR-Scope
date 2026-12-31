import 'dart:async';

import 'package:flutter/foundation.dart';

import 'scr_parser.dart';

enum SelectionOrigin { hex, tree, map, lesson, jump }

class FieldSelection {
  final ScrField field;
  final int byte;
  final SelectionOrigin origin;
  const FieldSelection(this.field, this.byte, this.origin);
}

class Explorer extends ChangeNotifier {
  final ScrDocument document;
  final ValueNotifier<FieldSelection?> selection = ValueNotifier(null);
  final ValueNotifier<int> screenIndex = ValueNotifier(0);
  final ValueNotifier<int?> selectedCard = ValueNotifier(null);
  final ValueNotifier<int> lessonIndex = ValueNotifier(-1);
  final ValueNotifier<bool> playing = ValueNotifier(false);
  double speed = 1;
  Timer? _timer;
  Explorer(this.document);

  void select(ScrField field, SelectionOrigin origin, {int? byte}) {
    final current = selection.value;
    final targetByte = byte ?? field.offset;
    if (current?.field.id == field.id &&
        current?.byte == targetByte &&
        current?.origin == origin) {
      return;
    }
    if (origin != SelectionOrigin.lesson) pause();
    if (field.screen != null && field.screen! <= document.screens.length) {
      screenIndex.value = field.screen! - 1;
    }
    selectedCard.value = field.cardOffset;
    selection.value = FieldSelection(field, targetByte, origin);
  }

  void selectByte(int byte, SelectionOrigin origin) {
    final field = document.fieldAt(byte);
    if (field != null) select(field, origin, byte: byte);
  }

  void selectCard(ScrCard card) {
    final field = document.cardFields[card.offset];
    if (field != null) select(field, SelectionOrigin.map);
  }

  void chooseScreen(int index) {
    pause();
    screenIndex.value = index;
    final screen = document.screens[index];
    final field = document.byId['screen@${screen.offset}'];
    if (field != null) select(field, SelectionOrigin.map);
  }

  void jumpLesson(int index) {
    if (document.lessons.isEmpty) return;
    final bounded = index.clamp(0, document.lessons.length - 1);
    lessonIndex.value = bounded;
    select(document.lessons[bounded], SelectionOrigin.lesson);
  }

  void next() {
    pause();
    jumpLesson(lessonIndex.value + 1);
  }

  void previous() {
    pause();
    jumpLesson(lessonIndex.value - 1);
  }

  void play() {
    if (document.lessons.isEmpty) return;
    if (lessonIndex.value < 0 ||
        lessonIndex.value >= document.lessons.length - 1) {
      jumpLesson(0);
    }
    playing.value = true;
    _timer?.cancel();
    _timer = Timer.periodic(Duration(milliseconds: (1250 / speed).round()), (
      _,
    ) {
      if (lessonIndex.value + 1 >= document.lessons.length) {
        pause();
        return;
      }
      jumpLesson(lessonIndex.value + 1);
    });
  }

  void pause() {
    _timer?.cancel();
    _timer = null;
    playing.value = false;
  }

  void setSpeed(double value) {
    speed = value;
    if (playing.value) play();
    notifyListeners();
  }

  @override
  void dispose() {
    pause();
    selection.dispose();
    screenIndex.dispose();
    selectedCard.dispose();
    lessonIndex.dispose();
    playing.dispose();
    super.dispose();
  }
}
