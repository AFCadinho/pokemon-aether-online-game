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


def world_startup(samples):
    """Keep simultaneous values from the highest sampled PSS, never add category maxima."""
    require(samples and all(type(row["pssKiB"]) is int and row["pssKiB"] > 0 for row in samples),
            "Invalid world startup PSS")
    peak = max(samples, key=lambda row: row["pssKiB"])
    result = dict(samples=len(samples), seconds=peak["seconds"], stage=peak.get("stage"),
                  pssMiB=round(peak["pssKiB"] / 1024, 2))
    if peak.get("swapKiB") is not None:
        result["swapMiB"] = round(peak["swapKiB"] / 1024, 2)
    if "appPssKiB" in peak:
        categories = peak["appPssKiB"]
        require(isinstance(categories, dict) and all(type(v) is int and v >= 0 for v in categories.values()),
                "Invalid Android App Summary")
        result["appPssMiB"] = {name: round(value / 1024, 2) for name, value in categories.items()}
    return result


def _check_memory_samples(samples, expected, name):
    require(isinstance(samples, list) and len(samples) == len(expected), f"Incomplete {name} samples")
    for row, step in zip(samples, expected):
        require(isinstance(row, dict) and row.get("step") == step, f"Unexpected {name} sample order")
        for key in ("pssKiB", "nodes", "resources", "textureBytes"):
            value = row.get(key)
            require(type(value) in (int, float) and math.isfinite(value) and value > 0 and int(value) == value,
                    f"Invalid {name} counter")


def pvp_memory_metrics(samples, menus):
    """Keep the later, offline section checks separate from the timed menu path."""
    steps = ("prepared", "extraBase", "ranked", "sparring", "repeat")
    _check_memory_samples(samples, steps, "PvP")
    by_step = {row["step"]: row for row in menus}
    before = by_step["pc.reclose"]

    def relative(row, base):
        return dict(extraNodes=row["nodes"] - base["nodes"],
                    pssMiB=round(row["pssKiB"] / 1024, 2),
                    deltaMiB=round((row["pssKiB"] - base["pssKiB"]) / 1024, 2))

    result = dict(prepared=relative(samples[0], before),
                  tournaments=relative(by_step["pvp.open"], before),
                  casual=relative(by_step["pvp.reopen"], before),
                  retained=relative(by_step["pvp.reclose"], before))
    for row in samples[1:]:
        result[row["step"]] = relative(row, samples[1])
    return result


def bag_metrics(samples, menus):
    """Separate the shell from the cards and give the larger run its own baseline."""
    limits = dict(shell=0, top=60, bottom=60, back=60, largeBase=0, largeTop=240, largeBottom=240, largeClose=0)
    _check_memory_samples(samples, limits, "bag")
    base = next(row for row in menus if row["step"] == "pvp.reclose")
    result = {}
    for row in samples:
        step = row["step"]
        icons = row.get("icons")
        limit = limits[step]
        require(type(icons) is int and (1 <= icons <= min(limit, row["nodes"]) if limit else icons == 0),
                "Invalid bag icon count")
        if step == "largeBase":
            base = row
        result[step] = dict(icons=icons, extraNodes=row["nodes"] - base["nodes"],
                            pssMiB=round(row["pssKiB"] / 1024, 2),
                            deltaMiB=round((row["pssKiB"] - base["pssKiB"]) / 1024, 2))
        if step == "shell":
            base = row
    return result


