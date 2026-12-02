import unittest
from unittest.mock import patch

import triage_issue


def report(area="导入书籍", book_format="EPUB"):
    return f"""### 平台

iOS

### 设备与系统版本

iPhone / iOS

### Shiori 版本

1.4.4

### 涉及功能

{area}

### 书籍格式

{book_format}

### 复现步骤与实际结果

从文件 App 选择书籍后没有反应。"""


class IssueTriageTest(unittest.TestCase):
    def test_labels_from_form_without_unnecessary_reply(self):
        self.assertEqual(
            triage_issue.triage(report(), {"bug", "ios"}), (["import"], [])
        )
        self.assertEqual(
            triage_issue.triage(report("阅读器", "_No response_"), {"bug"}),
            (["ios", "reader"], []),
        )
        self.assertEqual(triage_issue.triage(None, {"enhancement"}), ([], []))
        self.assertEqual(
            triage_issue.triage("详细描述见这里。", set()), ([], [])
        )

    @patch("triage_issue.gh")
    def test_one_fixed_reply_for_incomplete_import_report(self, gh):
        issue = {"number": 42, "body": report(book_format="_No response_"), "labels": []}
        gh.return_value = ""
        triage_issue.handle(issue)
        gh.assert_any_call("issue", "edit", "42", "--add-label", "ios,import")
        _, _, number, _, comment = gh.call_args.args
        self.assertEqual(number, "42")
        self.assertIn(triage_issue.MARKER, comment)
        self.assertIn("书籍格式", comment)
        self.assertNotIn("没有反应", comment)

        gh.reset_mock(return_value=True)
        gh.return_value = comment
        issue["labels"] = [{"name": "ios"}, {"name": "import"}]
        triage_issue.handle(issue)
        self.assertEqual(gh.call_count, 1)
        self.assertEqual(gh.call_args.args[0], "api")

    def test_empty_report_asks_for_missing_information(self):
        labels, missing = triage_issue.triage(None, set())
        self.assertEqual(labels, [])
        self.assertTrue(missing)
        self.assertIn("设备与系统版本", missing[0])


if __name__ == "__main__":
    unittest.main()
