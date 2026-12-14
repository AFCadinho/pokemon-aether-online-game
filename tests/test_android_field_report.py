import copy
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from tools.performance.android_field_report import main, review


def report():
    def row(seconds):
        return dict(seconds=seconds, fps=30, frames=seconds * 30, visits=10,
                    p95="33.4", maxMs=34, entryPeakMs=33, firstEntryMs=32, over50=0, over100=0)

    sections = {key: row(120) for key in ("pc", "pokedex", "bag", "settings", "loading")}
    sections.update(world=row(600), battle2d=row(600))
    return dict(schema=1, version="0.3.113", profile="performance", fpsLimit=30, settingsChanged=False,
                activeSeconds=1800, resumes=3, pssSamples=290, peakPssMiB=499.99, peakThermalStatus=2,
                androidApi=33, ramMiB=3500, sections=sections)


class AndroidFieldReportTests(unittest.TestCase):
    def test_strict_cli_and_rejected_input(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "summary.json"
            for extra, code in (({}, 0), ({"failures": 0}, 2), ({"chat": "private text"}, 1)):
                path.write_text(json.dumps(dict(report(), **extra)))
                with self.subTest(extra=extra), patch("sys.argv", ["review", "--strict", str(path)]), \
                        patch("sys.stdout", new_callable=io.StringIO) as out, \
                        patch("sys.stderr", new_callable=io.StringIO) as err:
                    self.assertEqual(main(), code)
                    self.assertNotIn("private text", out.getvalue() + err.getvalue())

    def test_reference_route(self):
        result = review(report())
        self.assertEqual(result["missing"], [])
        self.assertEqual(result["review"], [])

    def test_incomplete_or_diagnostic_run(self):
        data = report()
        data.update(failures=0, resumes=2, pssSamples=0, settingsChanged=True)
        del data["peakPssMiB"], data["peakThermalStatus"]
        data["sections"]["battle3d"] = data["sections"].pop("battle2d")
        data["sections"]["loading"]["visits"] = 9
        del data["sections"]["pc"]
        data["activeSeconds"] -= 120
        self.assertCountEqual(review(data)["missing"], [
            "diagnostic_fixture", "stable_performance_30", "active_1800s", "resumes_3",
            "battle2d_600s", "loading_visits_10", "pc_visits_3", "peakPssMiB", "peakThermalStatus"])

    def test_signal_boundaries(self):
        data = report()
        data.update(peakPssMiB=500, peakThermalStatus=3)
        data["sections"]["world"].update(fps=29.5, frames=17700, p95="34.0")
        data["sections"]["battle2d"].update(fps=29, frames=17400, p95="34.5", maxMs=35)
        data["sections"]["bag"].update(over50=180, over100=180, maxMs=140)
        self.assertCountEqual(review(data)["review"], [
            "peakPssMiB", "peakThermalStatus", "battle2d_fps", "battle2d_p95", "bag_over100"])

    def test_invalid_or_unexpected_fields(self):
        for extra in (dict(account="example"), dict(schema=True), dict(profile=[]), dict(pssSamples=0),
                      dict(peakThermalStatus=7), dict(activeSeconds=123), dict(failures=1)):
            with self.subTest(extra=extra), self.assertRaises(ValueError):
                review(dict(report(), **extra))
        base = report()
        for extra in (dict(chat="anything"), dict(visits=0), dict(fps=float("nan")), dict(p95=">100"),
                      dict(frames=0), dict(over100=1), dict(entryPeakMs=100), dict(seconds=2)):
            data = copy.deepcopy(base)
            data["sections"]["bag"].update(extra)
            with self.subTest(extra=extra), self.assertRaises(ValueError):
                review(data)
