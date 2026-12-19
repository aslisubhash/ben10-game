#!/usr/bin/env python3
"""Make the Web export servable by hosts that only serve common file types.

Godot's web export loads its game data from index.pck. Some static hosts
(including claude.ai artifact pages) refuse to serve .pck files, so this
script wraps the pack as base64 in index.pck.js and patches index.html to hand
the bytes to the engine loader instead of fetching index.pck.

Usage (from the repository root, after exporting the "Web" preset):
    godot --headless --path game --export-release "Web" ../builds/web/index.html
    python3 tools/package_web.py builds/web
"""
import base64
import pathlib
import sys

MARKER = "<!-- packaged pck -->"


def main() -> int:
    out = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "builds/web")
    pck = out / "index.pck"
    html_path = out / "index.html"
    html = html_path.read_text(encoding="utf-8")
    if MARKER in html:
        print("already packaged")
        return 0
    data = base64.b64encode(pck.read_bytes()).decode("ascii")
    (out / "index.pck.js").write_text(f'window.GODOT_PCK_B64="{data}";\n', encoding="ascii")
    anchor = "const engine = new Engine(GODOT_CONFIG);"
    if anchor not in html:
        print("index.html layout changed; anchor not found", file=sys.stderr)
        return 1
    patch = anchor + """
// Feed the pack from index.pck.js instead of fetching index.pck.
{
	const raw = atob(window.GODOT_PCK_B64);
	const bytes = new Uint8Array(raw.length);
	for (let i = 0; i < raw.length; i++) bytes[i] = raw.charCodeAt(i);
	const preload = engine.preloadFile.bind(engine);
	engine.preloadFile = (file, path) => preload(file === 'index.pck' ? bytes.buffer : file, path);
}"""
    html = html.replace(anchor, patch, 1)
    html = html.replace('<script src="index.js"></script>',
                        MARKER + '\n\t\t<script src="index.pck.js"></script>\n\t\t<script src="index.js"></script>', 1)
    if MARKER not in html:
        print("index.html layout changed; script tag not found", file=sys.stderr)
        return 1
    html_path.write_text(html, encoding="utf-8")
    pck.unlink()
    print(f"wrote {out / 'index.pck.js'} and patched {html_path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
