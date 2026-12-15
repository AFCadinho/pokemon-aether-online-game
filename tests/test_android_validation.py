import base64
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

from tools.performance.android_validation import (
    REFERENCE, analyze, bag_timings, check_2d_resources, compare, frames, interface_metrics, review_reasons, soak, world_metrics,
    compare_world_templates, world_idle, world_soak, world_startup,
)
from tools.run_android_validation import CASES, host_pressure, memory_sample, release_world_result, run_case


def window(seconds, fps=30):
    count = seconds * fps
    return dict(frameCount=count, durationMs=seconds * 1000, over50MsFrames=0,
                over100MsFrames=0, maxFrameMs=34, histogram=[0, 0, 0, 0, count, 0, 0, 0, 0, 0])


def fixture():
    rows = [dict(map=("cerulean_city", "pewter_city")[i % 2], field=window(45), battle=window(15),
                 elapsed_ms=(i + 1) * 60000, orphans=0, nodes=100, static_bytes=1048576, texture_bytes=524288,
                 map_ready_ms=420, battle_ready_ms=75) for i in range(30)]
    samples = [dict(seconds=i * 30 + 10, pssKiB=480 * 1024) for i in range(60)]
    return dict(platform="Android", renderer="mobile", profile="performance", limit=30, avatars=25,
                workload="2d_replay_v1", cycles=rows, failed=False), samples


