#!/usr/bin/env python3
"""
Markdown 原稿から日本語組版対応の EPUB 3 を生成するスクリプト。

- 言語メタデータ (lang=ja) を明示設定し、Kindle / Apple Books で日本語禁則処理を有効化
- docs/epub_ja.css を適用し、句読点・括弧の行頭/行末禁則、両端揃え、行間、字下げ、改ページ制御を整備
- カギ括弧（「『（【）で始まる段落は字下げなしに調整

使い方:
  python3 docs/build_epub.py
  python3 docs/build_epub.py docs/ScientificHabits_Kindle.md --title "科学的に続く方法" --author "吉田 顕一（Ken Yoshida）"
"""

import argparse
import os
import re
import subprocess
import sys
import zipfile
from pathlib import Path


OPENING_BRACKETS = ("「", "『", "（", "【", "《", "〈", "［")


def extract_title_from_md(md_path: Path) -> str:
    for line in md_path.read_text(encoding="utf-8").splitlines():
        if line.startswith("# "):
            return line[2:].strip()
    return md_path.stem


def postprocess_epub(epub_path: Path) -> None:
    """生成された EPUB 内の XHTML を微調整:
    1. <html> に lang="ja" xml:lang="ja" を確実に付与
    2. 開き括弧（「『（【 等）で始まる段落は text-indent: 0 にする
    """
    tmp_path = epub_path.with_suffix(".epub.tmp")
    with zipfile.ZipFile(epub_path, "r") as zin, zipfile.ZipFile(tmp_path, "w") as zout:
        for item in zin.infolist():
            data = zin.read(item.filename)
            if item.filename.endswith((".xhtml", ".html")):
                text = data.decode("utf-8")
                # html タグに lang="ja" xml:lang="ja" を保証
                if "<html" in text and 'xml:lang="ja"' not in text:
                    text = re.sub(
                        r"<html\b([^>]*)>",
                        lambda m: (
                            f'<html{m.group(1)} lang="ja" xml:lang="ja">'
                            if 'lang="' not in m.group(1)
                            else f'<html{m.group(1)} xml:lang="ja">'
                        ),
                        text,
                        count=1,
                    )
                # 開き括弧で始まる <p> に字下げなしスタイルを付与
                def fix_bracket_indent(match: re.Match) -> str:
                    attrs = match.group(1) or ""
                    first_char = match.group(2)
                    if "text-indent" in attrs:
                        return match.group(0)
                    if 'style="' in attrs:
                        new_attrs = attrs.replace('style="', 'style="text-indent:0;', 1)
                    else:
                        new_attrs = f'{attrs} style="text-indent:0"'
                    return f"<p{new_attrs}>{first_char}"

                bracket_class = "".join(re.escape(c) for c in OPENING_BRACKETS)
                text = re.sub(
                    rf"<p([^>]*)>([{bracket_class}])",
                    fix_bracket_indent,
                    text,
                )
                data = text.encode("utf-8")

            # mimetype は無圧縮で先頭に置く（EPUB 仕様）
            compress_type = (
                zipfile.ZIP_STORED if item.filename == "mimetype" else zipfile.ZIP_DEFLATED
            )
            zout.writestr(item, data, compress_type=compress_type)

    os.replace(tmp_path, epub_path)


def main() -> int:
    docs_dir = Path(__file__).resolve().parent
    parser = argparse.ArgumentParser(description="日本語組版対応 EPUB 生成ツール")
    parser.add_argument(
        "input_md",
        nargs="?",
        default=str(docs_dir / "ScientificHabits_Kindle.md"),
        help="入力 Markdown ファイル（デフォルト: docs/ScientificHabits_Kindle.md）",
    )
    parser.add_argument("-o", "--output", help="出力 EPUB パス（デフォルト: 入力と同名の .epub）")
    parser.add_argument("--title", help="書籍タイトル（省略時は # 見出しから自動取得）")
    parser.add_argument("--author", default="吉田 顕一（Ken Yoshida）", help="著者名")
    parser.add_argument("--cover", help="表紙画像パス（任意）")
    parser.add_argument(
        "--css",
        default=str(docs_dir / "epub_ja.css"),
        help="EPUB 用 CSS ファイル（デフォルト: docs/epub_ja.css）",
    )
    args = parser.parse_args()

    md_path = Path(args.input_md).resolve()
    if not md_path.exists():
        print(f"Error: 入力ファイルが見つかりません: {md_path}", file=sys.stderr)
        return 1

    out_path = Path(args.output).resolve() if args.output else md_path.with_suffix(".epub")
    css_path = Path(args.css).resolve()
    title = args.title or extract_title_from_md(md_path)

    cmd = [
        "pandoc",
        str(md_path),
        "-o",
        str(out_path),
        "--to=epub3",
        f"--resource-path={md_path.parent}",
        f"--css={css_path}",
        "--metadata",
        f"title={title}",
        "--metadata",
        f"author={args.author}",
        "--metadata",
        "lang=ja",
        "--toc",
        "--toc-depth=2",
        "--split-level=2",
    ]
    if args.cover:
        cmd.append(f"--epub-cover-image={Path(args.cover).resolve()}")

    print("Running:", " ".join(cmd))
    subprocess.run(cmd, check=True)
    postprocess_epub(out_path)
    size_kb = out_path.stat().st_size / 1024
    print(f"Generated: {out_path} ({size_kb:.1f} KB)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