def menu_metrics(samples):
    """Measure each panel relative to the preceding closed panel, including negative deltas."""
    panels = ("settings", "map", "pc", "pvp", "bag", "dex")
    phases = ("open", "close", "reopen", "reclose")
    expected = ["base", "chat"] + [f"{panel}.{phase}" for panel in panels for phase in phases]
    _check_memory_samples(samples, expected, "menu")

    def delta(row, before):
        return dict(pssMiB=round((row["pssKiB"] - before["pssKiB"]) / 1024, 2),
                    textureMiB=round((row["textureBytes"] - before["textureBytes"]) / MIB, 2),
                    nodes=row["nodes"] - before["nodes"], resources=row["resources"] - before["resources"])

    peak = max(samples, key=lambda row: row["pssKiB"])
    result = dict(peakStep=peak["step"], peakMiB=round(peak["pssKiB"] / 1024, 2),
                  finalMiB=round(samples[-1]["pssKiB"] / 1024, 2),
                  total=delta(samples[-1], samples[0]), chat=delta(samples[1], samples[0]), panels={})
    before = samples[1]
    for index, panel in enumerate(panels):
        start = 2 + index * len(phases)
        opened, closed, reopened, reclosed = samples[start:start + len(phases)]
        result["panels"][panel] = dict(open=delta(opened, before), closed=delta(closed, before),
                                        reopen=delta(reopened, closed), secondClose=delta(reclosed, closed),
                                        retained=delta(reclosed, before))
        before = reclosed
    return result


def chat_metrics(samples, base):
    """Compare equal live history lengths, including the cost of scrolling back."""
    steps = ("system", "mixed1", "mixed2", "top")
    require(isinstance(samples, list) and len(samples) == len(steps), "Incomplete chat samples")
    result = {}
    for row, step in zip(samples, steps):
        require(isinstance(row, dict) and row.get("step") == step, "Unexpected chat sample order")
        for key in ("labels", "nodes", "pssKiB"):
            value = row.get(key)
            require(type(value) in (int, float) and math.isfinite(value) and value > 0 and int(value) == value,
                    "Invalid chat counter")
        require(row["labels"] <= row["nodes"], "Invalid chat label count")
        result[step] = dict(labels=row["labels"], extraNodes=row["nodes"] - base["nodes"],
                            pssMiB=round(row["pssKiB"] / 1024, 2),
                            deltaMiB=round((row["pssKiB"] - base["pssKiB"]) / 1024, 2))
    return result


