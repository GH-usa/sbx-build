import glob
import html
import os
import re
import sys

TABLE_RE = re.compile(r'(?m)^"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)"\s*;')

def unescape(s):
    return (s.replace('\\"', '"').replace("\\'", "'").replace("\\n", "\n")
             .replace("\\r", "\r").replace("\\t", "\t").replace("\\\\", "\\"))

def load_translations(table_dir):
    table = {}
    for f in sorted(glob.glob(os.path.join(table_dir, "*.strings"))):
        raw = open(f, encoding="utf-8", errors="replace").read()
        for m in TABLE_RE.finditer(raw):
            k, v = unescape(m.group(1)), unescape(m.group(2))
            if k and v and k != v:
                table.setdefault(k, v)
    return table


MANUAL = {
    "stable": "稳定版",
    "Stable": "稳定版",
    "beta": "测试版",
    "Beta": "测试版",
    "Become a patron!": "成为赞助者！",
    "Follow us on Twitter!": "在 Twitter 上关注我们！",
    "Follow us on Instagram!": "在 Instagram 上关注我们！",
    "Source Name": "源名称",
    "Subtitle": "副标题",
    "Version Notes": "版本说明",
}

ATTR_RE = re.compile(r'\b(text|title|placeholder)="([^"]*)"')

def localize_file(path, table):
    src = open(path, encoding="utf-8").read()
    count = 0

    def repl(m):
        nonlocal count
        attr, raw = m.group(1), m.group(2)
        value = html.unescape(raw)
        zh = table.get(value.strip())
        if not zh or zh == value.strip():
            return m.group(0)
        count += 1
        return '%s="%s"' % (attr, html.escape(zh, quote=True))

    out = ATTR_RE.sub(repl, src)
    if count:
        open(path, "w", encoding="utf-8").write(out)
    return count


def main():
    src = sys.argv[1] if len(sys.argv) > 1 else "src"
    here = os.path.dirname(os.path.abspath(__file__))
    default_dir = os.path.join(os.path.dirname(here), "localization", "zh-Hans.lproj")
    table_dir = sys.argv[2] if len(sys.argv) > 2 else default_dir
    if not os.path.isdir(table_dir):
        print("WARN: table dir not found:", table_dir)
        return 1
    table = load_translations(table_dir)
    for k, v in MANUAL.items():
        table.setdefault(k, v)
    print("translations loaded:", len(table), "from", table_dir)

    total = 0
    touched = 0
    for root, dirs, files in os.walk(src):
        if "tvOS" in root.split(os.sep):
            continue
        for name in sorted(files):
            if not name.endswith((".storyboard", ".xib")):
                continue
            path = os.path.join(root, name)
            n = localize_file(path, table)
            if n:
                touched += 1
                print("  %-52s %d" % (os.path.relpath(path, src), n))
                total += n
    print("TOTAL strings localized:", total, "in", touched, "files")
    if total == 0:
        print("WARN: nothing was translated")
    return 0

if __name__ == "__main__":
    sys.exit(main())