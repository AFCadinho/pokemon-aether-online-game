#!/usr/bin/env python3
"""Export focused battle-entry checks as an offline Web or Android diagnostic.
Run through slot-env. Project/preset edits and generated adapters are temporary.
"""
import argparse
import fcntl
import os
import struct
import zlib
import zipfile
import re
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CHECKS = ["trainer_vision_physics_flush_check", "fullscreen_battle_fade_check", "battle_entry_slow_sprite_check", "wild_entry_before_response_check", "trainer_entry_before_response_check"]
FIXTURES = ["trainer_vision_probe", "wild_entry_request_probe", "trainer_entry_request_probe", "trainer_entry_lead_probe"]

def rewrite_fixture_paths(source):
    for name in FIXTURES:
        source = source.replace(f"res://tests/fixtures/{name}.gd", f"res://scripts/battle_entry_qa_generated/{name}.gd")
    return source

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    global CHECKS, FIXTURES
    parser.add_argument("--suite", choices=["battle-entry", "web-performance", "mobile-collapse", "mobile-hotbar", "coop-sprites", "android-3d", "android-moves", "android-gpu", "android-quality", "android-memory", "android-crowd", "android-stalls", "android-profiles", "android-advice", "android-arena-quality", "android-model-memory", "android-move-budget", "android-session", "android-validation", "android-arenas", "android-battle-budget", "android-textures", "android-model-pairs", "android-tab-benchmark", "android-visual-choice"], default="battle-entry")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--platform", choices=["web", "android"], default="web")
    parser.add_argument("--web-release", action="store_true", help="Use the local Web release template for web-performance QA")
    parser.add_argument("--android-world-release", action="store_true",
                        help="Offline x86_64 validation only. Use the release engine with the slot debug key.")
    world_mode = parser.add_mutually_exclusive_group()
    world_mode.add_argument("--world-soak", action="store_true", help="Build the 30-minute world QA package.")
    world_mode.add_argument("--world-idle", action="store_true", help="Build the battery saver QA package.")
    parser.add_argument("--sdk", type=Path)
    parser.add_argument("--templates", type=Path, default=Path.home() / ".local/share/godot/export_templates/4.6.2.stable")
    parser.add_argument("--java", type=Path, default=Path("/usr/lib/jvm/java-26-openjdk"))
    parser.add_argument("--entry-move-warmup", action="store_true", help="Enable the existing move-preparation gate only in a private Android quality APK")
    parser.add_argument("--emulator-frame-pacing-off", action="store_true", help="3D diagnostic-only x86_64 workaround for Godot emulator issue 121035")
    parser.add_argument("--android-renderer", choices=["gl_compatibility", "mobile"], default="gl_compatibility")
    parser.add_argument("--architecture", choices=["arm64-v8a", "x86_64"], default="arm64-v8a")
    parser.add_argument("--outdoor-colour-baseline", action="store_true", help="Disable the candidate ONLY inside a separate Compatibility battle diagnostic APK")
    args = parser.parse_args()
    if args.web_release and (args.platform != "web" or args.suite != "web-performance"):
        parser.error("--web-release requires --platform web --suite web-performance")
    mobile_hotbar = args.suite == "mobile-hotbar"
    mobile_collapse = args.suite in {"mobile-collapse", "mobile-hotbar"}
    coop_sprites = args.suite == "coop-sprites"
    android_choice = args.suite == "android-visual-choice"
    if android_choice:
        if args.platform != "android":
            parser.error("Android visual choice QA requires the native Android runtime")
        CHECKS = ["android_3d_platform_check", "android_visual_choice_check"]
        FIXTURES = ["visual_choice_platform_settings", "android_visual_choice_dialog"]
    android_arenas = args.suite == "android-arenas"
    android_moves = args.suite == "android-moves"
    android_gpu = args.suite == "android-gpu"
    android_memory = args.suite == "android-memory"
    android_crowd = args.suite == "android-crowd"
    android_stalls = args.suite == "android-stalls"
    android_profiles = args.suite == "android-profiles"
    android_advice = args.suite == "android-advice"
    arena_quality = args.suite == "android-arena-quality"
    model_memory = args.suite == "android-model-memory"
    move_budget = args.suite == "android-move-budget"
    android_session = args.suite == "android-session"
    validation = args.suite == "android-validation"
    if (args.world_soak or args.world_idle) and not args.android_world_release:
        parser.error("--world-soak and --world-idle require --android-world-release")
    if args.android_world_release and not (validation and args.platform == "android"
            and args.architecture == "x86_64" and re.fullmatch("slot-[abc]", ROOT.parent.name)):
        parser.error("--android-world-release requires the slotted Android x86_64 validation suite")
    offline_diagnostic = validation or android_session or move_budget or model_memory or arena_quality or android_advice or android_memory or android_crowd or android_stalls or android_profiles
    if offline_diagnostic and (args.platform != "android" or args.android_renderer != "mobile"):
        parser.error("Offline diagnostic requires Android Mobile")
    android_quality = args.suite == "android-quality"
    if args.entry_move_warmup and not android_quality:
        parser.error("Entry move warmup is limited to the separate Android quality APK")
    if (android_gpu or android_quality) and (args.platform != "android" or args.architecture != "arm64-v8a" or args.android_renderer != "mobile" or args.emulator_frame_pacing_off):
        parser.error("GPU isolation requires physical ARM64 Android, Mobile and ordinary frame pacing")
    android_budget = args.suite == "android-battle-budget"
    android_textures = args.suite == "android-textures"
    android_tab = args.suite == "android-tab-benchmark"
    android_pairs = args.suite in {"android-model-pairs", "android-tab-benchmark"}
    if android_tab and (args.architecture != "arm64-v8a" or args.emulator_frame_pacing_off):
        parser.error("Physical tablet benchmark requires ARM64 and ordinary frame pacing")
    if (android_textures or android_pairs) and args.android_renderer != "mobile":
        parser.error("Android texture and model-pair diagnostics require --android-renderer mobile")
    if args.outdoor_colour_baseline and not (android_budget and args.android_renderer == "gl_compatibility"):
        parser.error("Outdoor colour baseline is limited to the separate GLES battle diagnostic")
    renderer_diagnostic = offline_diagnostic or android_arenas or android_budget or android_textures or android_pairs or android_moves or android_gpu or android_quality
    if args.android_renderer != "gl_compatibility" and not renderer_diagnostic:
        parser.error("--android-renderer is limited to the separate Android arena/battle budget diagnostic")
    if args.emulator_frame_pacing_off and (not renderer_diagnostic or args.architecture != "x86_64"):
        parser.error("Frame-pacing workaround is limited to the x86_64 arena/battle emulator diagnostic")
    android_3d = args.suite in {"android-3d", "android-moves", "android-gpu", "android-quality", "android-arenas", "android-battle-budget", "android-textures", "android-model-pairs", "android-tab-benchmark"}
    if android_3d:
        if args.platform != "android":
            parser.error("3D pilot requires the native Android debug runtime")
        CHECKS = ["model_pair_bundle_check"] if android_pairs else ["android_texture_residency_check" if android_textures else ("android_battle_budget_check" if android_budget else ("android_arena_asset_check" if android_arenas else "android_3d_pilot_check"))]
        if android_tab:
            CHECKS.append("android_tab_benchmark_check")
        if android_moves:
            CHECKS = ["android_move_shader_check"]
        if android_gpu:
            CHECKS = ["android_gpu_isolation_check"]
        if android_quality:
            CHECKS = ["android_quality_phone_check"]
        FIXTURES = ["android_battle_entry_trial", "android_sustained_city", "validation_crowd"] if android_quality else []
        if android_arenas:
            FIXTURES = ["compatibility_outdoor_colour_probe"]
    if mobile_collapse:
        if args.platform != "android":
            parser.error("Mobile collapse QA uses the native Android runtime")
        CHECKS = ["player_hotbar_phone_check" if mobile_hotbar else "mobile_collapse_phone_check"]
        FIXTURES = []
    if coop_sprites:
        CHECKS = ["coop_sprite_platform_check"]
        FIXTURES = []
    title = "Mobile Collapse QA" if mobile_collapse else "Battle Entry QA"
    app_name = "PokeAether Mobile Collapse QA" if mobile_collapse else "PokeAether Entry QA"
    package = "com.pokeaether.mobilecollapseqa" if mobile_collapse else "com.pokeaether.battleentryqa"
    report_name = "mobile-collapse-qa-results.json" if mobile_collapse else "battle-entry-qa-results.json"
    if mobile_hotbar:
        title = "Mobile Hotbar QA"
        app_name = "PokeAether Hotbar Test"
        package = "com.pokeaether.hotbarqa"
        report_name = "hotbar-qa-results.json"
    if coop_sprites:
        title = "Co-op Sprite QA"
        app_name = "PokeAether Co-op Sprite QA"
        package = "com.pokeaether.coopspriteqa"
        report_name = "coop-sprite-qa-results.json"
    if android_3d:
        title = "Android 3D Pilot"
        app_name = "PokeAether Android 3D Pilot"
        package = "com.pokeaether.android3dpilot"
        report_name = "android-3d-pilot-results.json"
    if android_arenas or android_textures:
        title = "Android Arena Pilot"
        app_name = "PokeAether Android Arena Pilot"
        package = "com.pokeaether.androidarenapilot"
        report_name = "android-arena-results.json"
    if android_budget:
        title = "Android Battle Budget"
        report_name = "android-battle-budget-results.json"
    if android_textures:
        title = "Android Texture Residency"
        report_name = "android-texture-residency-results.json"
    if android_pairs:
        title = "Android Model Pairs"
        app_name = "PokeAether Android Model Pairs"
        package = "com.pokeaether.androidmodelpairs"
        report_name = "android-model-pairs-results.json"
    if android_tab:
        title = "Android Tablet Benchmark"
        app_name = "PokeAether 3D Tablet Test"
        package = "com.pokeaether.androidtabbenchmark"
        report_name = "android-tab-benchmark-results.json"
    if android_choice:
        title = "Android Visual Choice QA"
        app_name = "PokeAether Android Visual Choice Test"
        package = "com.pokeaether.androidvisualchoiceqa"
        report_name = "android-visual-choice-results.json"
    if args.suite == "web-performance":
        if args.platform != "web":
            parser.error("Web performance QA requires the browser runtime")
        CHECKS = ["desktop_web_performance_check", "remote_player_idle_check"]
        FIXTURES = []
        title = "Web Performance QA"
    if android_moves:
        title = "Android Move Shader Probe"
        app_name = "PokeAether Move Shader Probe"
        package = "com.pokeaether.androidmoveprobe"
        report_name = "android-move-shader-results.json"
    if android_gpu:
        title = "Android GPU Isolation"
        app_name = "PokeAether GPU Benchmark"
        from android_gpu_package import package_for_root
        package = package_for_root(ROOT)
        report_name = "android-gpu-results.json"
    if android_quality:
        title = "Android Quality Test"
        app_name = "PokeAether Quality Test"
        package = "com.pokeaether.androidquality." + ROOT.parent.name.replace("-", "_")
        report_name = "android-quality-results.json"
    if android_memory:
        CHECKS = ["android_memory_benchmark_check"]
        FIXTURES = []
        title = "Android Memory Test"
        app_name = "PokeAether Memory Test"
        package = "com.pokeaether.memory." + ROOT.parent.name.replace("-", "_")
        report_name = "android-memory-results.json"
    if android_crowd:
        CHECKS = ["android_crowd_benchmark_check"]
        FIXTURES = []
        title = "Android Crowd Test"
        app_name = "PokeAether Crowd Test"
        package = "com.pokeaether.crowd." + ROOT.parent.name.replace("-", "_")
        report_name = "android-crowd-results.json"
    if android_stalls:
        CHECKS = ["android_frame_stall_check"]
        FIXTURES = []
        title = "Android Frame Stall Test"
        app_name = "PokeAether Frame Stall Test"
        package = "com.pokeaether.stalls." + ROOT.parent.name.replace("-", "_")
        report_name = "android-stalls-results.json"
    if android_profiles:
        CHECKS = ["android_profile_check"]
        FIXTURES = []
        title = "Android Profile Test"
        app_name = "PokeAether Profile Test"
        package = "com.pokeaether.profiles." + ROOT.parent.name.replace("-", "_")
        report_name = "android-profiles-results.json"
    if android_advice:
        CHECKS = ["android_hardware_advice_check"]
        FIXTURES = ["offline_visual_choice_login"]
        title = "Android Advice Test"
        app_name = "PokeAether Advice Test"
        package = "com.pokeaether.advice." + ROOT.parent.name.replace("-", "_")
        report_name = "android-advice-results.json"
    if arena_quality:
        CHECKS = ["android_arena_quality_check"]
        FIXTURES = []
        title = "Android Arena Quality Test"
        app_name = "PokeAether Arena Quality Test"
        package = "com.pokeaether.arenaquality." + ROOT.parent.name.replace("-", "_")
        report_name = "android-arena-quality-results.json"
    if model_memory:
        CHECKS = ["android_model_memory_check"]
        FIXTURES = []
        title = "Android Model Memory Test"
        app_name = "PokeAether Model Memory Test"
        package = "com.pokeaether.modelmemory." + ROOT.parent.name.replace("-", "_")
        report_name = "android-model-memory-results.json"
    if move_budget:
        CHECKS = ["android_move_budget_check"]
        FIXTURES = []
        title = "Android Move Budget Test"
        app_name = "PokeAether Move Budget Test"
        package = "com.pokeaether.movebudget." + ROOT.parent.name.replace("-", "_")
        report_name = "android-move-budget-results.json"
    if android_session:
        CHECKS = ["android_session_check"]
        FIXTURES = []
        title = "Android Session Test"
        app_name = "PokeAether Session Test"
        package = "com.pokeaether.sessiontest." + ROOT.parent.name.replace("-", "_")
        report_name = "android-session-results.json"
    if validation:
        from run_android_validation import CASES, release_world_package
        CHECKS = list(CASES.values())
        FIXTURES = ["offline_visual_choice_login", "validation_replay", "validation_sprite_service", "validation_map_loader", "validation_crowd", "validation_loading_screen"]
        title = "Android Validation"
        app_name = "PokeAether Offline Validation"
        package = "com.pokeaether.validation." + ROOT.parent.name.replace("-", "_")
        if args.android_world_release:
            suffix = release_world_package(args)
            package += "." + suffix
            world_variant = suffix.removeprefix("world")
            app_name += f" ({world_variant.title()} QA)"
        report_name = "android-validation-results.json"
    if ROOT.parent.name.startswith("slot-") and os.environ.get("POKEAETHER_SLOT") != ROOT.parent.name:
        parser.error("Run slot exports through ops/worktrees/slot-env SLOT -- COMMAND")
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    (ROOT / ".tmp").mkdir(exist_ok=True)
    project_lock = (ROOT / ".tmp/diagnostic-project.lock").open("a+")
    try:
        fcntl.flock(project_lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        raise RuntimeError("Another diagnostic owns temporary project edits; run sequentially")
    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", 4, 4, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress((b"\0" + bytes([40, 80, 230, 255]) * 4) * 4)) + chunk(b"IEND", b"")
    (output / "qa-sheet.png").write_bytes(png)
    generated = ROOT / "scripts/battle_entry_qa_generated"
    if generated.exists():
        raise RuntimeError("Diagnostic adapter directory already exists")
    project = ROOT / "project.godot"
    presets = ROOT / "export_presets.cfg"
    originals = {project: project.read_bytes(), presets: presets.read_bytes()}
    if android_quality:
        audio = ROOT / "generated/browser_audio_catalog.json"
        originals[audio] = audio.read_bytes() if audio.exists() else None
    if args.outdoor_colour_baseline:
        outdoor = ROOT / "scripts/battle/arenas/shared/outdoor_lighting.gd"
        originals[outdoor] = outdoor.read_bytes()
        exposure = ROOT / "scripts/battle/battle_ui/android_actor_exposure.gd"
        originals[exposure] = exposure.read_bytes()
    original_editor = None
    editor_settings = None
    generated.mkdir()
    try:
        if android_quality:
            from prepare_android_assets import prepare as prepare_audio
            prepare_audio(ROOT)
            subprocess.run(["python3", str(ROOT / "android_updater/setup_build_template.py"), str(args.templates / "android_source.zip")], check=True)
        if args.outdoor_colour_baseline:
            source = originals[outdoor].decode()
            declaration = "var compatibility_colour_enabled := CompatibilityColour.supported()"
            if source.count(declaration) != 1:
                raise ValueError("Expected exact runtime colour declaration for the isolated baseline")
            outdoor.write_text(source.replace(declaration, "var compatibility_colour_enabled := false"))
            source = originals[exposure].decode()
            if source.count("return Colour.supported()") != 1:
                raise ValueError("Expected exact actor exposure declaration for the isolated baseline")
            exposure.write_text(source.replace("return Colour.supported()", "return false"))
        if validation or android_memory or android_stalls:
            FIXTURES.append("android_benchmark_sheets")
            front = ROOT / "assets/sprites/pokemon/front"
            ids = sorted(d for d in front.iterdir() if (d / "sheet.png").is_file() and (d / "animation.json").is_file())
            if len(ids) < 96:
                raise ValueError("Missing animated front sprite pack")
            with zipfile.ZipFile(generated / "sheets.zip", "w") as archive:
                for i in range(96):
                    folder = ids[int((i + 0.5) * len(ids) / 96)]
                    for name in ("sheet.png", "animation.json"):
                        archive.write(folder / name, f"{folder.name}/{name}")
        if validation:
            with zipfile.ZipFile(generated / "replay.zip", "w") as archive:
                for folder in ("front/eevee", "back/pikachu"):
                    for name in ("sheet.png", "animation.json"):
                        archive.write(ROOT / "assets/sprites/pokemon" / folder / name, f"{folder}/{name}")
        for name in FIXTURES:
            source = (ROOT / f"tests/fixtures/{name}.gd").read_text()
            (generated / f"{name}.gd").write_text(rewrite_fixture_paths(source))
        if android_moves:
            for helper in ["battle_move_effects_3d_check", "android_3d_move_execution_check"]:
                source = (ROOT / f"tests/{helper}.gd").read_text()
                source = source.replace("res://tests/battle_move_effects_3d_check.gd", "res://scripts/battle_entry_qa_generated/battle_move_effects_3d_check.gd")
                (generated / f"{helper}.gd").write_text(source)
            source = (ROOT / "tests/fixtures/android_move_shader_stage_fixture.gd").read_text()
            source = source.replace("res://tests/android_3d_move_execution_check.gd", "res://scripts/battle_entry_qa_generated/android_3d_move_execution_check.gd")
            (generated / "android_move_shader_stage_fixture.gd").write_text(source)
        if android_textures:
            (generated / "texture_ctex_reader.gd").write_text((ROOT / "tools/sprite_factory/texture_ctex_reader.gd").read_text())
        if android_pairs:
            for helper in ["model_texture_audit", "model_pair_bundle_contract"]:
                source = (ROOT / ("tools/sprite_factory/" + helper + ".gd")).read_text()
                source = source.replace("res://tools/sprite_factory/model_texture_audit.gd", "res://scripts/battle_entry_qa_generated/model_texture_audit.gd")
                (generated / (helper + ".gd")).write_text(source)
        for name in CHECKS:
            source = (ROOT / f"tests/{name}.gd").read_text()
            source = source.replace("extends SceneTree", "extends Node\nsignal completed(code: int)\n@onready var root: Window = get_tree().root\nfunc quit(code := 0) -> void:\n\tcompleted.emit.call_deferred(code)")
            source = source.replace("func _init()", "func _ready()")
            source = re.sub(r"(?<![\w.])(process_frame|physics_frame)\b", r"get_tree().\1", source)
            source = re.sub(r"(?<![\w.])create_timer\(", "get_tree().create_timer(", source)
            source = rewrite_fixture_paths(source)
            if android_moves:
                source = source.replace("res://tests/fixtures/android_move_shader_stage_fixture.gd", "res://scripts/battle_entry_qa_generated/android_move_shader_stage_fixture.gd")
            if android_textures:
                source = source.replace("res://tools/sprite_factory/texture_ctex_reader.gd", "res://scripts/battle_entry_qa_generated/texture_ctex_reader.gd")
            if android_pairs:
                for helper in ["model_texture_audit", "model_pair_bundle_contract"]:
                    source = source.replace("res://tools/sprite_factory/" + helper + ".gd", "res://scripts/battle_entry_qa_generated/" + helper + ".gd")
            (generated / f"{name}.gd").write_text(source)
        paths = [f"res://scripts/battle_entry_qa_generated/{name}.gd" for name in CHECKS]
        runner = "extends Node\nfunc _ready() -> void:\n\tvar origin := str(JavaScriptBridge.eval(\"window.location.origin\", true)) if OS.has_feature(\"web\") else \"http://127.0.0.1:8091\"\n\tWebPokemonSpriteService._release_config_cache = {\"spriteStyles\": {\"animated\": {\"front\": origin + \"/qa-sprites/front\", \"back\": origin + \"/qa-sprites/back\"}}}\n\tWebHomeIconService._catalog = {\"normal\": {}, \"shiny\": {}}\n\t_run.call_deferred()\nfunc _run() -> void:\n\tvar results := {}\n"
        if android_pairs or android_choice or android_gpu or android_quality:
            # The resource-only suite does not render/download sprites. Avoid
            # coupling its runner to unrelated presentation autoload globals.
            runner = "extends Node\nfunc _ready() -> void:\n\t_run.call_deferred()\nfunc _run() -> void:\n\tvar results := {}\n"
        if android_choice:
            runner = runner.replace("\tvar results := {}", '\tOS.set_environment("ANDROID_VISUAL_CHOICE_CAPTURE", "user://android-visual-choice.png")\n\tvar device := FileAccess.open("user://android-visual-choice-device.json", FileAccess.WRITE)\n\tdevice.store_string(JSON.stringify({"device": OS.get_model_name(), "renderer": RenderingServer.get_current_rendering_method(), "experimental_feature": OS.has_feature("android_3d_experimental"), "supports_models": get_node("/root/SettingsManager").supports_3d_presentation()}))\n\tdevice.close()\n\tvar results := {}')
        if coop_sprites:
            runner = runner.replace('"front": origin + "/qa-sprites/front", "back": origin + "/qa-sprites/back"',
                                    ', '.join(f'"{side}": origin + "/qa-sprites/{side}-0123456789ab"'
                                              for side in ["front", "back", "shiny_front", "shiny_back"]))
        if validation:
            # Select an allowlisted case only. A separate process prevents shared
            # caches and retained arenas from contaminating the next sample.
            if args.android_world_release:
                # No run-as on a non-debuggable APK. Only run the synthetic, offline city.
                runner += '\tvar selected := "world"\n'
                if args.world_soak:
                    runner += '\tget_tree().root.set_meta("validation_world_soak", true)\n'
                if args.world_idle:
                    runner += '\tget_tree().root.set_meta("validation_world_idle", true)\n'
            else:
                runner += '\tvar selected := FileAccess.get_file_as_string("user://validation-case.txt").strip_edges()\n'
            runner += '\tvar paths := ' + repr(dict(zip(CASES, paths))).replace("'", '"') + '\n'
            runner += '\tif not paths.has(selected):\n\t\tpush_error("Missing or invalid validation case")\n\t\treturn\n'
            runner += '\tfor path: String in [paths[selected]]:\n'
        else:
            runner += "\tfor path: String in " + repr(paths).replace("'", '"') + ":\n"
        runner += "\t\tvar check: Node = load(path).new()\n\t\tadd_child(check)\n\t\tvar code: int = await check.completed\n\t\tresults[path.get_file()] = code\n"
        if args.android_world_release:
            # Godot truncates Android log lines at 1023 bytes. Leave room for offsets.
            runner += (
                '\t\tif code == 0:\n'
                '\t\t\tvar payload := Marshalls.raw_to_base64(JSON.stringify(check.report).to_utf8_buffer())\n'
                '\t\t\tconst CHUNK := 800\n'
                '\t\t\tfor offset in range(0, payload.length(), CHUNK):\n'
                '\t\t\t\tprint("WORLD_RESULT ", offset, " ", payload.length(), " ", payload.substr(offset, CHUNK))\n'
            )
        if android_tab:
            runner += "\t\tif code != 0:\n\t\t\tbreak\n"
        if not mobile_collapse and not android_3d:
            runner += "\t\tcheck.queue_free()\n"
        runner += "\t\tawait get_tree().process_frame\n"
        runner += "\tvar report_file := FileAccess.open(\"user://battle-entry-qa-results.json\", FileAccess.WRITE)\n\treport_file.store_string(JSON.stringify(results))\n\tif OS.has_feature(\"web\"):\n\t\tJavaScriptBridge.eval(\"window.battleEntryQA = \" + JSON.stringify(results), true)\n\tprint(\"BATTLE_ENTRY_WEB_QA_COMPLETE \", JSON.stringify(results))\n"
        runner = runner.replace("battle-entry-qa-results.json", report_name)
        if mobile_collapse:
            runner = runner.replace("BATTLE_ENTRY_WEB_QA_COMPLETE", "MOBILE_COLLAPSE_QA_COMPLETE")
        if coop_sprites:
            runner = runner.replace("BATTLE_ENTRY_WEB_QA_COMPLETE", "COOP_SPRITE_QA_COMPLETE")
        if android_3d:
            runner = runner.replace("BATTLE_ENTRY_WEB_QA_COMPLETE", "ANDROID_3D_QA_COMPLETE")
        (generated / "runner.gd").write_text(runner)
        (generated / "runner.tscn").write_text('[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://scripts/battle_entry_qa_generated/runner.gd" id="1"]\n[node name="BattleEntryQA" type="Node"]\nscript = ExtResource("1")\n')
        config = originals[project].decode()
        config = re.sub(r'^run/main_scene=.*$', 'run/main_scene="res://scripts/battle_entry_qa_generated/runner.tscn"', config, flags=re.M)
        if args.platform == "android":
            if validation:
                config = config.replace("res://scripts/services/web_pokemon_sprite_service.gd",
                                        "res://scripts/battle_entry_qa_generated/validation_sprite_service.gd")
            for service in ["android_music_pack_service", "android_apk_update_service"] + (["client_crash_report_service"] if mobile_collapse or coop_sprites or android_3d or android_choice or offline_diagnostic else []):
                wrapper = generated / (service + "_offline.gd")
                wrapper.write_text('extends "res://scripts/services/' + service + '.gd"\nfunc _ready() -> void:\n\tpass\n')
                if service == 'client_crash_report_service':
                    wrapper.write_text(wrapper.read_text() + 'func _enter_tree() -> void:\n\tpass\n')
                config = config.replace('res://scripts/services/' + service + '.gd', 'res://scripts/battle_entry_qa_generated/' + wrapper.name)
            if android_3d and not (android_arenas or android_textures or android_pairs or android_moves or android_gpu or android_quality):
                wrapper = generated / "pilot_model_service.gd"
                wrapper.write_text('extends "res://scripts/services/on_demand_3d_bundle_service.gd"\nvar completed_downloads: Array[Dictionary] = []\nfunc _selected_release() -> Dictionary:\n\treturn RELEASE_V11.data\nfunc _publish_verified_download(absolute: String, expected: int, digest: String) -> String:\n\tvar error := super._publish_verified_download(absolute, expected, digest)\n\tif error.is_empty():\n\t\tcompleted_downloads.append({"file": absolute.get_file(), "bytes": expected, "sha256": digest})\n\treturn error\n')
                config = config.replace('res://scripts/services/on_demand_3d_bundle_service.gd', 'res://scripts/battle_entry_qa_generated/' + wrapper.name)
                config = re.sub(r'^config/name=.*$', 'config/name="' + app_name + '"', config, flags=re.M)
            if coop_sprites:
                wrapper = generated / "mobile_asset_service_offline.gd"
                wrapper.write_text('extends "res://scripts/services/mobile_asset_service.gd"\nfunc release_prefix() -> String:\n\treturn "http://127.0.0.1:8091/"\n')
                config = config.replace('res://scripts/services/mobile_asset_service.gd', 'res://scripts/battle_entry_qa_generated/' + wrapper.name)
        if android_quality:
            # Only transport changes in this private APK. All pinned size/hash,
            # trusted-index and model/arena integrity checks remain production code.
            origin_helper = 'func _quality_usb_origin() -> String:\n\tvar fixture: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://android-quality-fixture.json"))\n\tvar port := int(fixture.get("port", 0)) if fixture is Dictionary else 0\n\treturn "http://127.0.0.1:%d/" % port if port >= 1024 and port <= 65535 else "http://127.0.0.1:1/"\n'
            wrapper = generated / "quality_usb_gateway.gd"
            wrapper.write_text('extends "res://scripts/services/gateway_api_config.gd"\n' + origin_helper + 'func get_base_url() -> String:\n\treturn _quality_usb_origin().rstrip("/")\n')
            config = config.replace('res://scripts/services/gateway_api_config.gd', 'res://scripts/battle_entry_qa_generated/' + wrapper.name)
            wrapper = generated / "quality_usb_battle_api.gd"
            wrapper.write_text('extends "res://scripts/battle/battle_api/battle_api_config.gd"\n' + origin_helper + 'func get_base_url() -> String:\n\treturn _quality_usb_origin().rstrip("/")\n')
            config = re.sub(r'^BattleApiConfig=.*$', 'BattleApiConfig="*res://scripts/battle_entry_qa_generated/' + wrapper.name + '"', config, flags=re.M)
            source_commit = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
            config = re.sub(r'^config/build_id=.*$', 'config/build_id="android-quality-' + source_commit[:12] + '"', config, flags=re.M)
            wrapper = generated / "quality_usb_models.gd"
            wrapper.write_text('extends "res://scripts/services/on_demand_3d_bundle_service.gd"\n' + origin_helper + 'func _start_download_request(url: String) -> Error:\n\tif not url.begins_with(BASE_URL):\n\t\treturn ERR_INVALID_PARAMETER\n\treturn active_request.request(_quality_usb_origin() + url.trim_prefix(BASE_URL))\n')
            config = config.replace('res://scripts/services/on_demand_3d_bundle_service.gd', 'res://scripts/battle_entry_qa_generated/' + wrapper.name)
            wrapper = generated / "quality_usb_environment.gd"
            source = (ROOT / "scripts/services/android_3d_environment_service.gd").read_text()
            source = source.replace('"https://updates.pokeaether.com/" + str(pin.object_key)', '_quality_usb_origin() + str(pin.object_key)')
            wrapper.write_text(source + "\n" + origin_helper)
            config = config.replace('res://scripts/services/android_3d_environment_service.gd', 'res://scripts/battle_entry_qa_generated/' + wrapper.name)
            wrapper = generated / "quality_usb_mobile_assets.gd"
            wrapper.write_text('extends "res://scripts/services/mobile_asset_service.gd"\n' + origin_helper + 'func release_prefix() -> String:\n\treturn _quality_usb_origin()\n')
            config = config.replace('res://scripts/services/mobile_asset_service.gd', 'res://scripts/battle_entry_qa_generated/' + wrapper.name)
        if renderer_diagnostic:
            config = re.sub(r'^config/name=.*$', 'config/name="' + app_name + '"', config, flags=re.M)
            config = re.sub(r'^renderer/rendering_method.mobile=.*$', 'renderer/rendering_method.mobile="' + args.android_renderer + '"', config, flags=re.M)
        if android_choice:
            config = re.sub(r'^config/name=.*$', 'config/name="' + app_name + '"', config, flags=re.M)
        if (android_budget or android_textures or android_pairs) and args.emulator_frame_pacing_off:
            # The AVD switches GPU backends between probes. Ignore its stale
            # driver shader binaries, without removing or transferring caches.
            config = config.replace("[rendering]", "[rendering]\nshader_compiler/shader_cache/enabled=false")
        if args.emulator_frame_pacing_off:
            setting = "window/frame_pacing/android/enable_frame_pacing"
            if re.search(r"^" + re.escape(setting) + r"=.*$", config, re.M):
                config = re.sub(r"^" + re.escape(setting) + r"=.*$", setting + "=false", config, flags=re.M)
            else:
                config = config.replace("[display]", "[display]\n" + setting + "=false")
        project.write_text(config)
        preset = originals[presets].decode()
        source_index = 3 if args.platform == 'web' else 7
        start = preset.index(f'[preset.{source_index}]')
        end = preset.index(f'[preset.{source_index + 1}]', start)
        next_index = max(int(value) for value in re.findall(r'\[preset\.(\d+)\]', preset)) + 1
        selected = preset[start:end].replace(f'[preset.{source_index}', f'[preset.{next_index}')
        selected = re.sub(r'^name=.*$', 'name="' + title + '"', selected, flags=re.M)
        selected = re.sub(r'^html/custom_html_shell=.*$', 'html/custom_html_shell=""', selected, flags=re.M)
        if args.platform == "android":
            if args.sdk is None:
                raise ValueError("Android diagnostic requires --sdk")
            selected = selected.replace(f'[preset.{next_index}.options]', f'[preset.{next_index}.options]\ncustom_template/debug="{args.templates / 'android_debug.apk'}"\ncustom_template/release="{args.templates / 'android_release.apk'}"')
            if not android_quality:
                selected = selected.replace('gradle_build/use_gradle_build=true', 'gradle_build/use_gradle_build=false')
            for architecture in ["armeabi-v7a", "arm64-v8a", "x86", "x86_64"]:
                selected = re.sub(r'^architectures/' + re.escape(architecture) + r'=.*$',
                                  'architectures/' + architecture + '=' + ('true' if architecture == args.architecture else 'false'),
                                  selected, flags=re.M)
            selected = selected.replace('package/unique_name="com.pokeaether.game"', 'package/unique_name="' + package + '"')
            selected = selected.replace('package/name="PokeAether"', 'package/name="' + app_name + '"')
            if args.android_world_release:
                # Never sign the QA build with an Android release identity.
                selected = selected.replace("package/signed=true", "package/signed=false")
                if "package/signed=false" not in selected or f'package/unique_name="{package}"' not in selected:
                    raise ValueError("Expected the unsigned local validation preset")
            if android_3d:
                selected = re.sub(r'^custom_features=.*$', 'custom_features="android_v1,android_3d_pilot' + (',android_arena_pilot' if android_arenas else '') + (',android_battle_budget' if android_budget else '') + (',android_battle_budget_gl' if android_budget and args.android_renderer == 'gl_compatibility' else '') + (',android_outdoor_colour_baseline' if args.outdoor_colour_baseline else '') + (',android_texture_residency' if android_textures else '') + (',android_model_pairs' if android_pairs else '') + (',android_tab_benchmark' if android_tab else '') + '"', selected, flags=re.M)
                if android_gpu:
                    selected = re.sub(r'^custom_features=.*$', 'custom_features="android_v1,android_3d_experimental,android_gpu_isolation"', selected, flags=re.M)
                if android_quality:
                    selected = re.sub(r'^custom_features=.*$', 'custom_features="android_v1,android_3d_experimental,android_quality_benchmark' + (',android_3d_move_warmup' if args.entry_move_warmup else '') + '"', selected, flags=re.M)
                release_version = re.search(r'^config/version="([^"]+)"$', originals[project].decode(), re.M).group(1)
                selected = re.sub(r'^version/name=.*$', 'version/name="' + release_version + '-3d-pilot.1"', selected, flags=re.M)
            if android_choice:
                selected = re.sub(r'^custom_features=.*$', 'custom_features="android_v1,android_3d_experimental"', selected, flags=re.M)
            if validation:
                selected = selected.replace('include_filter="', 'include_filter="scripts/battle_entry_qa_generated/replay.zip,')
            if validation or android_memory or android_stalls:
                selected = selected.replace('include_filter="', 'include_filter="scripts/battle_entry_qa_generated/sheets.zip,')
            if mobile_collapse or android_moves or offline_diagnostic:
                selected = selected.replace('permissions/internet=true', 'permissions/internet=false')
                selected = selected.replace('permissions/access_network_state=true', 'permissions/access_network_state=false')
            editor_settings = Path(os.environ["XDG_CONFIG_HOME"]) / "godot/editor_settings-4.6.tres"
            editor_settings.parent.mkdir(parents=True, exist_ok=True)
            original_editor = editor_settings.read_bytes() if editor_settings.exists() else None
            editor_settings.write_text('[gd_resource type="EditorSettings" format=3]\n[resource]\nexport/android/android_sdk_path = "' + str(args.sdk.resolve()) + '"\nexport/android/java_sdk_path = "' + str(args.java.resolve()) + '"\n')
        presets.write_text(preset + "\n" + selected)
        with (output / "export.log").open("w") as log:
            if args.suite == "web-performance":
                subprocess.run(["godot", "--headless", "--log-file", str(output / "fixture.log"), "--path", str(ROOT),
                                "--script", "res://tools/performance/web_map_fixture.gd", "--", str(output)],
                               stdout=log, stderr=subprocess.STDOUT, check=True)
            if android_3d or mobile_hotbar:
                scripts = ([paths[0]] if mobile_hotbar else (paths.copy() if android_pairs else [paths[0]]))
                if android_pairs:
                    scripts.append("res://scripts/battle_entry_qa_generated/runner.gd")
                for script in scripts:
                    subprocess.run(["godot", "--headless", "--log-file", str(output / (Path(script).stem + "-parse.log")), "--path", str(ROOT),
                                    "--script", script, "--check-only"],
                                   stdout=log, stderr=subprocess.STDOUT, check=True)
            command = ["godot", "--headless", "--log-file", str(output / "engine-export.log"), "--path", str(ROOT)]
            android_file = "hotbar-qa.apk" if mobile_hotbar else ("coop-sprite-qa.apk" if coop_sprites else ("mobile-collapse-qa.apk" if mobile_collapse else "battle-entry-qa.apk"))
            if android_3d:
                android_file = "android-arena-pilot.apk" if (android_arenas or android_textures) else "android-3d-pilot.apk"
            if android_pairs:
                android_file = "android-model-pairs.apk"
            if android_tab:
                android_file = "android-tab-benchmark.apk"
            if android_choice:
                android_file = "android-visual-choice.apk"
            if android_moves:
                android_file = "android-move-probe.apk"
            if android_gpu:
                android_file = "android-gpu-benchmark.apk"
            if android_quality:
                android_file = "android-quality-benchmark.apk"
            if android_memory:
                android_file = "android-memory.apk"
            if android_crowd:
                android_file = "android-crowd.apk"
            if android_stalls:
                android_file = "android-stalls.apk"
            if android_profiles:
                android_file = "android-profiles.apk"
            if android_advice:
                android_file = "android-advice.apk"
            if validation:
                android_file = "android-validation.apk"
            if android_session:
                android_file = "android-session.apk"
            if move_budget:
                android_file = "android-move-budget.apk"
            if model_memory:
                android_file = "android-model-memory.apk"
            if arena_quality:
                android_file = "android-arena-quality.apk"
            if args.android_world_release:
                android_file = f"android-world-{world_variant}-qa.apk"
            command += ["--export-release" if args.web_release or args.android_world_release else "--export-debug", title, str(output / ("index.html" if args.platform == "web" else android_file))]
            environment = os.environ.copy()
            if android_quality:
                environment["JAVA_HOME"] = str(args.java.resolve())
                environment["ANDROID_HOME"] = str(args.sdk.resolve())
                environment["GRADLE_USER_HOME"] = str(ROOT.parent / ".runtime/gradle")
                environment["GRADLE_OPTS"] = "-Dorg.gradle.daemon=false -Dorg.gradle.workers.max=1 -Dorg.gradle.jvmargs=-Xmx1536m"
            subprocess.run(command, env=environment, stdout=log, stderr=subprocess.STDOUT, check=True)
            if args.android_world_release:
                signer = args.sdk / "build-tools/35.0.1/apksigner"
                key = Path(os.environ["XDG_DATA_HOME"]) / "godot/keystores/debug.keystore"
                apk = output / android_file
                subprocess.run([signer, "sign", "--ks", key, "--ks-key-alias", "androiddebugkey",
                                "--ks-pass", "pass:android", apk], stdout=log, stderr=subprocess.STDOUT, check=True)
                subprocess.run([signer, "verify", apk], stdout=log, stderr=subprocess.STDOUT, check=True)
        print(f"{title} {args.platform} diagnostic exported:", output)
    finally:
        for file, content in originals.items():
            if content is None:
                file.unlink(missing_ok=True)
            else:
                file.write_bytes(content)
        shutil.rmtree(generated)
        if editor_settings is not None:
            if original_editor is None:
                editor_settings.unlink(missing_ok=True)
            else:
                editor_settings.write_bytes(original_editor)
        project_lock.close()

if __name__ == "__main__":
    main()
