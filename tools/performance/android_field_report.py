"""Review one voluntarily copied session locally, without echoing arbitrary input."""
import argparse
import json
import math
from pathlib import Path
import re
import sys


SCENES = {"world", "loading", "battle2d", "battle3d", "settings", "pc", "pokedex", "bag", "other"}
FIELDS = {"schema", "version", "profile", "fpsLimit", "settingsChanged", "activeSeconds",
          "resumes", "pssSamples", "sections"}
OPTIONAL = {"ramMiB", "androidApi", "peakPssMiB", "peakThermalStatus", "failures"}
ROW = {"seconds", "frames", "visits", "fps", "p95", "firstEntryMs", "entryPeakMs", "maxMs", "over50", "over100"}


def require(condition):
    if not condition:
        raise ValueError("Invalid Android field report")


def number(value, minimum=0, maximum=10**12, integer=False):
    require(type(value) is int or (not integer and type(value) is float and math.isfinite(value)))
    require(minimum <= value <= maximum)
    return value


def validate(data):
    require(isinstance(data, dict) and FIELDS <= data.keys() <= FIELDS | OPTIONAL)
    number(data["schema"], 1, 1, True)
    number(data.get("failures", 0), 0, 0, True)
    require(isinstance(data["version"], str) and re.fullmatch(r"[a-zA-Z0-9._+-]{1,80}", data["version"]))
    require(data["profile"] in ("performance", "balanced", "quality", "ultra", "manual"))
    require(type(data["settingsChanged"]) is bool)
    for key in ("activeSeconds", "resumes", "pssSamples", "fpsLimit"):
        number(data[key], integer=True)
    require(("peakPssMiB" in data) == (data["pssSamples"] > 0))
    if "peakPssMiB" in data:
        number(data["peakPssMiB"], 0.01)
    if "peakThermalStatus" in data:
        number(data["peakThermalStatus"], 0, 6, True)
    for key in ("ramMiB", "androidApi"):
        if key in data:
            number(data[key], 1, integer=True)
    sections = data["sections"]
    require(isinstance(sections, dict) and sections and sections.keys() <= SCENES)
    for row in sections.values():
        require(isinstance(row, dict) and row.keys() == ROW)
        frames = number(row["frames"], 1, integer=True)
        number(row["visits"], 1, frames, True)
        slow = number(row["over50"], 0, frames, True)
        number(row["over100"], 0, slow, True)
        peak = number(row["maxMs"], 0.001, 600000)
        number(row["entryPeakMs"], 0.001, peak)
        number(row["firstEntryMs"], 0.001, row["entryPeakMs"])
        require((slow > 0) == (peak > 50) and (row["over100"] > 0) == (peak > 100))
        p95 = row["p95"]
        require(isinstance(p95, str) and re.fullmatch(r"(?:[0-9]{1,2}\.[0-9]|100\.0|>100)", p95))
        require((p95 == ">100") == (row["over100"] * 20 > frames))
        if p95 != ">100":
            number(float(p95), 0.1, peak + 0.1)
        seconds = number(row["seconds"])
        fps = number(row["fps"])
        # Both exported values are rounded to two decimal places.
        require(abs(fps * seconds - frames) <= 0.0051 * (fps + seconds + 1))
    elapsed = sum(row["seconds"] for row in sections.values())
    require(-0.05 <= elapsed - data["activeSeconds"] <= 1.05)


def review(data):
    validate(data)
    sections = data["sections"]
    missing, signals = [], []
    if "failures" in data:
        missing.append("diagnostic_fixture")
    if data["profile"] != "performance" or data["fpsLimit"] != 30 or data["settingsChanged"]:
        missing.append("stable_performance_30")
    if data["activeSeconds"] < 1800:
        missing.append("active_1800s")
    if data["resumes"] < 3:
        missing.append("resumes_3")
    for name in ("world", "battle2d"):
        row = sections.get(name, {})
        if row.get("seconds", 0) < 600:
            missing.append(f"{name}_600s")
            continue
        if row["fps"] < 29.5:
            signals.append(f"{name}_fps")
        if row["p95"] == ">100" or float(row["p95"]) > 34:
            signals.append(f"{name}_p95")
    for name, count in (("loading", 10), ("pc", 3), ("pokedex", 3), ("bag", 3), ("settings", 3)):
        if sections.get(name, {}).get("visits", 0) < count:
            missing.append(f"{name}_visits_{count}")
    for key, threshold in (("peakPssMiB", 500), ("peakThermalStatus", 3)):
        if key not in data:
            missing.append(key)
        elif data[key] >= threshold:
            signals.append(key)
    for name, row in sections.items():
        if row["over100"]:
            signals.append(f"{name}_over100")
    return {"missing": missing, "review": signals, "sections": sections,
            "activeSeconds": data["activeSeconds"], "pssSamples": data["pssSamples"],
            "peakPssMiB": data.get("peakPssMiB"), "peakThermalStatus": data.get("peakThermalStatus")}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path)
    parser.add_argument("--strict", action="store_true")
    args = parser.parse_args()
    try:
        with args.report.open("rb") as source:
            raw = source.read(16385)
        require(len(raw) <= 16384)
        result = review(json.loads(raw))
    except (ValueError, RecursionError, OSError):
        print("Invalid or unreadable Android field report", file=sys.stderr)
        return 1
    print(json.dumps(result, indent=2))
    return 2 if args.strict and (result["missing"] or result["review"]) else 0


if __name__ == "__main__":
    sys.exit(main())
