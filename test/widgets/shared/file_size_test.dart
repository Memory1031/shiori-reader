import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/shared/file_size.dart';

void main() {
  test(
    'file sizes keep values and units together across binary boundaries',
    () {
      expect(formatFileSize(0), '0\u00a0B');
      expect(formatFileSize(1023), '1023\u00a0B');
      expect(formatFileSize(1024), '1.0\u00a0KB');
      expect(formatFileSize(16 * 1024 * 1024), '16.0\u00a0MB');
      expect(formatFileSize(1536 * 1024 * 1024), '1.5\u00a0GB');
    },
  );
}