class AndroidValidationTests(unittest.TestCase):
    def test_world_release_rejects_other_suites_platforms_and_probes_before_launch(self):
        exporter = "tools/export_battle_entry_web_qa.py"
        runner = "tools/run_android_validation.py"
        for script, args in (
            (exporter, ["--suite", "android-validation", "--platform", "web", "--architecture", "x86_64"]),
            (exporter, ["--suite", "android-validation", "--platform", "android", "--architecture", "arm64-v8a"]),
            (exporter, ["--suite", "android-memory", "--platform", "android", "--architecture", "x86_64"]),
            (runner, ["--serial", "emulator-5554", "--avd", "local", "--world-soak", "--soak-probe", "world"]),
            (runner, ["--serial", "emulator-5554", "--avd", "local", "field"]),
        ):
            with self.subTest(script=script, args=args), tempfile.TemporaryDirectory() as output:
                cmd = [sys.executable, script, "--android-world-release", "--output", output, *args]
                result = subprocess.run(cmd, capture_output=True, text=True)
                self.assertEqual(result.returncode, 2)
                self.assertIn("error: --android-world-release requires", result.stderr)

    def test_world_release_reads_only_the_short_offline_case_without_debug_access(self):
        data = {"template": "release", "workload": "world_short_v1", "failed": False}
        payload = base64.b64encode(json.dumps(data).encode()).decode()
        parts = [f"godot : WORLD_RESULT {i} {len(payload)} {payload[i:i + 32]}" for i in range(0, len(payload), 32)]
        log = "\n".join(parts)
        completion = json.dumps({CASES["world"] + ".gd": 0})

        def adb(*args, **kwargs):
            self.assertNotIn("run-as", " ".join(args))
            if args[:2] == ("shell", "pidof"):
                return b"123"
            if args[0] == "logcat":
                return f"{log}\ngodot : BATTLE_ENTRY_WEB_QA_COMPLETE {completion}\n".encode()
            return b""

        with tempfile.TemporaryDirectory() as folder:
            run_case(adb, "qa.worldrelease", "world", Path(folder), 30)
            self.assertEqual(json.loads((Path(folder) / "world/result.json").read_text()), data)
            for case, soak in (("field", False), ("world", True)):
                with self.assertRaises(ValueError):
                    run_case(adb, "qa.worldrelease", case, Path(folder), 30, world_soak=soak)
        for bad in ("", parts[0], log + "\n" + log, "\n".join(reversed(parts))):
            with self.assertRaises(RuntimeError):
                release_world_result(bad)
        for changes in ({"template": "debug"}, {"workload": "probe"}, {"failed": True}):
            wrong = base64.b64encode(json.dumps(data | changes).encode()).decode()
            with self.assertRaises(RuntimeError):
                release_world_result(f"WORLD_RESULT 0 {len(wrong)} {wrong}")

    def test_dedicated_release_cases_require_the_matching_report(self):
        for suffix, workload in (("worldsoak", "world_2d_v1"), ("worldidle", "world_idle_v1")):
            data = dict(template="release", workload=workload, failed=False)
            payload = base64.b64encode(json.dumps(data).encode()).decode()
            completion = json.dumps({CASES["world"] + ".gd": 0})
            log = f"WORLD_RESULT 0 {len(payload)} {payload}\nBATTLE_ENTRY_WEB_QA_COMPLETE {completion}\n"

            def adb(*args, **kwargs):
                self.assertNotIn("run-as", " ".join(args))
                if args[:2] == ("shell", "pidof"):
                    return b"123"
                return log.encode() if args[0] == "logcat" else b""

            with tempfile.TemporaryDirectory() as folder:
                run_case(adb, "qa." + suffix, "world", Path(folder), 30, world_soak=suffix == "worldsoak")
                self.assertEqual(json.loads((Path(folder) / "world/result.json").read_text()), data)
                with self.assertRaises(ValueError):
                    run_case(adb, "qa." + suffix, "world", Path(folder), 30, world_soak=suffix != "worldsoak")
            with self.assertRaises(RuntimeError):
                release_world_result(log)

    def test_world_idle_uses_equal_wall_time_and_separate_frame_targets(self):
        data = dict(workload="world_idle_v1", template="release", platform="Android", renderer="mobile",
                    profile="performance", avatars=25, failed=False, limit=30, wakeLimit=30, idleAfterMs=60200,
                    before=dict(window(15), cpuMs=7500, limit=30),
                    idle=dict(window(15, 15), cpuMs=4500, limit=15, over50MsFrames=225,
                              maxFrameMs=68, histogram=[0, 0, 0, 0, 0, 0, 225, 0, 0, 0]),
                    after=dict(window(15), cpuMs=10500, limit=30))
        result = world_idle(data)
        self.assertEqual(result["review"], [])
        self.assertEqual(result["idle"]["cpuMsPerSecond"], 300)
        self.assertEqual(result["cpuChangePercent"], -50)
        for changes in (dict(wakeLimit=15), dict(idleAfterMs=59000), dict(workload="world_2d_v1"),
                        dict(idle=dict(data["idle"], limit=30)), dict(after=dict(data["after"], cpuMs=0))):
            with self.assertRaises(ValueError):
                world_idle(data | changes)
        data["idle"]["cpuMs"] = 8000
        self.assertEqual(world_idle(data)["review"], ["idleCpu"])

    def world_session(self):
        data, samples = fixture()
        labels = ["scene", "city"] + [f"{kind}{i}" for i in range(30) for kind in ("battle", "return")]
        counters = {key: dict(nodes=4000, resources=1100, orphans=0, staticBytes=1048576,
                              peakStaticBytes=2097152, textureBytes=524288) for key in labels}
        rows = [dict(city=dict(window(45), peakEndUnix=100 + i * 60),
                     battle=dict(window(15), advanced=True, peakEndUnix=145 + i * 60),
                     elapsedMs=60090 * (i + 1),
                     avatars=25, limit=30, readyMs=75, drawMs=90,
                     stagesUs=dict(instantiate=10000, attach=15000, collect=10, setup=25000, lock=500))
                for i in range(30)]
        data.update(workload="world_2d_v1", entries=rows, hints=window(5), cityP95Ms=33, battleP95Ms=34,
                    resources=counters, pssMiB=dict.fromkeys(labels, 450))
        host = [dict(seconds=i * 5, memory=dict(some=1.5, full=.5)) for i in range(362)]
        return data, samples, host

    def test_world_soak_reports_process_and_return_memory_separately(self):
        data, samples, host = self.world_session()
        result = world_soak(data, samples, host)
        self.assertNotIn("power", result)
        self.assertEqual(result["review"], [])
        self.assertEqual(result["city"]["frames"], 40500)
        self.assertEqual(result["battle"]["frames"], 13500)
        self.assertEqual(result["host"]["fullAvg10Median"], .5)
        samples[10]["pssKiB"] = 512000
        for i in range(25, 30):
            data["resources"][f"return{i}"]["orphans"] = 2
            data["pssMiB"][f"return{i}"] = 480
        result = world_soak(data, samples, host[:15])
        self.assertEqual(result["returns"]["pssMiB"]["delta"], 30)
        self.assertEqual(result["pssPeakMiB"], 480)
        self.assertEqual(set(result["review"]), {"adbPssPeakMiB", "growth.orphans", "growth.pssMiB", "hostCoverage"})

    def test_world_soak_release_power_and_unavailable_counters(self):
        data, samples, host = self.world_session()
        data["template"] = "release"
        for sample in data["resources"].values():
            sample.update(staticBytes=0, peakStaticBytes=0)
        for i, row in enumerate(data["entries"]):
            row.update(cpuMs=60090 if i < 25 else 30045, power=dict(thermal=-1, saver=False))
        result = world_soak(data, samples, host)
        self.assertEqual(result["review"], [])
        self.assertIsNone(result["returns"]["staticMiB"])
        self.assertIsNone(result["power"]["thermalMax"])
        self.assertEqual(result["power"]["first5CpuMsPerSecond"], 1000)
        self.assertEqual(result["power"]["last5CpuMsPerSecond"], 500)
        data["entries"][7]["power"] = dict(thermal=3, saver=True)
        power = world_soak(data, samples, host)["power"]
        self.assertEqual((power["thermalSamples"], power["thermalMax"], power["systemSaverSamples"]), (1, 3, 1))
        for bad in (dict(cpuMs=0), dict(cpuMs=True), dict(power=None), dict(power=dict(thermal=7, saver=False))):
            data["entries"][7].update(cpuMs=30045, power=dict(thermal=0, saver=False))
            data["entries"][7].update(bad)
            with self.assertRaisesRegex(ValueError, "CPU or power"):
                world_soak(data, samples, host)

    def test_world_soak_distinguishes_steady_growth_from_warmup(self):
        data, samples, host = self.world_session()
        for i in range(30):
            entry = data["resources"][f"return{i}"]
            entry["nodes"] += 4 * i
            entry["resources"] += min(i, 5)
        data["entries"][11]["city"]["maxFrameMs"] = 35
        del host[40:43]
        result = world_soak(data, samples, host)
        self.assertEqual(set(result["review"]), {"growth.nodes", "hostCoverage"})
        self.assertEqual(result["host"]["maxGapSeconds"], 20)
        self.assertEqual(result["city"]["worstCycle"], 12)
        self.assertEqual(result["city"]["worstFrameEndUnix"], 760)

    def test_world_soak_rejects_short_or_incomplete_captures(self):
        for bad in ("probe", "short", "partial", "actor", "pss", "clock", "peak", "overlap", "p95"):
            with self.subTest(bad=bad):
                data, samples, host = self.world_session()
                if bad == "probe":
                    data["workload"] = "probe"
                elif bad == "short":
                    data["entries"][7]["battle"]["durationMs"] = 14999
                elif bad == "partial":
                    data["entries"].pop()
                elif bad == "actor":
                    data["entries"][9]["avatars"] = 24
                elif bad == "pss":
                    del samples[20]
                elif bad == "clock":
                    data["entries"][13]["elapsedMs"] -= 500
                elif bad == "peak":
                    data["entries"][0]["city"]["peakEndUnix"] = 0
                elif bad == "overlap":
                    data["entries"][0]["drawMs"] += 10
                elif bad == "p95":
                    data["cityP95Ms"] = 150
                with self.assertRaises(ValueError):
                    world_soak(data, samples, host)

    def test_linux_pressure_is_optional_and_reads_ten_second_window(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "memory"
            self.assertIsNone(host_pressure(path))
            path.write_text("some avg10=3.25 avg60=2.1\nfull avg10=1.20 avg60=0.1\n")
            self.assertEqual(host_pressure(path), {"some": 3.25, "full": 1.2})
            path.write_text("unexpected")
            self.assertIsNone(host_pressure(path))

    def test_world_separates_first_and_repeat_mount_cost_within_attach(self):
        data = self.short_world("release")
        self.assertNotIn("mountMs", world_metrics(data))
        for row, cost in zip(data["entries"], (8100, 1100, 2100)):
            row["mountUs"] = dict(prepare=200, compose=150, enterTree=cost, fit=3100, chat=0)
        report = world_metrics(data)
        self.assertEqual(report["mountMs"]["first"]["enterTree"], 8.1)
        self.assertEqual(report["mountMs"]["repeatMedian"]["enterTree"], 1.6)
        self.assertEqual(report["stageMedianMs"]["attach"], 15)
        for invalid in (-1, 15000, 0.1):
            data["entries"][1]["mountUs"]["fit"] = invalid
            with self.assertRaisesRegex(ValueError, "mount steps"):
                world_metrics(data)
        del data["entries"][1]["mountUs"]
        with self.assertRaisesRegex(ValueError, "mount steps"):
            world_metrics(data)
        for row in data["entries"]:
            row["mountUs"] = {}
        with self.assertRaisesRegex(ValueError, "mount steps"):
            world_metrics(data)

    def test_world_replay_stages_need_three_complete_non_overlapping_samples(self):
        rows = [dict(city=window(5), battle=dict(window(5), advanced=True), readyMs=75, drawMs=90,
                     stagesUs=dict(instantiate=10000, attach=t, collect=0, setup=25000, lock=500))
                for t in (32000, 12000, 21000)]
        labels = ("scene", "city", "battle0", "battle1", "battle2", "return0", "return1", "return2")
        data = dict(entries=rows, hints=window(5), avatars=25, failed=False, pssMiB=dict.fromkeys(labels, 450))
        stages = world_metrics(data)["stageMedianMs"]
        self.assertEqual(stages, dict(instantiate=10, attach=21, collect=0, setup=25, lock=.5, nextDraw=15))
        for invalid in (-1, 99999, float("nan")):
            rows[1]["stagesUs"]["attach"] = invalid
            with self.assertRaisesRegex(ValueError, "stages"):
                world_metrics(data)
        del rows[1]["stagesUs"]
        with self.assertRaisesRegex(ValueError, "stages"):
            world_metrics(data)

    def test_world_pvp_sample_counts_towards_peak_without_replacing_required_samples(self):
        data, _, _ = self.world_session()
        data["pssMiB"]["pvp"] = 523
        with self.assertRaisesRegex(ValueError, "samples"):
            world_metrics(data, endurance=True)
        data["resources"]["pvp"] = data["resources"]["city"].copy()
        result = world_metrics(data, endurance=True)
        self.assertEqual(result["pvpPssMiB"], 523)
        self.assertEqual(result["pssPeakMiB"], 523)
        self.assertIn("pssPeakMiB", result["review"])
        del data["pssMiB"]["city"]
        with self.assertRaisesRegex(ValueError, "PSS"):
            world_metrics(data, endurance=True)

    def test_pvp_first_draw_excludes_mode_choice_and_reopening(self):
        data, _, _ = self.world_session()
        data["pvpUs"] = dict(menu=200, menuDraw=20000, choiceMaxFrame=101000, script=0, build=70000,
                             localize=6000, show=1000, draw=23000, reopen=412)
        result = world_metrics(data, endurance=True)
        self.assertEqual(result["pvpMs"]["firstDraw"], 100)
        self.assertEqual(result["pvpMs"]["menuFirstDraw"], 20.2)
        self.assertEqual(result["review"], ["pvp.choiceMaxFrame", "pvp.firstDraw"])
        data["pvpUs"]["draw"] = -1
        with self.assertRaisesRegex(ValueError, "PvP"):
            world_metrics(data, endurance=True)
        del data["pvpUs"]["draw"]
        with self.assertRaisesRegex(ValueError, "PvP"):
            world_metrics(data, endurance=True)

    def test_world_memory_counters_have_matching_checkpoints_and_are_separate_from_pss(self):
        labels = ("scene", "city", "battle0", "battle1", "battle2", "return0", "return1", "return2")
        rows = [dict(city=window(5), battle=dict(window(5), advanced=True), readyMs=75, drawMs=90)
                for _ in range(3)]
        samples = {key: dict(nodes=3000, resources=600, staticBytes=1048576,
                             peakStaticBytes=2097152, textureBytes=524288) for key in labels}
        data = dict(entries=rows, hints=window(5), avatars=25, failed=False, resources=samples,
                    pssMiB=dict.fromkeys(labels, 499))
        result = world_metrics(data)
        self.assertEqual(result["review"], [])
        self.assertEqual(result["pssPeakMiB"], 499)
        self.assertEqual(result["resources"]["city"]["textureMiB"], .5)
        samples["city"]["peakStaticBytes"] = 1
        with self.assertRaisesRegex(ValueError, "counters"):
            world_metrics(data)
        del samples["city"]
        with self.assertRaisesRegex(ValueError, "samples"):
            world_metrics(data)

    def short_world(self, template):
        data, _, _ = self.world_session()
        data.update(template=template, workload="world_short_v1", architecture="x86_64", godot="4.6.2",
                    gpu="emulator", viewport=[1280, 720], loadMs=2000,
                    pvpUs=dict(menu=200, menuDraw=20000, choiceMaxFrame=39000, script=0, build=30000,
                               localize=6000, show=1000, draw=23000, reopen=412))
        data["entries"] = data["entries"][:3]
        for key in ("resources", "pssMiB"):
            data[key] = {k: v for k, v in data[key].items()
                         if k in {"scene", "city", "battle0", "battle1", "battle2", "return0", "return1", "return2"}}
            data[key]["pvp"] = data[key]["city"]
        if template == "release":
            for sample in data["resources"].values():
                sample.update(staticBytes=0, peakStaticBytes=0)
        return data

    def test_world_reveal_separates_first_and_repeat_battles(self):
        data = self.short_world("release")
        self.assertNotIn("reveal", world_metrics(data))
        for row, start in zip(data["entries"], (220, 110, 130)):
            row["reveal"] = dict(firstMs=start, fullMs=start + 180, frames=6)
        report = world_metrics(data)
        self.assertEqual(report["reveal"]["first"], dict(firstMs=220, fullMs=400, frames=6))
        self.assertEqual(report["reveal"]["repeatMedian"], dict(firstMs=120, fullMs=300, frames=6))
        self.assertEqual(report["drawMedianMs"], 90)
        entry = data["entries"][1]
        for bad in (dict(firstMs=89), dict(fullMs=100), dict(fullMs=float("inf")),
                    dict(firstMs=float("nan")), dict(frames=0), dict(frames=True)):
            entry["reveal"] = dict(data["entries"][0]["reveal"], **bad)
            with self.assertRaisesRegex(ValueError, "battle reveal"):
                world_metrics(data)
        del entry["reveal"]
        with self.assertRaisesRegex(ValueError, "battle reveal"):
            world_metrics(data)

    def menu_samples(self):
        steps = ["base", "chat"] + [
            f"{panel}.{phase}" for panel in ("settings", "map", "pc", "pvp", "bag", "dex")
            for phase in ("open", "close", "reopen", "reclose")]
        return [
            dict(step=step, pssKiB=400 * 1024, nodes=100, resources=200, textureBytes=1024**2)
            for step in steps]

    def test_pvp_room_samples_use_pc_and_offline_baselines(self):
        data = self.short_world("release")
        rows = data["pvpSamples"] = [
            dict(step=step, pssKiB=pss * 1024, nodes=nodes, resources=200, textureBytes=1024**2)
            for step, pss, nodes in (("prepared", 411, 100), ("extraBase", 487, 300),
                                     ("ranked", 491, 560), ("sparring", 500, 900), ("repeat", 499, 900))]
        with self.assertRaisesRegex(ValueError, "PvP baseline"):
            world_metrics(data)
        data["menuSamples"] = self.menu_samples()
        menus = {row["step"]: row for row in data["menuSamples"]}
        menus["pc.reclose"].update(pssKiB=410 * 1024)
        menus["pvp.open"].update(pssKiB=413 * 1024)
        menus["pvp.reopen"].update(pssKiB=417 * 1024)
        menus["pvp.reclose"].update(pssKiB=416 * 1024, nodes=243)
        report = world_metrics(data)
        pvp = report["pvpMemory"]
        self.assertEqual(pvp["prepared"]["deltaMiB"], 1)
        self.assertEqual(pvp["tournaments"]["deltaMiB"], 3)
        self.assertEqual(pvp["casual"]["deltaMiB"], 7)
        self.assertEqual(pvp["retained"], dict(extraNodes=143, pssMiB=416, deltaMiB=6))
        self.assertEqual(pvp["ranked"]["deltaMiB"], 4)
        self.assertEqual(pvp["repeat"]["extraNodes"], 600)
        self.assertIn("pvpMemory.pssMiB", report["review"])
        self.assertNotIn("menus.peakMiB", report["review"])
        for invalid in (rows[:-1], rows[::-1], [dict(rows[0], nodes=0), *rows[1:]]):
            data["pvpSamples"] = invalid
            with self.assertRaisesRegex(ValueError, "PvP"):
                world_metrics(data)

    def test_bag_separates_first_open_and_large_grid_from_menu_series(self):
        data = self.short_world("release")
        rows = data["bagSamples"] = [
            dict(step=step, icons=icons, pssKiB=pss * 1024, nodes=100 + icons, resources=200, textureBytes=1024**2)
            for step, icons, pss in (
                ("shell", 0, 407), ("top", 30, 410), ("bottom", 30, 411), ("back", 30, 410),
                ("largeBase", 0, 490), ("largeTop", 240, 500), ("largeBottom", 240, 501), ("largeClose", 0, 488))]
        with self.assertRaisesRegex(ValueError, "bag baseline"):
            world_metrics(data)
        data["menuSamples"] = self.menu_samples()
        next(row for row in data["menuSamples"] if row["step"] == "pvp.reclose")["pssKiB"] = 405 * 1024
        report = world_metrics(data)
        self.assertEqual(report["bag"]["shell"]["deltaMiB"], 2)
        self.assertEqual(report["bag"]["bottom"], dict(icons=30, extraNodes=30, pssMiB=411, deltaMiB=4))
        self.assertEqual(report["bag"]["largeTop"]["deltaMiB"], 10)
        self.assertEqual(report["bag"]["largeClose"]["deltaMiB"], -2)
        self.assertIn("bag.pssMiB", report["review"])
        self.assertNotIn("menus.peakMiB", report["review"])
        for invalid in (rows[:-1], rows[::-1], [dict(rows[0], icons=2), *rows[1:]],
                        [rows[0], dict(rows[1], icons=61), *rows[2:]], [*rows[:-1], dict(rows[-1], nodes=0)]):
            data["bagSamples"] = invalid
            with self.assertRaisesRegex(ValueError, "bag"):
                world_metrics(data)

    def test_chat_samples_use_pre_chat_baseline_and_validate_counters(self):
        data = self.short_world("release")
        rows = data["chatSamples"] = [
            dict(step=step, labels=40, nodes=320, pssKiB=410 * 1024)
            for step in ("system", "mixed1", "mixed2", "top")]
        with self.assertRaisesRegex(ValueError, "chat baseline"):
            world_metrics(data)
        data["menuSamples"] = self.menu_samples()
        data["menuSamples"][1]["pssKiB"] += 8 * 1024
        rows[-1]["pssKiB"] = 500 * 1024
        report = world_metrics(data)
        self.assertEqual(report["chat"]["mixed2"], dict(labels=40, extraNodes=220, pssMiB=410, deltaMiB=10))
        self.assertIn("chat.pssMiB", report["review"])
        self.assertNotIn("menus.peakMiB", report["review"])
        for invalid in ([], rows[:-1], rows[::-1], [dict(rows[0], labels=None), *rows[1:]],
                        [dict(rows[0], labels=321), *rows[1:]], [dict(rows[0], pssKiB=float("nan")), *rows[1:]]):
            data["chatSamples"] = invalid
            with self.assertRaisesRegex(ValueError, "chat"):
                world_metrics(data)

    def test_menu_deltas_use_previous_close_and_keep_legacy_peak_separate(self):
        data = self.short_world("release")
        previous = world_metrics(data)
        self.assertNotIn("menus", previous)
        rows = data["menuSamples"] = self.menu_samples()
        rows[1]["nodes"] += 12
        rows[3]["pssKiB"] += 3 * 1024
        rows[4]["pssKiB"] = 500 * 1024
        rows[5]["pssKiB"] += 1024
        rows[6]["textureBytes"] *= 3
        report = world_metrics(data)
        self.assertNotIn("chat", report)
        self.assertNotIn("bag", report)
        self.assertNotIn("pvpMemory", report)
        self.assertEqual(report["pssPeakMiB"], previous["pssPeakMiB"])
        self.assertIn("menus.peakMiB", report["review"])
        menus = report["menus"]
        self.assertEqual(menus["peakStep"], "settings.reopen")
        self.assertEqual(menus["chat"]["nodes"], 12)
        self.assertEqual(menus["panels"]["settings"]["secondClose"]["pssMiB"], -2)
        self.assertEqual(menus["panels"]["settings"]["retained"]["pssMiB"], 1)
        self.assertEqual(menus["panels"]["map"]["open"]["pssMiB"], -1)
        self.assertEqual(menus["panels"]["map"]["open"]["textureMiB"], 2)
        for invalid in (rows[:-1], list(reversed(rows)), [rows[1], *rows[1:]],
                        [dict(rows[0], nodes=0), *rows[1:]], [dict(rows[0], pssKiB=float("nan")), *rows[1:]]):
            data["menuSamples"] = invalid
            with self.assertRaisesRegex(ValueError, "menu"):
                world_metrics(data)

    def test_template_comparison_requires_matching_runs_and_separates_sampling(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            for template in ("debug", "release"):
                for mode in ("sampled", "ordinary"):
                    run = root / (mode + template) / "world"
                    run.mkdir(parents=True)
                    data = self.short_world(template)
                    if mode == "sampled":
                        data["pssMiB"]["city"] = 777
                        peak = 620 if template == "debug" else 510
                        (run / "startup.json").write_text(json.dumps([dict(pssKiB=peak * 1024, seconds=4)]))
                    (run / "result.json").write_text(json.dumps(data))
            result = compare_world_templates(root)
            self.assertEqual(result["startup"]["peakMiB"]["delta"], -110)
            self.assertEqual(result["play"]["cityMiB"]["release"], 450)
            self.assertIn("startupPeak", result["review"]["sampledrelease"])
            (run / "result.json").write_text(json.dumps(data | {"gpu": "other"}))
            with self.assertRaisesRegex(ValueError, "Mismatched"):
                compare_world_templates(root)
            (run / "result.json").write_text(json.dumps(self.short_world("debug")))
            with self.assertRaisesRegex(ValueError, "matching play"):
                compare_world_templates(root)

    def test_release_static_counters_are_unavailable_not_a_memory_saving(self):
        data = self.short_world("release")
        result = world_metrics(data)
        self.assertIsNone(result["resources"]["city"]["staticMiB"])
        self.assertIsNone(result["resources"]["city"]["peakStaticMiB"])
        self.assertEqual(result["resources"]["city"]["textureMiB"], .5)
        self.assertGreater(result["pssPeakMiB"], 0)
        with self.assertRaisesRegex(ValueError, "counters"):
            world_metrics(data | {"template": "debug"})
        data["resources"]["city"]["staticBytes"] = 1
        with self.assertRaisesRegex(ValueError, "counters"):
            world_metrics(data)

    def test_world_reports_first_draw_separately_and_checks_samples(self):
        rows = [dict(city=window(5), battle=dict(window(5), advanced=True), readyMs=75, drawMs=90)
                for _ in range(3)]
        pss = dict.fromkeys(("scene", "city", "battle0", "battle1", "battle2", "return0", "return1", "return2"), 450)
        data = dict(entries=rows, hints=window(5), avatars=25, failed=False, pssMiB=pss)
        self.assertEqual(world_metrics(data)["review"], [])
        rows[0]["drawMs"] = 110
        pss["battle1"] = 500
        self.assertEqual(world_metrics(data)["review"], ["pssPeakMiB", "drawMs"])
        rows[0]["battle"]["advanced"] = False
        with self.assertRaisesRegex(ValueError, "timing"):
            world_metrics(data)
        rows[0]["battle"]["advanced"] = True
        del pss["city"]
        with self.assertRaisesRegex(ValueError, "PSS"):
            world_metrics(data)

    def test_android_pss_is_for_the_started_pid_and_swap_is_optional(self):
        def adb(*args):
            self.assertEqual(args, ("shell", "dumpsys", "meminfo", "111"))
            return b"TOTAL PSS: 50001   TOTAL RSS: 75010   TOTAL SWAP PSS: 198"

        self.assertEqual(memory_sample(adb, "111", 0.3),
                         dict(seconds=0.3, pssKiB=50001, swapKiB=198))
        self.assertIsNone(memory_sample(lambda *_: b"TOTAL PSS: 2", "111", 1)["swapKiB"])
        with self.assertRaisesRegex(RuntimeError, "Missing Android PSS"):
            memory_sample(lambda *_: b"No process found", "111", 1)

    def test_world_peak_keeps_matching_summary_and_ignores_rss_and_heap_table(self):
        raw = b""" Native Heap   900001  900000
 App Summary
                    Pss(KB)   Rss(KB)
         Java Heap:  4096      10000
       Native Heap:  512000    611000
              Code:  5120      38912
             Stack:  512       600
          Graphics:  0         987
     Private Other:  10240
            System:  8192
           Unknown:            312
         TOTAL PSS: 540160    TOTAL RSS: 661809    TOTAL SWAP PSS: 4096"""
        peak = memory_sample(lambda *_: raw, "111", 3.2, breakdown=True)
        peak["stage"] = "hud_script"
        other = dict(pssKiB=520000, seconds=4.2, swapKiB=8000, appPssKiB={"Code": 90120})
        result = world_startup([peak, other])
        self.assertEqual(result["stage"], "hud_script")
        self.assertEqual(result["swapMiB"], 4)
        self.assertEqual(result["appPssMiB"], {"Java Heap": 4, "Native Heap": 500, "Code": 5,
                                               "Stack": .5, "Graphics": 0, "Private Other": 10, "System": 8})
        self.assertEqual(result["pssMiB"], 527.5)
        self.assertNotIn("appPssMiB", world_startup([dict(pssKiB=100, seconds=1)]))
        with self.assertRaisesRegex(ValueError, "startup PSS"):
            world_startup([])

    @patch("tools.run_android_validation.time.sleep")
    def test_startup_sampling_does_not_hide_resume_failure(self, _sleep):
        logs = iter([b"loading", b"SESSION_LIVE"])
        pids = iter([b"111", b"222"])

        def adb(*args, **kwargs):
            if args[:2] == ("shell", "pidof"):
                return next(pids)
            if args[:3] == ("shell", "dumpsys", "meminfo"):
                return b"TOTAL PSS: 512000"
            if args[:3] == ("shell", "dumpsys", "window"):
                return b"mCurrentFocus: example.validation"
            if args[0] == "logcat":
                return next(logs)
            return b""

        with tempfile.TemporaryDirectory() as folder:
            with self.assertRaisesRegex(RuntimeError, "restarted"):
                run_case(adb, "example.validation", "field", Path(folder), 30, startup_memory=True)
            samples = json.loads((Path(folder) / "field/startup.json").read_text())
            self.assertEqual([s["pssKiB"] for s in samples], [512000])

    @patch("tools.run_android_validation.time.sleep")
    def test_world_soak_rejects_an_apk_that_ignores_the_mode(self, _sleep):
        def adb(*args, **kwargs):
            if args[:2] == ("shell", "pidof"):
                return b"111"
            if args[0] == "logcat":
                return b"BATTLE_ENTRY_WEB_QA_COMPLETE"
            if args[0] == "exec-out":
                if args[-1].endswith("validation-results.json"):
                    return json.dumps({CASES["world"] + ".gd": 0}).encode()
                return b"{}"
            return b""

        with tempfile.TemporaryDirectory() as folder:
            with self.assertRaisesRegex(RuntimeError, "Unexpected world workload"):
                run_case(adb, "example.validation", "world", Path(folder), 30, world_soak=True)
            self.assertFalse((Path(folder) / "world/result.json").exists())

    @patch("tools.run_android_validation.time.sleep")
    def test_world_startup_sampling_stops_at_city_without_backgrounding(self, _sleep):
        logs = iter([b"boot", b"WORLD_LOADING hud_script {}", b"WORLD_LOADING hud_script {}\nWORLD_LOADING world_scene {}",
                     b"WORLD_SAMPLE city 526", b"BATTLE_ENTRY_WEB_QA_COMPLETE"])

        def adb(*args, **kwargs):
            self.assertNotIn("KEYCODE_HOME", args)
            if args[:2] == ("shell", "pidof"):
                return b"111"
            if args[:3] == ("shell", "dumpsys", "meminfo"):
                return b"TOTAL PSS: 512000 TOTAL SWAP PSS: 32"
            if args[0] == "logcat":
                return next(logs)
            if args[0] == "exec-out":
                if args[-1].endswith("validation-results.json"):
                    return json.dumps({CASES["world"] + ".gd": 0}).encode()
                if args[-1].endswith(".png"):
                    return b"\x89PNG\r\n\x1a\n"
                return b"{}"
            return b""

        with tempfile.TemporaryDirectory() as folder:
            run_case(adb, "example.validation", "world", Path(folder), 30, startup_memory=True)
            samples = json.loads((Path(folder) / "world/startup.json").read_text())
            self.assertEqual([s["stage"] for s in samples], ["startup", "hud_script", "world_scene"])
            self.assertTrue(all((s["pssKiB"], s["swapKiB"]) == (512000, 32) and "host" in s for s in samples))
            self.assertTrue((Path(folder) / "world/result.json").is_file())

    def test_one_slow_grid_rebuild_is_visible_even_when_median_is_good(self):
        data = {f"bag_{i}": dict(frames=15, over_50ms=0, max_us=50000) for i in range(3)}
        data.update(unchanged_bag_us=200, quantity_bag_us=400, reorder_bag_us=850)
        report = {"validation": {"repeat": []}, "bag": bag_timings(data)}
        self.assertEqual(review_reasons(report), [])
        data["bag_2"].update(over_50ms=1, max_us=53125)
        report["bag"] = bag_timings(data)
        self.assertEqual(report["bag"]["peakMs"], 53.125)
        self.assertEqual(report["bag"]["reorderMs"], 0.85)
        self.assertEqual(review_reasons(report), ["bag.peakMs"])
        data["bag_2"]["over_50ms"] = 0
        with self.assertRaisesRegex(ValueError, "bag stall"):
            bag_timings(data)

    def test_extra_memory_headroom_is_a_separate_target(self):
        data, samples = fixture()
        samples[0]["pssKiB"] = 450 * 1024
        for sample in samples[1:]:
            sample["pssKiB"] = 440 * 1024
        self.assertFalse(soak(data, samples)["pssBelow450"])
        self.assertTrue(soak(data, samples)["pssBelow500"])
        samples[0]["pssKiB"] -= 1
        self.assertTrue(soak(data, samples)["pssBelow450"])

    def test_metadata_must_stay_out_of_2d_at_every_stage(self):
        data = {stage: dict(move_png_cached=0) for stage in (
            "initial", "world_script", "battle_0", "battle_1", "battle_2",
            "after_battles", "sheets_32", "sheets_64", "sheets_96")}
        check_2d_resources(dict(data, move_png_total=2))  # Phase 9
        for sample in data.values():
            sample.update(models_cached=False, attachments_cached=False)
        check_2d_resources(dict(data, move_png_total=2))
        for field in ("models_cached", "attachments_cached"):
            for value in (True, None):
                with self.subTest(field=field, value=value), self.assertRaisesRegex(ValueError, "metadata"):
                    sample = dict(data["battle_1"], **{field: value})
                    check_2d_resources(dict(data, move_png_total=2, battle_1=sample))

    @patch("tools.run_android_validation.time.sleep")
    def test_session_rejects_restart_even_if_log_says_complete(self, _sleep):
        pids = iter([b"111", b"222"] * 2)

        def adb(*args, **kwargs):
            if args[:2] == ("shell", "pidof"):
                return next(pids)
            if args[:3] == ("shell", "dumpsys", "window"):
                return b"mCurrentFocus: example.validation"
            if args[0] == "logcat":
                return b"SESSION_LIVE BATTLE_ENTRY_WEB_QA_COMPLETE"
            return b""

        for case in ("session", "field"):
            with self.subTest(case=case), tempfile.TemporaryDirectory() as folder, self.assertRaisesRegex(RuntimeError, "restarted"):
                run_case(adb, "example.validation", case, Path(folder), 30)

    def test_engine_error_precedes_completion_marker(self):
        def adb(*args, **kwargs):
            if args[:2] == ("shell", "pidof"):
                return b"111"
            if args[0] == "logcat":
                return b"SCRIPT ERROR: assertion failed\nBATTLE_ENTRY_WEB_QA_COMPLETE"
            return b""

        with tempfile.TemporaryDirectory() as folder, self.assertRaisesRegex(RuntimeError, "engine error"):
            run_case(adb, "example.validation", "memory", Path(folder), 30)

    def test_reference_and_case_list(self):
        reference = json.loads(REFERENCE.read_text())
        self.assertEqual(set(reference["before"]), set(reference["optimized"]))
        self.assertTrue(set(reference["optimized"]) < set(reference["validation"]))
        self.assertAlmostEqual(reference["before"]["walking_100_batch_median_ms"], 112.135)
        self.assertAlmostEqual(reference["optimized"]["walking_100_batch_median_ms"], 28.936)
        self.assertEqual(len(set(CASES.values())), len(CASES))
        for test in CASES.values():
            self.assertTrue(Path(__file__).with_name(test + ".gd").exists())

    def test_relative_and_absolute_noise_floors(self):
        baseline = dict(small_ms=0.1, load_ms=10, texture_mib=100, other_mib=30)
        current = dict(small_ms=0.2, load_ms=13, texture_mib=111, other_mib=37)
        result = compare(current, baseline)
        self.assertEqual(result["repeat"], ["load_ms", "texture_mib"])
        self.assertEqual(result["changePct"]["load_ms"], 30)

    def test_changed_cohorts_are_not_compared(self):
        with tempfile.TemporaryDirectory() as folder:
            for case in ["memory", "crowd", "stalls"]:
                path = Path(folder) / case
                path.mkdir()
                (path / "result.json").write_text('{"cohort":"different"}')
            with self.assertRaisesRegex(ValueError, "cohorts"):
                analyze(Path(folder), json.loads(REFERENCE.read_text()), False)

    def test_exact_p95_must_agree_with_histogram(self):
        data, samples = fixture()
        data.update(field_p95_ms=33.5, battle_p95_ms=33.9)
        self.assertEqual(soak(data, samples)["battle"]["p95Ms"], 33.9)
        data["battle_p95_ms"] = 34.1
        with self.assertRaisesRegex(ValueError, "p95"):
            soak(data, samples)

    def test_soak_keeps_pss_peak_and_counts_stalls(self):
        data, samples = fixture()
        samples[4]["pssKiB"] = 500 * 1024
        field = data["cycles"][3]["field"]
        field["histogram"][4] -= 2
        field["histogram"][6:8] = [1, 1]
        field.update(over50MsFrames=2, over100MsFrames=1, maxFrameMs=220)
        result = soak(data, samples)
        self.assertFalse(result["pssBelow500"])
        self.assertEqual(result["pssMedianMiB"], 480)
        self.assertEqual(result["field"]["frames"], 40500)
        self.assertEqual(result["field"]["over50"], 2)
        self.assertEqual(result["field"]["over100"], 1)
        self.assertEqual(result["field"]["p95UpperMs"], 34)
        self.assertEqual(result["battle"]["fps"], 30)

    def test_incomplete_or_accelerated_data_cannot_pass(self):
        for change in ["missing", "short", "accelerated", "shell", "wrong_map", "missing_pss", "gap", "bad_histogram", "failed"]:
            data, samples = fixture()
            match change:
                case "missing":
                    data["cycles"].pop()
                case "short":
                    data["cycles"][0]["field"]["durationMs"] = 400
                case "accelerated":
                    data["cycles"][3]["elapsed_ms"] -= 50
                case "shell":
                    del data["workload"]
                case "wrong_map":
                    data["cycles"][0]["map"] = "pewter_city"
                case "missing_pss":
                    samples.clear()
                case "gap":
                    samples.pop(5)
                case "bad_histogram":
                    data["cycles"][2]["battle"]["histogram"][4] = 0
                case "failed":
                    data["failed"] = True
            with self.subTest(change=change), self.assertRaises(ValueError):
                soak(data, samples)

    def test_comparison_uses_current_fps_reference_and_detects_growth(self):
        data, samples = fixture()
        result = {"validation": {"repeat": []}, "optimized": {"repeat": ["bag_total_ms"]},
                  "soak": soak(data, samples)}
        self.assertEqual(review_reasons(result), [])
        data["cycles"][-1].update(static_bytes=10485760, orphans=1)
        for sample in samples[-10:]:
            sample["pssKiB"] += 40 * 1024
        result["soak"] = soak(data, samples)
        self.assertEqual(review_reasons(result),
                         ["pssPeakMiB", "pssLateDeltaMiB", "postCleanupOrphansMax", "postCleanupStaticDeltaMiB"])
        self.assertEqual(review_reasons({"incomparable": "different hardware"}), ["incomparable"])

    def test_interface_first_and_reopen(self):
        data = dict.fromkeys(["pc", "pokedex", "bag", "settings"], [5000, 1000, 2000])
        data.update(failures=0, hud_us=77000)
        result = interface_metrics(data)
        self.assertEqual(result["pc_open_ms"], 5)
        self.assertEqual(result["pc_reopen_ms"], 1.5)
        data["bag"] = []
        with self.assertRaises(ValueError):
            interface_metrics(data)

    def test_unavailable_gpu_is_not_reported_as_zero(self):
        field = window(20)
        field.update(viewportGpuMs={}, viewportCpuMs={"count": 40, "median": .2, "p95": .4})
        result = frames([{"field": field}], "field")
        self.assertNotIn("viewportGpuMs", result["viewport"])
        self.assertEqual(result["viewport"]["viewportCpuMs"]["samples"], 40)

    def test_weighted_fps_does_not_average_windows(self):
        combined = frames([{"field": window(10, 30)}, {"field": window(20, 15)}], "field")
        self.assertEqual(combined["fps"], 20)


if __name__ == "__main__":
    unittest.main()
