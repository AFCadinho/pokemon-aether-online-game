"""Bundle the Godot review renders as a single offline page."""

import argparse
import base64
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
SPECIES = ("charizard", "blastoise", "venusaur")


def embed(path):
    data = base64.b64encode(path.read_bytes()).decode("ascii")
    return f"data:image/{path.suffix[1:]};base64,{data}"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("count", type=int)
    args = parser.parse_args()
    assets = {}
    for species in SPECIES:
        assets[species] = {}
        for variant in ("original", "clone"):
            prefix = f"{species}-{variant}"
            sheet = args.folder / f"{prefix}.png"
            if variant == "original":
                sheet = HERE.parents[1] / "assets" / "followers" / f"{species.upper()}.png"
            assets[species][variant] = {
                "sheet": embed(sheet),
                "frames": [
                    embed(args.folder / f"{prefix}-{i:02}.webp")
                    for i in range(args.count)
                ],
            }
    template = (HERE / "viewer.html").read_text(encoding="utf-8")
    page = template.replace("/* ASSETS */", json.dumps(assets))
    (args.folder / "clone-skins.html").write_text(page, encoding="utf-8")


if __name__ == "__main__":
    main()
