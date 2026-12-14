"""Check offline Android samples, report comparable deltas and separate performance targets."""
import argparse
import json
import math
from pathlib import Path
from statistics import median

MIB = 1024 ** 2
REFERENCE = Path(__file__).with_name("android_reference.json")
BOUNDS = (8, 12, 17, 25, 34, 50, 100, 250, 1000, 600000)


def require(ok, message):
    if not ok:
        raise ValueError(message)


def metrics(memory, crowd, stalls):
    require(memory["sheet_build"]["count"] == 96 and stalls["items"] == 120 and stalls["sheets"] == 24,
            "Incomplete sprite or inventory sample")
    require(memory["gpu"] == crowd["gpu"] and all(
        d["renderer"] == "mobile" and d["platform"] == "Android" for d in (memory, crowd, stalls)),
        "Mismatched hardware, platform or renderer")
    require(len(stalls["battle_mount_us"]) == 3 and len(stalls["sprite_peak_us"]) == 6
            and len(stalls["commit_us"]) == 12, "Incomplete stall sample")
    result = {}
    for key in ("world_script", "battle_0", "after_battles", "sheets_32", "sheets_64", "sheets_96"):
        result[key + "_mib"] = memory[key]["texture_bytes"] / MIB
    for size in (10, 25, 50, 100):
        group = crowd["groups"][str(size)]
        for mode in ("idle", "walking"):
            item = group[mode]
            require(item["batch_us"]["count"] == 20 and item["tick_us"]["count"] == (140 if mode == "walking" else 20),
                    "Incomplete crowd sample")
            for key in ("batch", "tick"):
                for stat in ("median", "p95"):
                    result[f"{mode}_{size}_{key}_{stat}_ms"] = item[key + "_us"][stat] / 1000
    bags = [stalls[f"bag_{i}"] for i in range(3)]
    result.update({
        "bag_worst_interval_ms": median(r["max_us"] for r in bags) / 1000,
        "bag_first_15_ms": median(r["first_15_us"] for r in bags) / 1000,
        "bag_total_ms": median(r["total_us"] for r in bags) / 1000,
        "cerulean_depth_ms": median(stalls["cerulean_city"]["depth_us"]) / 1000,
        "pewter_depth_ms": median(stalls["pewter_city"]["depth_us"]) / 1000,
        "battle_mount_ms": median(stalls["battle_mount_us"]) / 1000,
        "battle_first_ready_ms": stalls["battle_sheet_ready_us"][0] / 1000,
        "cache_warm_ms": median(stalls["commit_us"][1:]) / 1000,
        "sprite_peak_ms": median(stalls["sprite_peak_us"]) / 1000,
        "sprite_total_ms": median(stalls["sprite_total_us"]) / 1000,
    })
    require(all(math.isfinite(value) and value > 0 for value in result.values()), "Missing or invalid timing")
    return {name: round(value, 3) for name, value in result.items()}


def compare(current, baseline):
    changes = {}
    review = []
    for key, value in current.items():
        if key not in baseline:  # Newer cases have no phase 0 equivalent.
            continue
        previous = baseline[key]
        changes[key] = round((value / previous - 1) * 100, 1)
        # One noisy run is a reason to repeat, not a confirmed regression.
        if key.endswith("_mib"):
            flagged = value > previous * 1.10 and value - previous > 8
        else:
            flagged = value > previous * 1.25 and value - previous > 2
        if flagged:
            review.append(key)
    return {"changePct": changes, "repeat": review}


def interface_metrics(data):
    require(not data["failures"] and math.isfinite(data["hud_us"]) and data["hud_us"] > 0,
            "Interface check failed")
    result = {"hud_ms": data["hud_us"] / 1000}
    for panel in ("pc", "pokedex", "bag", "settings"):
        values = data[panel]
        require(len(values) == 3 and all(math.isfinite(x) and x > 0 for x in values),
                f"Incomplete {panel} sample")
        result[panel + "_open_ms"] = values[0] / 1000
        result[panel + "_reopen_ms"] = median(values[1:]) / 1000
    return result


