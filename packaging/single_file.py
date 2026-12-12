"""Pack a single-thread Godot 4.7 Web export into one self-contained HTML file."""
import argparse
import base64
import gzip
import html
import json
from pathlib import Path
import re


def encode(data):
    return base64.b64encode(data).decode("ascii")


def bundle(folder, destination, godot_source):
    root = Path(__file__).resolve().parents[1]
    shell = (root / "packaging" / "player.html.in").read_text()
    original = (folder / "index.html").read_text()
    config = json.loads(re.search(r"const GODOT_CONFIG = (\{[^\n]+\});", original)[1])
    config.update(ensureCrossOriginIsolationHeaders=False, canvasResizePolicy=2)
    engine = (folder / "index.js").read_text()
    # Keep native fetch untouched. Redirect only Godot's two preload requests.
    assert engine.count("return fetch(file).then(") == 1
    engine = engine.replace("return fetch(file).then(", "return embeddedResource(file).then(")
    engine = engine.replace('if("serviceWorker"in navigator)', 'if(location.protocol!=="file:" && "serviceWorker"in navigator)')
    for ext in ("audio.worklet.js", "audio.position.worklet.js"):
        token = 'return `${loadPath}.' + ext + '`;'
        assert engine.count(token) == 1
        worklet = (folder / ("index." + ext)).read_bytes()
        engine = engine.replace(token, 'return workletURL("' + encode(worklet) + '");')
    notices = [godot_source / "LICENSE.txt", godot_source / "COPYRIGHT.txt", root / "fonts/OFL-NotoSansSC.txt"]
    credits = "\n\n".join(n.read_text() for n in notices)
    for key, data in {
        "@@ICON@@": encode((folder / "index.png").read_bytes()),
        "@@CONFIG@@": json.dumps(config, ensure_ascii=True),
        "@@ENGINE@@": engine.replace("</script", r"<\/script"),
        "@@NOTICES@@": html.escape(credits),
    }.items():
        shell = shell.replace(key, data)
    for ext in ("wasm", "pck"):
        raw = (folder / ("index." + ext)).read_bytes()
        assert len(raw) == config["fileSizes"]["index." + ext]
        shell = shell.replace("@@" + ext.upper() + "@@", encode(gzip.compress(raw, compresslevel=8, mtime=0)))
    destination.parent.mkdir(exist_ok=True, parents=True)
    destination.write_text(shell, encoding="utf-8")
    print("Single-file game", destination, destination.stat().st_size, "bytes")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path, help="Folder containing the exported index.html and engine files")
    parser.add_argument("destination", type=Path)
    parser.add_argument("--godot-source", required=True, type=Path, help="Matching engine sources for license notices")
    bundle(**vars(parser.parse_args()))
