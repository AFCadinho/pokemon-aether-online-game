"""Prepare HOME images, login media and indoor battle videos for local packaging."""
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess


def prepare_home_icons(root: Path, output: Path) -> int:
    destination = output / 'home-icons'
    if destination.exists():
        shutil.rmtree(destination)
    destination.mkdir(parents=True)
    catalog = {}
    for side, folder in [('normal', 'pokemon_home'), ('shiny', 'pokemon_home_shiny')]:
        files = sorted((root / 'assets/sprites/pokemon' / folder).glob('*.png'))
        if not files:
            raise RuntimeError(f'Missing HOME images: {folder}')
        catalog[side] = {}
        for source in files:
            # Hash filenames avoid case, accent and punctuation URL ambiguities.
            digest = hashlib.sha256(source.read_bytes()).hexdigest()
            target = destination / f'{digest}.png'
            if not target.exists():
                shutil.copy2(source, target)
            catalog[side][source.stem] = 'home-icons/' + target.name
    (destination / 'catalog.json').write_text(json.dumps(catalog, ensure_ascii=True) + '\n')
    return sum(path.stat().st_size for path in destination.iterdir())


def prepare_login_media(root: Path, output: Path, ffmpeg='ffmpeg') -> int:
    source = root / 'assets/video/login_background.ogv'
    if not source.is_file():
        raise RuntimeError('Missing login world video')
    destination = output / 'login-media'
    destination.mkdir(parents=True, exist_ok=True)
    # Keep the whole world tour, its source resolution and frame rate. H.264 is
    # decoded natively by the browser; faststart allows playing before EOF.
    digest = hashlib.sha256(source.read_bytes()).hexdigest()
    marker = destination / '.source-sha256'
    video = destination / 'world.mp4'
    poster = destination / 'poster.webp'
    if marker.is_file() and marker.read_text() == digest and video.is_file() and poster.is_file():
        return video.stat().st_size + poster.stat().st_size
    subprocess.run([ffmpeg, '-nostdin', '-v', 'error', '-y', '-i', str(source), '-an',
                    '-c:v', 'libx264', '-preset', 'medium', '-crf', '18', '-pix_fmt', 'yuv420p',
                    '-movflags', '+faststart', str(video)], check=True)
    subprocess.run([ffmpeg, '-nostdin', '-v', 'error', '-y', '-i', str(source),
                    '-frames:v', '1', '-c:v', 'libwebp', '-quality', '95', str(poster)], check=True)
    marker.write_text(digest)
    return video.stat().st_size + poster.stat().st_size


INDOOR_VIDEO_DIR = 'assets/video/battle/indoor/'


def indoor_video_ids(root: Path) -> set[str]:
    return {p.stem for p in (root / 'resources/battle/environments').glob('*.tres')
            if 'indoor_video = true' in p.read_text().splitlines()}


def validate_indoor_pack(root: Path, entries: set[str]) -> None:
    if any(name.startswith(INDOOR_VIDEO_DIR) for name in entries):
        raise RuntimeError('On-demand indoor battle videos leaked into export')
    for key in indoor_video_ids(root):
        if f'assets/background/battle/environments/{key}_fallback.jpg.import' not in entries:
            raise RuntimeError(f'Export is missing indoor battle still: {key}')


def prepare_battle_media(root: Path, output: Path) -> list[Path]:
    sources = {p.stem: p for p in (root / INDOOR_VIDEO_DIR).glob('*.ogv')}
    mismatch = indoor_video_ids(root).symmetric_difference(sources)
    if mismatch:
        raise RuntimeError(f'Indoor battle profiles and videos differ: {sorted(mismatch)}')
    for key, source in sources.items():
        if not re.fullmatch('[a-z0-9_]+', key) or not 0 < source.stat().st_size <= 8 * 1024 * 1024:
            raise RuntimeError(f'Invalid name or video outside web playback cache budget: {source}')
    destination = output / 'battle-media'
    if destination.exists():
        shutil.rmtree(destination)
    destination.mkdir(parents=True)
    return [shutil.copy2(source, destination / source.name) for source in sources.values()]


def prepare_mobile_assets(root: Path, output: Path) -> int:
    """Reuse the browser release's assets; native Godot needs the original Theora."""
    source = root / 'assets/video/login_background.ogv'
    target = output / 'login-media/world.ogv'
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(source, target)
    files = [p for folder in ('home-icons', 'browser-audio', 'login-media')
             for p in (output / folder).rglob('*') if p.is_file()
             and (folder == 'home-icons' or p == target or '/pokemon_cries/' in p.as_posix())]
    videos = prepare_battle_media(root, output)
    files.extend(videos)
    catalog = {p.relative_to(output).as_posix(): {
        'sha256': hashlib.sha256(p.read_bytes()).hexdigest(), 'size': p.stat().st_size
    } for p in sorted(files)}
    destination = output / 'mobile-assets/catalog.json'
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_text(json.dumps(catalog, ensure_ascii=True) + '\n')
    return target.stat().st_size + destination.stat().st_size + sum(p.stat().st_size for p in videos)