def frames(cycles, scene, exact_p95=None):
    windows = [row[scene] for row in cycles]
    bins = [0] * len(BOUNDS)
    for window in windows:
        counts = window["histogram"]
        require(len(counts) == len(bins) and sum(counts) == window["frameCount"] > 0
                and all(isinstance(n, int) and n >= 0 for n in counts)
                and window["over50MsFrames"] == sum(counts[6:])
                and window["over100MsFrames"] == sum(counts[7:]), "Invalid frame window")
        bins = [a + b for a, b in zip(bins, counts)]
    total = sum(bins)
    duration = sum(w["durationMs"] for w in windows)
    p95 = next(bound for i, bound in enumerate(BOUNDS) if sum(bins[:i + 1]) >= total * .95)
    if exact_p95 is not None:
        lower = max((bound for bound in BOUNDS if bound < p95), default=0)
        require(lower < exact_p95 <= p95, "Exact p95 does not match frame histogram")
    viewport = {}
    for key in ("viewportCpuMs", "viewportGpuMs"):
        observed = [w[key] for w in windows if w.get(key)]
        if observed:
            viewport[key] = dict(windows=len(observed), samples=sum(o["count"] for o in observed),
                                 medianOfMedians=round(median(o["median"] for o in observed), 3),
                                 medianOfP95=round(median(o["p95"] for o in observed), 3))
    return dict(viewport=viewport, frames=total, seconds=round(duration / 1000, 2), fps=round(total * 1000 / duration, 2),
                p95UpperMs=p95, p95Ms=exact_p95, maxMs=max(w["maxFrameMs"] for w in windows),
                over50=sum(bins[6:]), over100=sum(bins[7:]), histogram=bins)


def world_metrics(data):
    rows = data["entries"]
    require(data["avatars"] == 25 and not data["failed"] and len(rows) == 3,
            "Incomplete city or replay coverage")
    require(all(row["battle"]["advanced"] and 0 < row["readyMs"] <= row["drawMs"]
                and all(row[name]["durationMs"] >= 5000 for name in ("city", "battle")) for row in rows)
            and data["hints"]["durationMs"] >= 5000, "Invalid city, replay or hint timing")
    pss = data["pssMiB"]
    require(set(pss) == {"scene", "city", "battle0", "battle1", "battle2", "return0", "return1", "return2"}
            and all(math.isfinite(value) and value > 0 for value in pss.values()), "Missing world PSS")
    result = {key: frames(rows, key) for key in ("city", "battle")}
    result.update(hints=frames([data], "hints"), pssPeakMiB=round(max(pss.values()), 2),
                  readyMedianMs=median(row["readyMs"] for row in rows),
                  drawMedianMs=median(row["drawMs"] for row in rows))
    # Older captures have only the outer timers. Never infer missing stages.
    if any("stagesUs" in row for row in rows):
        keys = ("instantiate", "attach", "collect", "setup", "lock")
        for row in rows:
            parts = row.get("stagesUs")
            require(isinstance(parts, dict) and set(parts) == set(keys)
                    and all(type(value) is int and value >= 0 for value in parts.values())
                    and 0 < sum(parts.values()) <= round(row["readyMs"] * 1000),
                    "Invalid replay stages")
        result["stageMedianMs"] = {
            key: median(row["stagesUs"][key] for row in rows) / 1000 for key in keys
        }
        result["stageMedianMs"]["nextDraw"] = round(median(row["drawMs"] - row["readyMs"] for row in rows), 3)
    # Phase 15 recordings only have PSS. Keep them comparable with new runs.
    if "resources" in data:
        samples = data["resources"]
        require(set(samples) == set(pss), "Missing world resource samples")
        for sample in samples.values():
            require(all(math.isfinite(sample[k]) and sample[k] > 0
                        for k in ("nodes", "resources", "textureBytes", "staticBytes", "peakStaticBytes"))
                    and sample["peakStaticBytes"] >= sample["staticBytes"], "Invalid world resource counters")
        result["resources"] = {
            key: dict(nodes=int(s["nodes"]), resources=int(s["resources"]),
                      staticMiB=round(s["staticBytes"] / MIB, 2),
                      peakStaticMiB=round(s["peakStaticBytes"] / MIB, 2),
                      textureMiB=round(s["textureBytes"] / MIB, 2))
            for key, s in samples.items()
        }
    result["review"] = [key for key in ("city", "battle", "hints")
                        if result[key]["fps"] < 29.5 or result[key]["over100"]]
    if result["pssPeakMiB"] >= 500:
        result["review"].append("pssPeakMiB")
    if any(row["drawMs"] >= 100 for row in rows):
        result["review"].append("drawMs")
    return result


