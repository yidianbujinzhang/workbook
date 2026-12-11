#!/usr/bin/env python3
"""单词本 iOS 版本号工具。

版本号规则（三段式）:
  patch / 第三位  小改动：修 bug、调数值、补文案
  minor / 第二位  中等改动：加功能、改交互（第三位归零）
  major / 第一位  大改动：重做架构、换形态（后两位归零）

一条命令同时改三处，避免漏改：
  1. Resources/Info.plist 的 CFBundleShortVersionString
  2. Resources/Info.plist 的 CFBundleVersion（整数，每次 +1）
  3. Sources/Version.swift 的兜底常量

用法:
  python scripts/bump_version.py patch     # 1.1.0 -> 1.1.1
  python scripts/bump_version.py minor     # 1.1.0 -> 1.2.0
  python scripts/bump_version.py major     # 1.1.0 -> 2.0.0
  python scripts/bump_version.py show      # 只显示当前版本
  python scripts/bump_version.py set 2.3.1 # 直接指定
"""

import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PLIST = os.path.join(ROOT, "Resources", "Info.plist")
VSWIFT = os.path.join(ROOT, "Sources", "Version.swift")


def read_plist():
    with open(PLIST, encoding="utf-8") as f:
        return f.read()


def parse(text):
    m = re.search(r"<key>CFBundleShortVersionString</key>\s*<string>([^<]*)</string>", text)
    b = re.search(r"<key>CFBundleVersion</key>\s*<string>([^<]*)</string>", text)
    if not m:
        raise SystemExit("Info.plist 里找不到 CFBundleShortVersionString")
    return m.group(1).strip(), (b.group(1).strip() if b else "0")


def write_all(text, ver, build):
    text = re.sub(
        r"(<key>CFBundleShortVersionString</key>\s*<string>)[^<]*(</string>)",
        r"\g<1>%s\g<2>" % ver, text, count=1)
    if "<key>CFBundleVersion</key>" in text:
        text = re.sub(
            r"(<key>CFBundleVersion</key>\s*<string>)[^<]*(</string>)",
            r"\g<1>%s\g<2>" % build, text, count=1)
    else:
        text = text.replace(
            "<key>CFBundleShortVersionString</key>",
            "<key>CFBundleVersion</key>\n\t<string>%s</string>\n\t"
            "<key>CFBundleShortVersionString</key>" % build, 1)
    with open(PLIST, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)

    if os.path.exists(VSWIFT):
        s = open(VSWIFT, encoding="utf-8").read()
        s = re.sub(r'(fallbackShort\s*=\s*")[^"]*(")', r"\g<1>%s\g<2>" % ver, s)
        s = re.sub(r'(fallbackBuild\s*=\s*")[^"]*(")', r"\g<1>%s\g<2>" % build, s)
        with open(VSWIFT, "w", encoding="utf-8", newline="\n") as f:
            f.write(s)


def bump(ver, part):
    try:
        a, b, c = [int(x) for x in ver.split(".")[:3]]
    except ValueError:
        raise SystemExit("当前版本号不是 x.y.z 格式: %s" % ver)
    if part == "major":
        return "%d.0.0" % (a + 1)
    if part == "minor":
        return "%d.%d.0" % (a, b + 1)
    return "%d.%d.%d" % (a, b, c + 1)


def main():
    text = read_plist()
    cur, build = parse(text)

    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    cmd = sys.argv[1].lower()

    if cmd == "show":
        print(cur)
        print("构建号: %s" % build)
        return

    if cmd == "set":
        if len(sys.argv) < 3 or not re.fullmatch(r"\d+\.\d+\.\d+", sys.argv[2]):
            raise SystemExit("set 需要 x.y.z 格式，如: set 2.3.1")
        new = sys.argv[2]
    elif cmd in ("major", "minor", "patch"):
        new = bump(cur, cmd)
    else:
        raise SystemExit(__doc__)

    try:
        nb = str(int(build) + 1)
    except ValueError:
        nb = "1"

    write_all(text, new, nb)
    print("%s  ->  %s   (构建号 %s -> %s)" % (cur, new, build, nb))
    print("已同步: Resources/Info.plist + Sources/Version.swift")


if __name__ == "__main__":
    main()
