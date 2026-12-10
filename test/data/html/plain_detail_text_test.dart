import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/data/html/plain_detail_text.dart';

void main() {
  test('EPUB synopsis leaves ambiguous prose and entities untouched', () {
    const text = '「<主角>」和 <Alice>\na < b；字面量 &nbsp;、&amp;、<p>';
    expect(epubSynopsisText(text), text);
  });

  test('EPUB synopsis compacts blocks while retaining authored breaks', () {
    expect(
      epubSynopsisText('''
<div>
  <p><span style="color:black">标题</span></p>
  <p><br></p>
  <p>甲 &amp; 乙</p>
  <p>丙<br>丁<br><br>戊</p>
  <p>&lt;strong&gt;字面量&lt;/strong&gt;</p>
  <p hidden>隐藏</p>
  <script>脚本</script><style>样式</style><img src="https://example.invalid/a.png">
</div>'''),
      '标题\n\n甲 & 乙\n丙\n丁\n\n戊\n<strong>字面量</strong>',
    );
    expect(epubSynopsisText('甲<br><br>乙'), '甲\n\n乙');
    expect(epubSynopsisText('<p><br></p><style>样式</style>'), isEmpty);
  });

  test('online-style extraction still separates adjacent paragraphs', () {
    expect(plainDetailText('<p>甲</p><p>乙</p>'), '甲\n\n乙');
  });
}