def soak(data, samples):
    rows = data["cycles"]
    require(data["platform"] == "Android" and data["renderer"] == "mobile" and data["limit"] == 30
            and data.get("workload") == "2d_replay_v1"
            and data["profile"] == "performance" and data["avatars"] == 25 and not data["failed"],
            "Unexpected soak configuration")
    require(len(rows) == 30 and [r["map"] for r in rows] == ["cerulean_city", "pewter_city"] * 15
            and all(r["field"]["durationMs"] >= 45000 and r["battle"]["durationMs"] >= 15000 for r in rows),
            "Incomplete 30-minute test")
    require(all(b["elapsed_ms"] - a["elapsed_ms"] >= 60000 for a, b in zip([{"elapsed_ms": 0}] + rows, rows)),
            "Accelerated soak")
    require(len(samples) >= 55 and samples[-1]["seconds"] >= rows[-1]["elapsed_ms"] / 1000 - 45
            and 0 <= samples[0]["seconds"] < 45 and all(0 < b["seconds"] - a["seconds"] <= 45 for a, b in zip(samples, samples[1:]))
            and all(s["pssKiB"] > 0 for s in samples), "Incomplete PSS coverage")
    values = [s["pssKiB"] / 1024 for s in samples]
    swap = [s["swapKiB"] / 1024 for s in samples if s.get("swapKiB") is not None]
    return {
        "elapsedSeconds": round(rows[-1]["elapsed_ms"] / 1000, 2),
        "swapPssPeakMiB": round(max(swap), 2) if swap else None,
        "field": frames(rows, "field", data.get("field_p95_ms")),
        "battle": frames(rows, "battle", data.get("battle_p95_ms")),
        "pssSamples": len(values), "pssPeakMiB": round(max(values), 2),
        "pssMedianMiB": round(median(values), 2), "pssBelow500": max(values) < 500,
        "pssBelow450": max(values) < 450,
        "pssFirst10MedianMiB": round(median(values[:10]), 2),
        "pssLast10MedianMiB": round(median(values[-10:]), 2),
        "pssLateDeltaMiB": round(median(values[-10:]) - median(values[10:20]), 2),
        "postCleanupNodes": [min(r["nodes"] for r in rows), max(r["nodes"] for r in rows)],
        "postCleanupOrphansMax": max(r["orphans"] for r in rows),
        "postCleanupStaticDeltaMiB": round((rows[-1]["static_bytes"] - rows[1]["static_bytes"]) / MIB, 2),
        "postCleanupTextureDeltaMiB": round((rows[-1]["texture_bytes"] - rows[1]["texture_bytes"]) / MIB, 2),
        "mapFirstReadyMs": round(rows[0]["map_ready_ms"], 1),
        "mapReadyMedianMs": round(median(r["map_ready_ms"] for r in rows), 1),
        "battleReadyMedianMs": round(median(r["battle_ready_ms"] for r in rows), 1),
    }


def check_2d_resources(memory):
    stages = ("initial", "world_script", "battle_0", "battle_1", "battle_2",
              "after_battles", "sheets_32", "sheets_64", "sheets_96")
    require(memory["move_png_total"] > 0 and all(memory[key]["move_png_cached"] == 0 for key in stages),
            "Unexpected 3D art in 2D")
    # Older captures have neither metadata field. Reject partially instrumented captures.
    fields = ("models_cached", "attachments_cached")
    if any(field in memory[key] for key in stages for field in fields):
        require(all(memory[key].get(field) is False for key in stages for field in fields),
                "Unexpected 3D metadata in 2D or incomplete measurements")


def bag_timings(stalls):
    rows = [stalls[f"bag_{i}"] for i in range(3)]
    for row in rows:
        require(0 <= row["over_50ms"] <= row["frames"] and
                (row["over_50ms"] > 0) == (row["max_us"] > 50000), "Invalid bag stall count")
    result = {"peakMs": max(r["max_us"] for r in rows) / 1000,
              "over50": sum(r["over_50ms"] for r in rows)}
    for key in ("unchanged", "quantity", "reorder"):
        elapsed = stalls[f"{key}_bag_us"]
        require(math.isfinite(elapsed) and elapsed > 0, "Invalid bag refresh timing")
        result[key + "Ms"] = elapsed / 1000
    return result


