"""Reproducible offline Android validation. One fresh process per scenario."""
import argparse
import base64
import json
import os
from pathlib import Path
import re
import subprocess
import time

ROOT = Path(__file__).resolve().parents[1]
RELEASE_WORLDS = {"worldrelease": "world_short_v1", "worldsoak": "world_2d_v1", "worldidle": "world_idle_v1"}
CASES = {
    "memory": "android_memory_benchmark_check",
    "crowd": "android_crowd_benchmark_check",
    "stalls": "android_frame_stall_check",
    "transitions": "android_map_overlap_check",
    "interface": "android_interface_check",
    "profiles": "android_profile_check",
    "advice": "android_hardware_advice_check",
    "arena-quality": "android_arena_quality_check",
    "model-memory": "android_model_memory_check",
    "move-budget": "android_move_budget_check",
    "session": "android_session_check",
    "field": "android_field_session_check",
    "world": "android_world_benchmark_check",
    "soak": "android_field_soak_check",
}


def captures(case):
    if case == "world":
        for name in ("city", "battle", "hints"):
            yield "android-world-" + name, name
    if case == "field":
        yield "android-field-report", "report"
    if case == "profiles":
        for prefix in ("", "field-"):
            for name in ("performance", "balanced", "quality", "ultra"):
                yield f"android-profiles-{prefix}{name}", prefix + name
    if case == "arena-quality":
        for arena in ("cave", "sea", "stadium"):
            for preset in ("low", "ultra"):
                name = f"arena-{arena}_{preset}"
                yield name, name


def memory_sample(adb, pid, elapsed, *, breakdown=False):
    memory = adb("shell", "dumpsys", "meminfo", pid).decode()
    pss = re.search(r"TOTAL PSS:\s+(\d+)", memory)
    swap = re.search(r"TOTAL SWAP PSS:\s+(\d+)", memory)
    if not pss:
        raise RuntimeError("Missing Android PSS measurement")
    sample = dict(seconds=elapsed, pssKiB=int(pss[1]), swapKiB=int(swap[1]) if swap else None)
    if breakdown:
        # App Summary groups PSS differently from the detailed heap table.
        # Keep the first column only. Unknown on Android 13 is RSS-only.
        summary = memory.partition("App Summary")[2].partition("TOTAL PSS:")[0]
        fields = re.findall(r"^[ \t]*(Java Heap|Native Heap|Code|Stack|Graphics|Private Other|System):[ \t]+(\d+)",
                            summary, re.MULTILINE)
        if fields:
            sample["appPssKiB"] = {name: int(value) for name, value in fields}
    return sample


def host_pressure(path=Path("/proc/pressure/memory")):
    """Linux PSI percentages over the previous ten seconds, if available."""
    try:
        values = dict(re.findall(r"^(some|full) avg10=([0-9.]+)", path.read_text(), re.M))
        return {key: float(values[key]) for key in ("some", "full")}
    except (OSError, KeyError, ValueError):
        return None


def prepare_debug_case(adb, package, case, stalls_fps, probe, world_soak):
    adb("shell", f"run-as {package} mkdir -p files")
    adb("shell", f"run-as {package} sh -c 'echo {case} > files/validation-case.txt'")
    if case == "soak":
        marker = ["touch"] if probe else ["rm", "-f"]
        adb("shell", "run-as", package, *marker, "files/validation-quick")
    if case == "world":
        mode = ("probe" if probe else "soak") if world_soak else "short"
        adb("shell", f"run-as {package} sh -c 'echo {mode} > files/validation-world-mode.txt'")
    if case == "stalls":
        adb("shell", f"run-as {package} sh -c 'echo {stalls_fps} > files/validation-fps.txt'")
    # A previous launch may have left results on this isolated debug package.
    outputs = ["android-validation-results.json", f"android-{case}-details.json"]
    outputs.extend(f"{src}.png" for src, _ in captures(case))
    adb("shell", "run-as", package, "rm", "-f", *("files/" + item for item in outputs))


def release_world_package(args):
    if args.world_soak:
        return "worldsoak"
    return "worldidle" if args.world_idle else "worldrelease"