def world_metrics(data, *, endurance=False):
    rows = data["entries"]
    count = 30 if endurance else 3
    require(data["avatars"] == 25 and not data["failed"] and len(rows) == count,
            "Incomplete city or replay coverage")
    require(all(row["battle"]["advanced"] and 0 < row["readyMs"] <= row["drawMs"]
                and all(row[name]["durationMs"] >= 5000 for name in ("city", "battle")) for row in rows)
            and data["hints"]["durationMs"] >= 5000, "Invalid city, replay or hint timing")
    pss = data["pssMiB"]
    labels = {"scene", "city"} | {f"{kind}{i}" for i in range(count) for kind in ("battle", "return")}
    # Older captures end before opening the PvP room.
    require(set(pss) in (labels, labels | {"pvp"})
            and all(math.isfinite(value) and value > 0 for value in pss.values()), "Missing world PSS")
    result = {key: frames(rows, key, data[key + "P95Ms"] if endurance else None) for key in ("city", "battle")}
    if "template" in data:
        require(data["template"] in ("debug", "release"), "Unknown engine template")
        result["template"] = data["template"]
    result.update(hints=frames([data], "hints"), pssPeakMiB=round(max(pss.values()), 2),
                  readyMedianMs=median(row["readyMs"] for row in rows),
                  drawMedianMs=median(row["drawMs"] for row in rows))
    if "pvp" in pss:
        result["pvpPssMiB"] = round(pss["pvp"], 2)
    if any("reveal" in row for row in rows):
        for row in rows:
            reveal = row.get("reveal")
            require(isinstance(reveal, dict)
                    and all(type(reveal.get(key)) in (int, float) and math.isfinite(reveal[key])
                            for key in ("firstMs", "fullMs"))
                    and row["drawMs"] <= reveal["firstMs"] <= reveal["fullMs"]
                    and type(reveal.get("frames")) is int and reveal["frames"] > 0,
                    "Invalid battle reveal timing")
        result["reveal"] = {
            "first": rows[0]["reveal"],
            "repeatMedian": {key: median(row["reveal"][key] for row in rows[1:])
                             for key in ("firstMs", "fullMs", "frames")},
        }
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
    if any("mountUs" in row for row in rows):
        # These steps are inside attach, not extra time on the way to the first frame.
        keys = ("prepare", "compose", "enterTree", "fit", "chat")
        for row in rows:
            parts = row.get("mountUs")
            require(isinstance(parts, dict) and set(parts) == set(keys)
                    and all(type(value) is int and value >= 0 for value in parts.values())
                    and 0 < sum(parts.values()) <= row.get("stagesUs", {}).get("attach", 0),
                    "Invalid battle mount steps")
        result["mountMs"] = {
            "first": {key: rows[0]["mountUs"][key] / 1000 for key in keys},
            "repeatMedian": {key: median(row["mountUs"][key] for row in rows[1:]) / 1000 for key in keys},
        }
    # Phase 15 recordings only have PSS. Keep them comparable with new runs.
    if "resources" in data:
        samples = data["resources"]
        require(set(samples) == set(pss), "Missing world resource samples")
        # A non-debug engine can return zero for both static allocation counters.
        # Treat only the complete all-zero pair as unavailable, never as a saving.
        no_static = data.get("template") == "release" and all(
            s["staticBytes"] == s["peakStaticBytes"] == 0 for s in samples.values())
        required = ["nodes", "resources", "textureBytes"]
        if not no_static:
            required.extend(["staticBytes", "peakStaticBytes"])
        for sample in samples.values():
            require(all(math.isfinite(sample[k]) and sample[k] > 0 for k in required)
                    and sample["peakStaticBytes"] >= sample["staticBytes"], "Invalid world resource counters")
        result["resources"] = {
            key: dict(nodes=int(s["nodes"]), resources=int(s["resources"]),
                      staticMiB=None if no_static else round(s["staticBytes"] / MIB, 2),
                      peakStaticMiB=None if no_static else round(s["peakStaticBytes"] / MIB, 2),
                      textureMiB=round(s["textureBytes"] / MIB, 2))
            for key, s in samples.items()
        }
    result["review"] = [key for key in ("city", "battle", "hints")
                        if result[key]["fps"] < 29.5 or result[key]["over100"]]
    if result["pssPeakMiB"] >= 500:
        result["review"].append("pssPeakMiB")
    if "menuSamples" in data:
        result["menus"] = menu_metrics(data["menuSamples"])
        if max(row["pssKiB"] for row in data["menuSamples"]) >= 500 * 1024:
            result["review"].append("menus.peakMiB")
    if "pvpSamples" in data:
        require("menuSamples" in data, "Missing PvP baseline")
        result["pvpMemory"] = pvp_memory_metrics(data["pvpSamples"], data["menuSamples"])
        if max(row["pssKiB"] for row in data["pvpSamples"]) >= 500 * 1024:
            result["review"].append("pvpMemory.pssMiB")
    if "bagSamples" in data:
        require("menuSamples" in data, "Missing bag baseline")
        result["bag"] = bag_metrics(data["bagSamples"], data["menuSamples"])
        if max(row["pssKiB"] for row in data["bagSamples"]) >= 500 * 1024:
            result["review"].append("bag.pssMiB")
    if "chatSamples" in data:
        require("menuSamples" in data, "Missing chat baseline")
        result["chat"] = chat_metrics(data["chatSamples"], data["menuSamples"][0])
        if max(row["pssKiB"] for row in data["chatSamples"]) >= 500 * 1024:
            result["review"].append("chat.pssMiB")
    if "pvpUs" in data:
        steps = data["pvpUs"]
        first = ("script", "build", "localize", "show", "draw")
        require(isinstance(steps, dict) and set(steps) == {*first, "menu", "menuDraw", "choiceMaxFrame", "reopen"}
                and all(type(v) is int and v >= 0 for v in steps.values()), "Invalid PvP timings")
        result["pvpMs"] = {key: value / 1000 for key, value in steps.items()}
        result["pvpMs"]["menuFirstDraw"] = (steps["menu"] + steps["menuDraw"]) / 1000
        result["pvpMs"]["firstDraw"] = sum(steps[key] for key in first) / 1000
        for key in ("menuFirstDraw", "choiceMaxFrame", "firstDraw", "reopen"):
            if result["pvpMs"][key] >= 100:
                result["review"].append("pvp." + key)
    if any(row["drawMs"] >= 100 for row in rows):
        result["review"].append("drawMs")
    return result


