from contextlib import redirect_stdout
import io
import json
from unittest.mock import patch
from pathlib import Path
import sys
import tempfile
import unittest

from tools.build_web_preview import (
    MAX_EXCEPTION_BYTES,
    MAX_INITIAL_BYTES,
    ROOT,
    copy_browser_audio,
    copy_web_shell_assets,
    initial_size_limit,
    pack_size_report,
    parse_export_progress,
    run_export,
    write_browser_audio_catalog,
    validate_external_audio_pack,
    validate_sprite_only_pack,
    validate_world_map_export_partition,
)


class SpriteOnlyPackTests(unittest.TestCase):
    def test_native_tables_stay_out_of_web(self):
        validate_sprite_only_pack({'data/model_pair_pilot.json', 'data/moves.json'})
        for name in ('scripts/battle/battle_ui/reviewed_model_catalog.json',
                     'data/battle_move_attachments_3d.json.remap',
                     'data/model_pair_catalog.json', 'data/model_pair_geometry_catalog.json',
                     'data/model_pair_release_v17_catalog.json',
                     'data/approved_3d_bundles_v17_index.json',
                     'resources/battle/model_animations/test.res',
                     'data/model_pair_qualified.json', 'data/model_pair_geometry.json',
                     'data/shared_model_readiness_checks.json'):
            with self.subTest(name=name), self.assertRaisesRegex(RuntimeError, '3D metadata'):
                validate_sprite_only_pack({name})

    def test_build_inputs_stay_out_of_the_game_pack(self):
        for name in ('release/future/audit.json', 'res://release/index.json.remap',
                     'infrastructure/web/pokeaether-logo.webp.import', 'package.json', 'package-lock.json'):
            with self.subTest(name=name), self.assertRaisesRegex(RuntimeError, 'build-only'):
                validate_sprite_only_pack({name})

    def test_receipt_attributes_imports_without_double_counting(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            metadata = root / 'assets/ui/icon.png.import'
            metadata.parent.mkdir(parents=True)
            metadata.write_text('path="res://.godot/imported/icon.ctex"')
            with patch('tools.build_web_preview.ROOT', root):
                report = pack_size_report({
                    'assets/ui/icon.png.import': 20, '.godot/imported/icon.ctex': 2000,
                    '.godot/uid_cache.bin': 400, 'data/items.json': 100,
                }, 2600)
            self.assertEqual(report['folderBytes'], {'assets/ui': 2020, '.godot': 400, 'data': 100})
            self.assertEqual(report['largestFiles']['assets/ui/icon.png'], 2000)
            self.assertEqual(report['directoryAndPaddingBytes'], 80)


class WebMapPartitionPreflightTests(unittest.TestCase):
    def fixture(self, root, excluded=True, selected=True, uncatalogued=False):
        (root / 'docs').mkdir()
        (root / 'generated').mkdir()
        scene = 'res://scenes/ss_anne.tscn'
        catalog = {'areas': {'kanto_ss_anne_1f': {'scenePath': scene}}}
        if uncatalogued:
            catalog['areas']['kanto_new_map'] = {'scenePath': 'res://scenes/new.tscn'}
        (root / 'generated/world_access_catalog.json').write_text(json.dumps(catalog))
        (root / 'docs/browser-full-world-scope.json').write_text(json.dumps({
            'coreMapIds': [], 'extendedMapIds': ['kanto_ss_anne_1f'],
        }))
        (root / 'docs/browser-misty-scope.json').write_text(json.dumps({'additionalMapIds': []}))
        (root / 'export_presets.cfg').write_text(
            '[preset.3]\nname="Web Local Preview"\nexclude_filter="%s"\n[preset.3.options]\n'
            '[preset.5]\nname="Web Misty Maps Trial"\nexport_files=PackedStringArray()\n[preset.5.options]\n'
            '[preset.8]\nname="Web Extended Kanto Maps"\nexport_files=PackedStringArray(%s)\n[preset.8.options]\n'
            % ('scenes/**' if excluded else 'other/**', json.dumps(scene) if selected else '')
        )

    def test_wildcard_exclusions_and_selected_module_pass(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            self.fixture(root)
            validate_world_map_export_partition(root)

    def test_core_leak_fails_before_asset_preparation(self):
        from tools.build_web_preview import main
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            self.fixture(root, excluded=False)
            with patch('tools.build_web_preview.ROOT', root), patch.object(sys, 'argv', ['build_web_preview']), \
                    patch('tools.build_web_preview.prepare_home_icons') as prepare:
                with self.assertRaisesRegex(RuntimeError, 'core export exclusion.*kanto_ss_anne_1f'):
                    main()
                prepare.assert_not_called()
                self.assertFalse((root / 'builds').exists())

    def test_missing_module_selection_is_rejected(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            self.fixture(root, selected=False)
            with self.assertRaisesRegex(RuntimeError, 'export selection.*kanto_ss_anne_1f'):
                validate_world_map_export_partition(root)

    def test_new_catalog_map_requires_a_partition(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            self.fixture(root, uncatalogued=True)
            with self.assertRaisesRegex(RuntimeError, 'partition misses.*kanto_new_map'):
                validate_world_map_export_partition(root)

    def test_check_only_passes_without_preparing_assets_or_starting_godot(self):
        from tools.build_web_preview import main
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            self.fixture(root)
            with patch('tools.build_web_preview.ROOT', root), \
                    patch.object(sys, 'argv', ['build_web_preview', '--check-only']), \
                    patch('tools.build_web_preview.copy_browser_audio') as audio, \
                    patch('tools.build_web_preview.run_export') as export:
                main()
                audio.assert_not_called()
                export.assert_not_called()
                self.assertFalse((root / 'builds').exists())


class BuildWebPreviewProgressTests(unittest.TestCase):
    def test_normal_initial_size_limit_remains_312_mib(self):
        self.assertEqual(initial_size_limit(allow_exception=False, reason=None), (MAX_INITIAL_BYTES, None))
        self.assertEqual(MAX_INITIAL_BYTES, 312 * 1024 * 1024)

    def test_size_exception_is_opt_in_bounded_and_auditable(self):
        reason = 'Requested one-release browser exception for v0.3.87.'
        self.assertEqual(
            initial_size_limit(allow_exception=True, reason=reason),
            (MAX_EXCEPTION_BYTES, reason),
        )
        self.assertEqual(MAX_EXCEPTION_BYTES, 328 * 1024 * 1024)

    def test_size_exception_requires_reason(self):
        for reason in (None, '', 'too big'):
            with self.subTest(reason=reason), self.assertRaises(ValueError):
                initial_size_limit(allow_exception=True, reason=reason)

    def test_reason_without_exception_is_rejected(self):
        with self.assertRaises(ValueError):
            initial_size_limit(allow_exception=False, reason='one-off release')

    def test_plain_progress_line(self):
        self.assertEqual(parse_export_progress('[  42% ] savepack | Storing File'), (42, 'savepack'))

    def test_ansi_progress_line(self):
        line = '\x1b[92m[ DONE ]\x1b[39m old phase\n\x1b[90m[  97% ]\x1b[1msavepack\x1b[22m | File'
        self.assertIsNone(parse_export_progress(line))
        self.assertEqual(
            parse_export_progress('\x1b[90m[  97% ]\x1b[1msavepack\x1b[22m | File'),
            (97, 'savepack'),
        )

    def test_non_progress_output_is_ignored(self):
        self.assertIsNone(parse_export_progress('Godot Engine v4.6.2'))

    def test_export_relays_progress(self):
        output = io.StringIO()
        with tempfile.TemporaryDirectory() as directory, redirect_stdout(output):
            returncode = run_export(
                [sys.executable, '-c', "print('[  12% ] export | Working', flush=True)"],
                Path(directory) / 'export.log',
            )
        self.assertEqual(returncode, 0)
        self.assertIn('Godot export: 12% (export)', output.getvalue())

    def test_audio_catalog_lists_copied_resources(self):
        with tempfile.TemporaryDirectory() as directory:
            target = Path(directory) / 'generated/catalog.json'
            write_browser_audio_catalog([{'name': 'audio/sfx/pokemon_cries/PIKACHU.ogg'},
                                         {'name': 'battles/animations/hit.wav'}], target)
            self.assertEqual(json.loads(target.read_text()), [
                'res://assets/audio/sfx/pokemon_cries/PIKACHU.ogg',
                'res://assets/battles/animations/hit.wav'])

    def test_browser_audio_covers_procedural_2d_moves(self):
        recipes = json.loads((ROOT / 'data/battle_move_extensions_3d.json').read_text())['moves']
        expected = {cue['path'] for recipe in recipes.values() for cue in recipe['audio']}
        self.assertTrue(expected)
        expected.add('res://assets/battles/animations/bubble/PRSFX- Bubble.wav')  # Bubble Beam
        # Exercise real file discovery without duplicating the entire music library.
        with tempfile.TemporaryDirectory() as directory, patch('tools.build_web_preview.shutil.copy2'):
            output = Path(directory)
            catalog = output / 'catalog.json'
            write_browser_audio_catalog(copy_browser_audio(output), catalog)
            missing = expected.difference(json.loads(catalog.read_text()))
            self.assertEqual(len(missing), 0, f'Missing move sounds include {sorted(missing)[:3]}')

    def test_pack_guard_rejects_imported_and_raw_audio(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            metadata = root / 'assets/audio/cry.ogg.import'
            metadata.parent.mkdir(parents=True)
            metadata.write_text('path="res://.godot/imported/cry.ogg-hash.oggvorbisstr"')
            for name in ['assets/audio/cry.ogg', '.godot/imported/cry.ogg-hash.oggvorbisstr']:
                with self.subTest(name=name), patch('tools.build_web_preview.ROOT', root), \
                     patch('tools.build_web_preview.pack_entry_names', return_value=[name]):
                    with self.assertRaisesRegex(RuntimeError, 'embeds browser audio'):
                        validate_external_audio_pack(root / 'index.pck')
            with patch('tools.build_web_preview.ROOT', root), \
                 patch('tools.build_web_preview.pack_entry_names', return_value=['assets/ui/icon.png']):
                validate_external_audio_pack(root / 'index.pck')

    def test_shell_logo_is_copied_into_web_build(self):
        with tempfile.TemporaryDirectory() as directory:
            copied = copy_web_shell_assets(Path(directory))
            self.assertEqual(
                [path.name for path in copied],
                ['pokeaether-logo.webp', 'pokeaether-world-preview.webp'],
            )
            self.assertTrue(all(path.stat().st_size > 0 for path in copied))


if __name__ == '__main__':
    unittest.main()
