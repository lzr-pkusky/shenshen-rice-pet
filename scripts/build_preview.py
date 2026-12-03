"""Assemble the offline demo without re-encoding any artwork."""
import argparse
import base64
import json
from html import escape
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

def render():
    ui = ROOT / "macos-app/ui"
    assets = ROOT / "macos-app/assets"
    art = json.loads((assets / "clips.json").read_text())
    art["images"] = ["data:image/webp;base64," + base64.b64encode((assets / name).read_bytes()).decode()
                     for name in art.pop("sheets")]
    notices = [ROOT / "LICENSE", ROOT / "ASSET_LICENSE.md", *sorted((ROOT / "THIRD_PARTY_NOTICES").glob("*"))]
    credits = "".join("<details><summary>" + escape(p.stem) + "</summary><pre>" +
                      escape(p.read_text()) + "</pre></details>" for p in notices)
    body = (ui / "body.html").read_text().replace("</details></footer>", credits + "</details></footer>")
    scripts = "\n".join((ui / name).read_text() for name in ("engine.js", "app.js"))
    return ('<!doctype html><html lang="zh-CN"><meta charset="utf-8">'
            '<meta name="viewport" content="width=device-width,initial-scale=1"><title>深深的饭桌</title><style>' +
            (ui / "style.css").read_text() + "</style><body>" + body + "<script>const ART=" +
            json.dumps(art, separators=(",", ":")) + ";\n" + scripts + "</script></body></html>")

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", nargs="?", type=Path, default=ROOT / "web-preview/index.html")
    args = parser.parse_args()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(render(), encoding="utf-8")