def release_world_result(log, *, workload="world_short_v1"):
    """Reassemble only the fixed offline benchmark emitted by this process."""
    parts = re.findall(r"WORLD_RESULT (\d+) (\d+) ([A-Za-z0-9+/=]+)", log)
    if not parts:
        raise RuntimeError("Missing world release report")
    total = int(parts[0][1])
    encoded = bytearray()
    for offset, size, chunk in parts:
        if int(offset) != len(encoded) or int(size) != total:
            raise RuntimeError("Out-of-order world release report")
        encoded.extend(chunk.encode("ascii"))
    if len(encoded) != total:
        raise RuntimeError("Incomplete world release report")
    detail = base64.b64decode(encoded, validate=True)
    data = json.loads(detail)
    if (workload not in RELEASE_WORLDS.values() or data.get("template") != "release"
            or data.get("workload") != workload or data.get("failed") is not False):
        raise RuntimeError("Unexpected world release report")
    return detail


def run_case(adb, package, case, output, stalls_fps, probe=False, startup_memory=False, world_soak=False):
    release = RELEASE_WORLDS.get(package.rsplit(".", 1)[-1])
    if release and (case != "world" or probe or (release == "world_2d_v1") != world_soak
                    or (release != "world_short_v1" and startup_memory)):
        raise ValueError("Release QA requires the matching dedicated world package")
    folder = output / case
    folder.mkdir()
    adb("shell", "am", "force-stop", package)
    if not release:
        prepare_debug_case(adb, package, case, stalls_fps, probe, world_soak)
    started = time.monotonic()
    adb("shell", "am", "start", "-a", "android.intent.action.MAIN",
        "-c", "android.intent.category.LAUNCHER", "-p", package)
    pid = ""
    for _ in range(20):
        pid = adb("shell", "pidof", package, check=False).decode().strip()
        if pid.isdigit():
            break
        time.sleep(1)
    if not pid.isdigit():
        raise RuntimeError(f"{case}: no process")
    print(case, "pid", pid, flush=True)
    samples = []
    startup_marker = "WORLD_SAMPLE city " if case == "world" else "SESSION_LIVE"
    next_sample = 10
    resumed = False
    long_run = case == "soak" or world_soak
    pressure = []
    timeout = 3000 if long_run else 480
    while time.monotonic() - started < timeout:
        elapsed = round(time.monotonic() - started, 2)
        if long_run:
            pressure.append(dict(seconds=elapsed, unix=time.time(), memory=host_pressure()))
            (folder / "host.json").write_text(json.dumps(pressure, indent=2))
        log = adb("logcat", "-d", "--pid=" + pid, "-s", "godot").decode(errors="replace")
        (folder / "runtime.log").write_text(log)
        if "ERROR:" in log or "SCRIPT ERROR" in log:
            raise RuntimeError(f"{case}: engine error, see {folder}/runtime.log")
        # Optional high-frequency sampling adds overhead. Keep it separate
        # from regular frame timings and from the 30-minute soak.
        if startup_memory:
            if startup_marker not in log:
                if "BATTLE_ENTRY_WEB_QA_COMPLETE" in log:
                    raise RuntimeError("Missing startup marker")
                sample = memory_sample(adb, pid, elapsed, breakdown=case == "world")
                if case == "world":
                    # The last marker preceding dumpsys is an approximate phase.
                    stages = re.findall(r"WORLD_LOADING (\w+) ", log)
                    sample.update(stage=stages[-1] if stages else "startup", host=host_pressure())
                samples.append(sample)
                (folder / "startup.json").write_text(json.dumps(samples, indent=2))
                time.sleep(0.2)
                continue
            if not samples:
                raise RuntimeError("No startup samples")
            print("startup PSS MiB", round(max(s["pssKiB"] for s in samples) / 1024, 2), flush=True)
            startup_memory = False
        if case in ("session", "field") and "SESSION_LIVE" in log and not resumed:
            focus = adb("shell", "dumpsys", "window").decode(errors="replace")
            if not any("mCurrentFocus" in line and package in line for line in focus.splitlines()):
                raise RuntimeError("Test package does not have focus")
            adb("shell", "input", "keyevent", "KEYCODE_HOME")
            time.sleep(3)
            adb("shell", "am", "start", "-a", "android.intent.action.MAIN",
                "-c", "android.intent.category.LAUNCHER", "-p", package)
            if adb("shell", "pidof", package).decode().strip() != pid:
                raise RuntimeError("Process restarted on resume")
            resumed = True
            print("session resumed", pid, flush=True)
        if "BATTLE_ENTRY_WEB_QA_COMPLETE" in log:
            if case in ("session", "field") and not resumed:
                raise RuntimeError("Missing background/resume check")
            if release:
                complete = re.findall(r"BATTLE_ENTRY_WEB_QA_COMPLETE (\{[^\n]*\})", log)
                if len(complete) != 1:
                    raise RuntimeError("Missing or ambiguous release completion")
                result = json.loads(complete[0])
            else:
                result = json.loads(adb("exec-out", "run-as", package, "cat", "files/android-validation-results.json"))
            if result != {CASES[case] + ".gd": 0}:
                raise RuntimeError(f"{case}: failed {result}")
            detail = (release_world_result(log, workload=release) if release else
                      adb("exec-out", "run-as", package, "cat", f"files/android-{case}-details.json"))
            data = json.loads(detail)
            if world_soak and data.get("workload") != ("probe" if probe else "world_2d_v1"):
                raise RuntimeError("Unexpected world workload, check the installed APK")
            if data.get("failures") or data.get("failed"):
                raise RuntimeError(f"{case}: failed checks")
            for source, dest in (() if release else captures(case)):
                png = adb("exec-out", "run-as", package, "cat", f"files/{source}.png")
                if not png.startswith(b"\x89PNG\r\n\x1a\n"):
                    raise RuntimeError(f"Invalid capture for {source}")
                (folder / f"{dest}.png").write_bytes(png)
            (folder / "result.json").write_bytes(detail)
            print(case, "complete", elapsed, flush=True)
            return
        if adb("shell", "pidof", package, check=False).decode().strip() != pid:
            raise RuntimeError(f"{case}: process stopped or restarted")
        if long_run and elapsed >= next_sample:
            samples.append(memory_sample(adb, pid, elapsed))
            (folder / "memory.json").write_text(json.dumps(samples, indent=2))
            next_sample += 5 if probe else 30
            cycles = log.count("WORLD_ENTRY " if world_soak else "FIELD_CYCLE")
            print(case, elapsed, "cycles", cycles, "PSS MiB", round(samples[-1]["pssKiB"] / 1024, 1),
                  "swap KiB", samples[-1]["swapKiB"], "host", pressure[-1]["memory"], flush=True)
        time.sleep(5 if long_run else 2)
    raise TimeoutError(case)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--serial", required=True)
    parser.add_argument("--avd", required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--soak-probe", action="store_true", help="Two short diagnostic cycles, excluded from validation")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--world-soak", action="store_true", help="30 minutes with the full city and HUD")
    mode.add_argument("--world-idle", action="store_true", help="Compare active, idle and wake CPU time")
    parser.add_argument("--android-world-release", action="store_true", help="Run the separate offline release QA package")
    parser.add_argument("--startup-memory", action="store_true", help="Profile field or world startup in a separate run")
    parser.add_argument("--stalls-fps", type=int, choices=(30, 60), default=30)
    parser.add_argument("cases", choices=CASES, nargs="+")
    args = parser.parse_args()
    if args.world_idle and (not args.android_world_release or args.startup_memory):
        parser.error("--world-idle requires --android-world-release without --startup-memory")
    if args.android_world_release and (args.cases != ["world"] or args.soak_probe):
        parser.error("--android-world-release requires the world case without probes")
    if args.world_soak and (args.cases != ["world"] or args.startup_memory):
        parser.error("--world-soak requires a dedicated world run without --startup-memory")
    if args.startup_memory and args.cases not in (["field"], ["world"]):
        parser.error("--startup-memory requires a dedicated field or world run")
    slot = ROOT.parent.name
    if not re.fullmatch("slot-[abc]", slot) or os.getenv("POKEAETHER_SLOT") != slot:
        parser.error("Use slot-env in the assigned worktree")
    if not re.fullmatch(r"emulator-\d+", args.serial):
        parser.error("Only a dedicated Android emulator is supported")

    def adb(*command, check=True):
        return subprocess.run(["adb", "-s", args.serial, *command], check=check, timeout=30, stdout=subprocess.PIPE).stdout

    package = "com.pokeaether.validation." + slot.replace("-", "_")
    if args.android_world_release:
        package += "." + release_world_package(args)
    if len(set(args.cases)) != len(args.cases) or any((args.output / c).exists() for c in args.cases):
        parser.error("Use a fresh output directory for each repetition")
    if adb("emu", "avd", "name").decode().splitlines()[:1] != [args.avd]:
        parser.error("Unexpected emulator")
    if not adb("shell", "pm", "path", package).startswith(b"package:"):
        parser.error("Install the offline validation APK first")
    if b"android.permission.INTERNET" in adb("shell", "dumpsys", "package", package):
        parser.error("Validation APK must be offline")
    args.output.mkdir(parents=True, exist_ok=True)
    for case in args.cases:
        try:
            run_case(adb, package, case, args.output, args.stalls_fps, args.soak_probe, args.startup_memory,
                     args.world_soak)
        finally:
            adb("shell", "am", "force-stop", package)


if __name__ == "__main__":
    main()
