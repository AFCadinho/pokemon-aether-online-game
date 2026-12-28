# Android on-demand assets

Android now keeps all native maps and the small HOME placeholder in the APK,
while HOME icons, normal Pokémon cries, the login video and indoor 2D battle
videos load individually from the immutable asset release pinned to the signed
APK. Unused anime cries are excluded. Desktop loading and browser trade restrictions are unchanged.

Android builds stamp `application/config/android_asset_build_id` with their
immutable APK build ID. `MobileAssetService` downloads
`https://web-assets.pokeaether.com/android/releases/BUILD_ID/mobile-assets/catalog.json`
without needing a browser release. Unstamped local builds retain the active
`web-release-config.json` fallback. The manifest records exact
byte sizes and SHA-256 checksums for the existing `home-icons/` and
`browser-audio/assets/audio/sfx/pokemon_cries/` objects, plus
`login-media/world.ogv` and `battle-media/<environment_id>.ogv`. Android
uses the original Theora files. Indoor battles immediately display the matching
bundled still. The performance profile keeps it and skips video downloads.
Other profiles request the animation when the 2D background is visible.

The app-owned `user://mobile-assets-v1` cache has a 256 MiB payload limit. It
coalesces concurrent downloads, verifies checksums, commits completed files
atomically, removes corrupt files and evicts the least recently used unpinned
files. Active login and battle videos remain pinned until the screen exits or the
environment changes. Immutable battle sprite sheets and metadata use the same
cache with their existing content validation. A cached release configuration allows cached
assets to be used if refreshing the configuration fails. Music continues using
its existing persistent pack service.

HOME icons use mutable placeholders and load when visible. Cries are prefetched
with queued battle sprites; a slow first cry download is retained but not played
more than 1.5 seconds after the triggering action. The login form stays usable
while the video downloads and retains the existing static fallback on failure.
The video must finish downloading before native playback can begin.

## Building and release ordering

Before Android import/export, run `python3 tools/prepare_android_assets.py` to
create the bundled cry availability index. The Android workflow does this and
checks both the cache/media behavior and actual APK contents.

For a local asset review payload, run:

```sh
python3 tools/prepare_android_assets.py --asset-output builds/android-demand-assets
```

The Android build workflow retains both the signed candidate and its matching
native asset payload. Run `Prepare Android test download` with the successful
main candidate run ID. It uploads the verified assets to the browser asset
bucket under `android/releases/BUILD_ID/`, separate from browser retention,
then uploads and verifies the
signed APK in the updates bucket. It does not replace any updater manifest,
Pages deployment, or active browser configuration. Test the resulting direct
APK link on a device before running the existing `Publish Android release`
workflow for that same candidate. The regular web pipeline can still include
native assets, but Android publication does not depend on publishing the
browser game.

`Publish Android release` downloads the matching asset payload and verifies its
public native catalog and HOME, cry and video samples before activating the
updater manifest. If assets have not been prepared for that exact build, publication
stops; run `Prepare Android test download` for the candidate first.

If an already active APK is missing its immutable assets, use `Prepare Android
test download` with that APK's original build run and `repair_active_assets=true`.
The repair requires the candidate manifest to equal the current public Android
manifest, validates the original payload, uploads its assets and catalog, and
checks public samples. It skips APK uploading and leaves the updater manifest
unchanged. A changed active release stops the repair. For a read-only local plan,
run `prepare_android_test_download.py --plan-active-assets` from the directory
containing the original `release/` and `android-assets/` artifacts with the
candidate source SHA, build run ID and attempt environment variables set.

The signed candidate also records the currently published Android build ID as
its only approved test compatibility identity. On a version rejection during
login or session restoration it retries once using that identity. After the
candidate is published, the same APK switches back to its own immutable build
ID. Any unrelated later required build still follows the normal update gate.
The test-download workflow rejects a candidate if the active Android build has
changed since its build. This does not change backend version enforcement.

Keep the current Android map files bundled. Browser map packs are exported for
a different target; using them on Android requires a separately verified native
pack pipeline and transition tests.

## Focused verification

Run Godot and local fixture checks through the assigned slot environment:

- `tests/mobile_asset_cache_check.gd`: restart, integrity, budget and pinned files.
- `tools/check_mobile_assets.py`: real loopback HTTP, coalescing, restart, failed
  responses, size limits and standalone Ogg/Theora decoding.
- `tools/check_android_demand_export.py FILE.apk` (or an Android-target PCK):
  verify that raw assets and their native imports are absent, while the
  placeholder, cry index and Route 5 remain available.

The same-source Android-target export comparison for this change measured
299.99 MiB before and 151.24 MiB after. These are uncompressed Godot PCK sizes,
not APK download sizes. A newly signed APK and physical-device testing remain
release checks; this workstation has no available Android SDK on its configured
paths or attached device tooling.