def world_run(folder):
    data = json.loads((folder / "result.json").read_text())
    report = world_metrics(data)
    startup = folder / "startup.json"
    if startup.is_file():
        report["startupPeak"] = world_startup(json.loads(startup.read_text()))
        if report["startupPeak"]["pssMiB"] >= 500:
            report["review"].append("startupPeak")
    return data, report


def compare_world_templates(folder):
    """Keep ADB startup sampling out of the ordinary frame and gameplay measurements."""
    groups = {name: {"startup": [], "play": []} for name in ("debug", "release")}
    config = None
    review = {}
    for path in sorted(folder.glob("*/world")):
        data, run = world_run(path)
        require(data["workload"] == "world_short_v1" and data["platform"] == "Android"
                and data["renderer"] == "mobile" and data["profile"] == "performance" and data["limit"] == 30,
                "Unexpected template comparison workload")
        observed = {k: data[k] for k in ("godot", "architecture", "renderer", "gpu", "viewport", "profile", "limit")}
        if config is None:
            config = observed
        require(observed == config, "Mismatched hardware, Godot or settings")
        group = groups[run["template"]]
        if "startupPeak" in run:
            group["startup"].append(dict(peakMiB=run["startupPeak"]["pssMiB"]))
        else:
            pss = data["pssMiB"]
            group["play"].append(dict(cityMiB=pss["city"], battlePeakMiB=max(pss[f"battle{i}"] for i in range(3)),
                                      pvpMiB=pss["pvp"], cityFps=run["city"]["fps"], battleFps=run["battle"]["fps"],
                                      loadMs=data["loadMs"], firstBattleMs=data["entries"][0]["drawMs"],
                                      repeatBattleMs=median(row["drawMs"] for row in data["entries"][1:]),
                                      pvpMs=run["pvpMs"]["firstDraw"]))
        if run["review"]:
            review[path.parent.name] = run["review"]

    result = dict(config=config, review=review)
    for mode in ("startup", "play"):
        debug, release = (groups[name][mode] for name in ("debug", "release"))
        require(debug and len(debug) == len(release), f"Need matching {mode} runs for both templates")
        result[mode] = {"runsPerTemplate": len(debug)}
        for key in debug[0]:
            before, after = (median(row[key] for row in runs) for runs in (debug, release))
            result[mode][key] = dict(debug=round(before, 2), release=round(after, 2), delta=round(after - before, 2))
    return result


def world_idle(data):
    """Compare process CPU time per wall second, not device energy."""
    require(data["workload"] == "world_idle_v1" and data["template"] == "release"
            and data["platform"] == "Android" and data["renderer"] == "mobile"
            and data["profile"] == "performance" and data["avatars"] == 25
            and data["limit"] == data["wakeLimit"] == 30 and data["failed"] is False
            and 60000 <= data["idleAfterMs"] <= 70000, "Invalid battery saver session")
    result = dict(idleAfterMs=data["idleAfterMs"], wakeLimit=data["wakeLimit"], review=[])
    rates = {}
    for key, limit in (("before", 30), ("idle", 15), ("after", 30)):
        row = data[key]
        require(row["limit"] == limit and 15000 <= row["durationMs"] < 16000
                and type(row["cpuMs"]) is int and row["cpuMs"] > 0, "Invalid battery saver window")
        metrics = frames([data], key)
        rates[key] = row["cpuMs"] * 1000 / row["durationMs"]
        metrics.update(cpuMsPerSecond=round(rates[key], 2))
        result[key] = metrics
        if abs(metrics["fps"] - limit) > 0.5 or metrics["over100"]:
            result["review"].append(key)
    baseline = (rates["before"] + rates["after"]) / 2
    result["cpuChangePercent"] = round(100 * (rates["idle"] / baseline - 1), 2)
    if rates["idle"] >= min(rates["before"], rates["after"]):
        result["review"].append("idleCpu")
    return result


