import 'package:flutter/material.dart';

import '../../shared/local_navigation_title.dart';
import '../../domain/models/models.dart';
import '../../l10n/generated/app_localizations.dart';
import 'reading_progress_format.dart';

String? bookProgressLabel(
  AppLocalizations l,
  BookProgressSnapshot? progress, {
  bool descriptive = false,
}) {
  if (progress == null) return null;
  final percent = formatReadingPercent(progress.fraction);
  return switch (progress.terminal) {
    BookTerminalState.finished => l.bookFinished,
    BookTerminalState.caughtUp => l.bookCaughtUp,
    BookTerminalState.currentEnd => l.bookCurrentEnd,
    BookTerminalState.reading =>
      descriptive ? l.bookProgressPercent(percent) : '$percent%',
  };
}

String readingLocationLabel(
  BuildContext context,
  ReadingProgress progress, {
  bool descriptive = false,
}) {
  final strings = AppLocalizations.of(context);
  if (progress.chapterTitleSnapshot case final chapter?) {
    final title = displayChapterTitle(chapter, strings).trim();
    if (title.isNotEmpty && title != progress.snapshot.title) {
      return descriptive ? strings.detailCurrentChapter(title) : title;
    }
  }
  final date = progress.lastReadAt.toLocal();
  final today = DateUtils.dateOnly(DateTime.now());
  final material = MaterialLocalizations.of(context);
  final time = material.formatTimeOfDay(
    TimeOfDay.fromDateTime(date),
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );
  if (DateUtils.isSameDay(date, today)) return strings.homeLastRead(time);
  if (DateUtils.isSameDay(date, DateUtils.addDaysToDate(today, -1))) {
    return strings.homeLastRead(strings.homeYesterdayAt(time));
  }
  if (date.year == today.year) {
    return strings.homeLastRead('${material.formatShortMonthDay(date)} $time');
  }
  return strings.homeLastRead(material.formatShortDate(date));
}