def analyze(folder, reference, include_soak):
    def read(name):
        return json.loads((folder / name / "result.json").read_text())

    memory, crowd, stalls = map(read, ("memory", "crowd", "stalls"))
    require(memory["cohort"] == reference["memoryCohort"] and stalls["cohort"] == reference["stallCohort"],
            "Sprite cohorts changed. Re-establish the reference before comparing")
    check_2d_resources(memory)
    profiles = read("profiles")
    require(not profiles["failures"] and set(profiles["profiles"]) == {"performance", "balanced", "quality", "ultra"},
            "Missing quality profiles")
    limit = profiles["profiles"][profiles["recommended"]]["cache_mib"]
    require(all(memory[f"sheets_{n}"]["sprite_cache"]["estimatedRGBABytes"] <= limit * MIB
                for n in (32, 64, 96)), "Sprite budget exceeded")
    require(stalls.get("fps_limit") == 30, "Reference expects 30 FPS stalls")
    require(len(stalls["battle_sheet_ready_us"]) == 3 and len(stalls["sprite_total_us"]) == 6
            and all(stalls[f"bag_{i}"]["first_15_us"] > 0 for i in range(3)), "Missing readiness timings")
    current = metrics(memory, crowd, stalls)
    current.update(interface_metrics(read("interface")))
    result = {"gpu": memory["gpu"], "metrics": current}
    if "reorder_bag_us" in stalls:
        require(memory.get("deferred_art") is True, "Missing Android battle art check")
        result["bag"] = bag_timings(stalls)
    advice = read("advice")
    device = advice["device"]
    require(not advice["failures"] and device["gpu"] == memory["gpu"]
            and device["memory_mib"] == profiles["memory_mib"], "Inconsistent device advice")
    result["device"] = {key: device[key] for key in ("android_api", "screen_height", "screen_width", "driver")}
    if (result["device"] == reference["device"]
            and memory["gpu"] == reference["gpu"] and profiles["platform"] == "Android"
            and profiles["memory_mib"] == reference["memoryMiB"] and profiles["recommended"] == "performance"):
        require(current.keys() == reference["validation"].keys(), "Incomplete validation reference")
        for label in ("before", "optimized", "validation"):
            result[label] = compare(current, reference[label])
    else:
        result["incomparable"] = "Different device, GPU, memory or profile. Do not compare timings."
    if include_soak:
        detail = read("soak")
        require(detail["gpu"] == memory["gpu"], "Different soak renderer")
        result["soak"] = soak(detail, json.loads((folder / "soak/memory.json").read_text()))
        if "validation" in result:
            measured = soak_metrics(result["soak"])
            require(measured.keys() == reference["soak"].keys(), "Incomplete soak reference")
            result["soakComparison"] = compare(measured, reference["soak"])
    return result


def soak_metrics(sample):
    return {
        "field_load_ms": sample["mapReadyMedianMs"],
        "replay_load_ms": sample["battleReadyMedianMs"],
        "pss_median_mib": sample["pssMedianMiB"],
        "pss_peak_mib": sample["pssPeakMiB"],
    }


def review_reasons(result):
    issues = ["incomparable"] if "incomparable" in result else list(result["validation"]["repeat"])
    if result.get("bag", {}).get("over50"):
        issues.append("bag.peakMs")
    if "soak" in result:
        issues.extend(result.get("soakComparison", {}).get("repeat", []))
        sample = result["soak"]
        if not sample["pssBelow500"]:
            issues.append("pssPeakMiB")
        if sample["pssLateDeltaMiB"] > 32:
            issues.append("pssLateDeltaMiB")
        if sample["postCleanupOrphansMax"] > 0:
            issues.append("postCleanupOrphansMax")
        for key in ("postCleanupStaticDeltaMiB", "postCleanupTextureDeltaMiB"):
            if sample[key] > 8:
                issues.append(key)
        for scene in ("field", "battle"):
            if sample[scene]["fps"] < 29.5 or sample[scene]["p95UpperMs"] > 34:
                issues.append(scene)
    return issues


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--reference", type=Path, default=REFERENCE)
    workload = parser.add_mutually_exclusive_group()
    workload.add_argument("--soak", action="store_true")
    workload.add_argument("--world", action="store_true", help="Analyze the standalone city and HUD run")
    parser.add_argument("--strict", action="store_true", help="Exit 2 on review signals or missed soak targets")
    args = parser.parse_args()
    try:
        if args.world:
            result = world_metrics(json.loads((args.folder / "world/result.json").read_text()))
        else:
            result = analyze(args.folder, json.loads(args.reference.read_text()), args.soak)
            result["review"] = review_reasons(result)
    except (OSError, KeyError, IndexError, TypeError, ValueError, ZeroDivisionError) as error:
        parser.exit(1, f"Invalid benchmark input: {error}\n")
    print(json.dumps(result, indent=2))
    if args.strict and result["review"]:
        raise SystemExit(2)
