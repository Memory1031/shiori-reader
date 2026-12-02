"""Apply form-based labels and ask once for missing report details."""

import json
import os
import re
import subprocess
from pathlib import Path

PLATFORMS = {"Android": "android", "iOS": "ios", "Windows": "windows", "macOS": "macos"}
AREAS = {"导入书籍": "import", "阅读器": "reader", "书架": "bookshelf", "搜索": "search"}
MARKER = "<!-- shiori:issue-intake -->"


def triage(body, existing_labels):
    body = (body or "").strip()
    if existing_labels & {"enhancement", "question"}:
        return [], []

    fields = {
        heading: value.strip()
        for heading, value in re.findall(
            r"^### ([^\n]+)\n(.*?)(?=^### |\Z)", body, re.MULTILINE | re.DOTALL
        )
    }

    def filled(heading):
        return fields.get(heading, "").casefold() not in {"", "_no response_", "无"}

    if not body:
        return [], [
            "设备与系统版本（例如 iPhone 15 / iOS 26.1、Windows 11）",
            "Shiori 版本（可在「设置 → 关于与更新」查看）",
            "复现步骤与实际结果（如果是导入问题，请顺便注明书籍格式 EPUB / TXT）",
        ]
    if not fields.keys() & {"平台", "设备与系统版本", "Shiori 版本", "涉及功能", "复现步骤与实际结果"}:
        # Free-form reports with details stay in human triage; don't guess.
        return [], []

    labels = [PLATFORMS.get(fields.get("平台")), AREAS.get(fields.get("涉及功能"))]
    missing = [
        field
        for field in ("平台", "设备与系统版本", "Shiori 版本", "涉及功能", "复现步骤与实际结果")
        if not filled(field)
    ]
    if fields.get("涉及功能") == "导入书籍" and not filled("书籍格式"):
        missing.append("书籍格式（EPUB / TXT，不确定也可说明）")
    return [label for label in labels if label and label not in existing_labels], missing


def gh(*args):
    return subprocess.check_output(["gh", *args], text=True)


def handle(issue):
    number = str(int(issue["number"]))
    labels, missing = triage(
        issue.get("body"), {label["name"] for label in issue["labels"]}
    )
    if labels:
        gh("issue", "edit", number, "--add-label", ",".join(labels))
    if not missing:
        return
    comments = gh(
        "api", "--paginate", f"repos/{{owner}}/{{repo}}/issues/{number}/comments",
        "--jq", '.[] | select(.user.login == "github-actions[bot]") | .body',
    )
    if MARKER not in comments:
        items = "\n".join(f"- {item}" for item in missing)
        gh(
            "issue", "comment", number, "--body",
            f"{MARKER}\n感谢反馈！为了方便排查，请帮忙补充以下信息：\n\n{items}\n\n"
            "如果有报错截图，也欢迎附上；请先遮住个人信息。",
        )


if __name__ == "__main__":
    handle(json.loads(Path(os.environ["GITHUB_EVENT_PATH"]).read_text())["issue"])