def world_power(rows):
    """CPU time across all app threads can exceed one second per wall second."""
    for row in rows:
        power = row.get("power")
        require(type(row.get("cpuMs")) is int and row["cpuMs"] > 0
                and isinstance(power, dict) and type(power.get("saver")) is bool
                and type(power.get("thermal")) is int and -1 <= power["thermal"] <= 6,
                "Invalid world CPU or power sample")

    def cpu_per_second(start, end):
        begin = rows[start - 1]["elapsedMs"] if start else 0
        duration = rows[end - 1]["elapsedMs"] - begin
        return round(sum(r["cpuMs"] for r in rows[start:end]) * 1000 / duration, 2)

    thermal = [row["power"]["thermal"] for row in rows if row["power"]["thermal"] >= 0]
    return dict(cpuSeconds=sum(row["cpuMs"] for row in rows) / 1000,
                cpuMsPerSecond=cpu_per_second(0, len(rows)),
                first5CpuMsPerSecond=cpu_per_second(0, 5),
                last5CpuMsPerSecond=cpu_per_second(len(rows) - 5, len(rows)),
                thermalSamples=len(thermal), thermalMax=max(thermal, default=None),
                systemSaverSamples=sum(row["power"]["saver"] for row in rows))


def world_soak(data, samples, host):
    rows = data["entries"]
    require(data.get("workload") == "world_2d_v1" and data["platform"] == "Android"
            and data["renderer"] == "mobile" and data["profile"] == "performance" and data["limit"] == 30,
            "Unexpected world endurance configuration")
    require(len(rows) == 30 and all(
        row["avatars"] == 25 and row["limit"] == 30 and "stagesUs" in row
        and row["city"]["durationMs"] >= 45000 and row["battle"]["durationMs"] >= 15000
        and all(0 < row[key]["peakEndUnix"] < math.inf for key in ("city", "battle"))
        and row["elapsedMs"] - prev["elapsedMs"] + .001 >= (
            row["city"]["durationMs"] + row["drawMs"] + row["battle"]["durationMs"])
        for prev, row in zip([{"elapsedMs": 0}] + rows, rows)), "Incomplete 30-minute world test")
    result = world_metrics(data, endurance=True)
    if any("cpuMs" in row or "power" in row for row in rows):
        result["power"] = world_power(rows)
    elapsed = rows[-1]["elapsedMs"] / 1000
    result["elapsedSeconds"] = round(elapsed, 2)
    result["firstDrawMs"] = rows[0]["drawMs"]
    result["repeatDrawMedianMs"] = median(row["drawMs"] for row in rows[1:])
    result["adb"] = memory_metrics(samples, elapsed)
    if not result["adb"]["pssBelow500"] and "pssPeakMiB" not in result["review"]:
        result["review"].append("adbPssPeakMiB")

    # Compare like-for-like checkpoints after the battle has been released.
    returns = [data["resources"][f"return{i}"] for i in range(len(rows))]
    result["returns"] = {}
    for key in ("pssMiB", "staticBytes", "textureBytes", "nodes", "resources", "orphans"):
        # world_metrics validates that both release-only zero counters agree
        # throughout the run. Missing static allocation data is not a saving.
        if key == "staticBytes" and result["resources"]["return0"]["staticMiB"] is None:
            result["returns"]["staticMiB"] = None
            continue
        values = ([data["pssMiB"][f"return{i}"] for i in range(len(rows))]
                  if key == "pssMiB" else [entry[key] for entry in returns])
        require(all(math.isfinite(v) and v >= 0 for v in values), "Invalid return counters")
        if key.endswith("Bytes"):
            key = key[:-5] + "MiB"
            values = [v / MIB for v in values]
        early, late = median(values[:5]), median(values[-5:])
        result["returns"][key] = dict(first5=round(early, 2), last5=round(late, 2),
                                      delta=round(late - early, 2), peak=round(max(values), 2))
        if key in ("nodes", "resources"):
            blocks = [median(values[i:i + 5]) for i in range(0, len(values), 5)]
            result["returns"][key]["blockMedians"] = blocks
            if all(a < b for a, b in zip(blocks, blocks[1:])):
                result["review"].append("growth." + key)
    for key, threshold in (("orphans", 0), ("staticMiB", 8), ("textureMiB", 8), ("pssMiB", 20)):
        if result["returns"][key] is not None and result["returns"][key]["delta"] > threshold:
            result["review"].append("growth." + key)
    for key in ("city", "battle"):
        result[key]["first5Fps"] = frames(rows[:5], key)["fps"]
        result[key]["last5Fps"] = frames(rows[-5:], key)["fps"]
        worst = max(range(len(rows)), key=lambda i: rows[i][key]["maxFrameMs"])
        result[key].update(worstCycle=worst + 1, worstFrameEndUnix=rows[worst][key]["peakEndUnix"])
    observed = [s for s in host if s.get("memory") is not None]
    gaps = [b["seconds"] - a["seconds"] for a, b in zip(observed, observed[1:])]
    covered = (bool(observed) and 0 <= observed[0]["seconds"] < 15 and observed[-1]["seconds"] >= elapsed - 15
               and all(0 < gap <= 15 for gap in gaps))
    result["host"] = dict(samples=len(observed), covered=covered, maxGapSeconds=round(max(gaps), 2) if gaps else None)
    if not covered:
        result["review"].append("hostCoverage")
    if observed:
        pressure = [s["memory"]["full"] for s in observed]
        require(all(0 <= p <= 100 for p in pressure), "Invalid host pressure")
        result["host"].update(fullAvg10Median=round(median(pressure), 2), fullAvg10Max=max(pressure))
    return result


