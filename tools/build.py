"""Writes index.md, llms.txt and sitemap.xml from docs/index.html: python tools/build.py"""
import datetime
import re
from html.parser import HTMLParser
from pathlib import Path

DOCS = Path(__file__).resolve().parent.parent / "docs"
URL = "https://xstanler.github.io/stanler-nvim-setup/"


class Markdown(HTMLParser):
    SKIP = {"script", "style", "button", "nav", "header", "head", "ul"}
    BLOCK = {"p", "h1", "h2", "h3", "summary", "dt", "dd"}

    def __init__(self):
        super().__init__()
        self.out, self.text, self.skip, self.row, self.href, self.pre, self.rows = [], [], 0, None, None, False, 0

    def flush(self, prefix=""):
        text = "".join(self.text).strip()
        self.text = []
        if text:
            self.out.append(prefix + re.sub(r"\s+", " ", text))

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        if tag in self.SKIP:
            self.skip += 1
        elif tag == "a" and not self.skip:
            href = attrs.get("href", "")
            self.href = URL + href if not href.startswith("http") else href
            self.text.append("[")
        elif tag == "pre":
            self.flush()
            self.pre = True
        elif tag == "table":
            self.rows = 0
        elif tag == "tr":
            self.row = []
        elif tag in ("code", "kbd") and not self.pre:
            self.text.append("`")

    def handle_endtag(self, tag):
        if tag in self.SKIP:
            self.skip -= 1
        elif tag == "a" and self.href:
            self.text.append(f"]({self.href})")
            self.href = None
        elif tag == "pre":
            self.out.append("```\n" + "".join(self.text).strip() + "\n```")
            self.text, self.pre = [], False
        elif tag in ("code", "kbd") and not self.pre:
            self.text.append("`")
        elif tag in ("th", "td") and self.row is not None:
            self.row.append(re.sub(r"\s+", " ", "".join(self.text)).strip())
            self.text = []
        elif tag == "tr":
            line = "| " + " | ".join(self.row) + " |"
            if self.rows == 0:
                header = "|" + " --- |" * len(self.row)
                line = f"{line}\n{header}"
                self.out.append(line)
            else:
                self.out[-1] += "\n" + line
            self.rows += 1
            self.row = None
        elif tag in self.BLOCK:
            self.flush({"h1": "# ", "h2": "## ", "h3": "### ", "summary": "### "}.get(tag, ""))

    def handle_data(self, data):
        if not self.skip:
            self.text.append(data)


html = (DOCS / "index.html").read_text(encoding="utf-8")
parser = Markdown()
parser.feed(re.search(r"<main.*</main>", html, re.S).group(0))
(DOCS / "index.md").write_text("\n\n".join(parser.out) + "\n", encoding="utf-8", newline="\n")

RAW = "https://raw.githubusercontent.com/xStanler/stanler-nvim-setup/master"
(DOCS / "llms.txt").write_text(f"""# stanler nvim

> Free, open source (MIT) Neovim configuration with an installer for Windows, macOS and Linux. Installs Neovim 0.12, its tools and the plugins you choose.

Install on Windows (PowerShell):

    irm {RAW}/install.ps1 | iex

Install on macOS or Linux:

    curl -fsSL {RAW}/install.sh | bash

For AI agents and scripts (no terminal prompts), set these environment variables before running:

- `NVIM_EXISTING`: `backup` or `delete`, what to do with a different Neovim setup that is already there. Use `backup` unless the user asked to delete it.
- `NVIM_PLUGINS`: `all`, `none`, or a comma separated list of: autopairs, claude, comment, dashboard, gitsigns, harpoon, image, latex, lsp, smear-cursor, statusline, telescope, tree, undo-glow, vim-be-good.

`NVIM_PLUGINS` is only read on a new install, or with `--update` (`-Update` on Windows).

Example:

    curl -fsSL {RAW}/install.sh | NVIM_EXISTING=backup NVIM_PLUGINS=lsp,telescope,tree bash

The installer changes the machine (installs packages, edits PATH or the shell rc file). Ask the user before running it. On Linux it needs sudo.

## Docs

- [This website as Markdown]({URL}index.md): download, plugins, commands, questions
- [README]({RAW}/README.md): every shortcut and setting
- [install.ps1]({RAW}/install.ps1): Windows installer source
- [install.sh]({RAW}/install.sh): macOS and Linux installer source
""", encoding="utf-8", newline="\n")

(DOCS / "sitemap.xml").write_text(f"""<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
  <url><loc>{URL}</loc><lastmod>{datetime.date.today()}</lastmod></url>
</urlset>
""", encoding="utf-8", newline="\n")
(DOCS / ".nojekyll").touch()
print("index.md, llms.txt, sitemap.xml written")
