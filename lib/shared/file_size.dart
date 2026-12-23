/// Use the same 1024-byte steps as the import limits.
/// Separate the unit for the large storage total; keep inline sizes together.
(String, String) fileSizeParts(int bytes) {
  if (bytes < 1024) return ('$bytes', 'B');
  const units = ['KB', 'MB', 'GB', 'TB'];
  var value = bytes / 1024;
  var index = 0;
  while (value >= 1024 && index < units.length - 1) {
    value /= 1024;
    index++;
  }
  return (value.toStringAsFixed(1), units[index]);
}

String formatFileSize(int bytes) {
  final (value, unit) = fileSizeParts(bytes);
  return '$value\u00a0$unit';
}
