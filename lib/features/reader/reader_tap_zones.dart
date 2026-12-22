/// Where a tap lands on a reading surface.
enum ReaderTap { previous, center, next }

const readerSideFraction = .3;

/// Shared page-turn zones for native, EPUB and completion pages: the outer
/// 30% on each side turns, the middle toggles chrome. [width] is the tapped
/// surface's own width, so a docked side panel never skews the zones. While
/// [chromeVisible], every tap only dismisses the chrome.
ReaderTap readerTapZone(double dx, double width, {bool chromeVisible = false}) {
  if (chromeVisible) return ReaderTap.center;
  if (dx < width * readerSideFraction) return ReaderTap.previous;
  if (dx > width * (1 - readerSideFraction)) return ReaderTap.next;
  return ReaderTap.center;
}