def memory_metrics(samples, elapsed):
    require(len(samples) >= 55 and samples[-1]["seconds"] >= elapsed - 45
            and 0 <= samples[0]["seconds"] < 45 and all(0 < b["seconds"] - a["seconds"] <= 45 for a, b in zip(samples, samples[1:]))
            and all(s["pssKiB"] > 0 and math.isfinite(s["pssKiB"]) for s in samples), "Incomplete PSS coverage")
    values = [s["pssKiB"] / 1024 for s in samples]
    swap = [s["swapKiB"] / 1024 for s in samples if s.get("swapKiB") is not None]
    return {
        "swapPssPeakMiB": round(max(swap), 2) if swap else None,
        "pssSamples": len(values), "pssPeakMiB": round(max(values), 2),
        "pssMedianMiB": round(median(values), 2), "pssBelow500": max(values) < 500,
        "pssBelow450": max(values) < 450,
        "pssFirst10MedianMiB": round(median(values[:10]), 2),
        "pssLast10MedianMiB": round(median(values[-10:]), 2),
        "pssLateDeltaMiB": round(median(values[-10:]) - median(values[10:20]), 2),
    }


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
    return {
        "elapsedSeconds": round(rows[-1]["elapsed_ms"] / 1000, 2),
        **memory_metrics(samples, rows[-1]["elapsed_ms"] / 1000),
        "field": frames(rows, "field", data.get("field_p95_ms")),
        "battle": frames(rows, "battle", data.get("battle_p95_ms")),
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
    workload.add_argument("--world-templates", action="store_true", help="Compare debug and release across child world runs")
    workload.add_argument("--world-soak", action="store_true", help="Analyze the 30-minute city and HUD run")
    workload.add_argument("--world-idle", action="store_true", help="Analyze the battery saver city run")
    parser.add_argument("--strict", action="store_true", help="Exit 2 on review signals or missed soak targets")
    args = parser.parse_args()
    try:
        if args.world_soak:
            result = world_soak(*(json.loads((args.folder / "world" / name).read_text())
                                  for name in ("result.json", "memory.json", "host.json")))
        elif args.world_idle:
            result = world_idle(json.loads((args.folder / "world/result.json").read_text()))
        elif args.world:
            _, result = world_run(args.folder / "world")
        elif args.world_templates:
            result = compare_world_templates(args.folder)
        else:
            result = analyze(args.folder, json.loads(args.reference.read_text()), args.soak)
            result["review"] = review_reasons(result)
    except (OSError, KeyError, IndexError, TypeError, ValueError, ZeroDivisionError) as error:
        parser.exit(1, f"Invalid benchmark input: {error}\n")
    print(json.dumps(result, indent=2))
    if args.strict and result["review"]:
        raise SystemExit(2)
