# Android model depth prepass

## Shipping Vulkan/Mobile correction (2026-10-25)

The October 21 fix below was present in the released source, but its physical
verification used GLES3. Regular Android exports use Vulkan/Mobile (see
`tools/android_release.py`); the connected SM-S938B was running client 0.3.120.
The GLES3 vendor/prepass settings do not enable an alpha depth prepass in Mobile.
Reproducing the original v16 Golem and Alakazam packs in an independent
Godot 4.6.2 Vulkan/Mobile APK still showed mouths and body surfaces through faces.

In Godot 4.6.2, Mobile puts alpha-prepass surfaces into the alpha color queue,
without an opaque camera-depth pass for those surfaces. Its alpha color pipeline
also disables depth writes for ordinary alpha without clipping. The previous
GLES setting therefore cannot resolve this rendering path:

- [Mobile surface queues and color-list construction](https://github.com/godotengine/godot/blob/4.6.2-stable/servers/rendering/renderer_rd/forward_mobile/render_forward_mobile.cpp)
- [Mobile alpha pipeline depth writes](https://github.com/godotengine/godot/blob/4.6.2-stable/servers/rendering/renderer_rd/forward_mobile/scene_shader_forward_mobile.cpp)

`android_model_depth.gd` now converts an actor's alpha-prepass
`StandardMaterial3D` surfaces to alpha scissor **only for Android + Mobile**.
Texture and vertex alpha still mask the authored cutouts, while the remaining
fragments write depth in the opaque pass. The material's existing cutoff is
retained. Each actor owns shallow material copies; source PackedScene resources,
shared textures, animation data and the v16 PCKs stay unchanged. The helper runs
for battle actors and Pokédex/Summary previews. Explicit alpha blending, custom
effect shaders and materials with disabled depth writing/testing are preserved.
The GLES settings remain for clients using Compatibility. Changing the shipping
renderer to GLES is inappropriate because of the previously observed native
Adreno shader-link crash during moves.

Focused verification:

- SM-S938B / Adreno 830, Vulkan 1.3.284, Godot 4.6.2: the **actual helper**
  embedded in `com.pokeaether.facemobile.slot_a`, independently of the game
  client. Same original PCK hashes as below; no account or service access.
- 24 source/fixed captures: both species, normal/shiny, `idle`,
  `special_attack`, and `sleep`, sampled at 50%; native viewport, 4x MSAA.
  All 12 fixed poses visually checked against the corresponding broken source.
- `android_model_depth_check.gd`: renderer/platform guard, actor-private
  materials, retained shared textures, cutoff/vertex-alpha settings, idempotence,
  material overrides and untouched authored effects.
- GPU `android_model_depth_render_check.gd`, Vulkan/Mobile on NVIDIA: reproduces
  far triangles overpainting a near surface, then verifies corrected occlusion
  and both texture-alpha and vertex-alpha holes, with MSAA disabled and at 4x.
- Existing material surface-order, Android quality/performance, and Android 3D
  entry-visibility checks.

Retained evidence: `.tmp/android-model-rendering/verified-helper/` contains
the phone log, 24 captures, normal/shiny contact sheets, frame samples and hashes.
The probe source/APK are in `.tmp/android-model-rendering/`; it was stopped after
capture. Camera bounds were measured on desktop to avoid Android native pose
baking. The ordinary installed game client was not replaced or started.

Remaining scope: a new ordinary Android APK is required to deliver this runtime
fix. Re-downloading model packs does not apply it. This is a focused model smoke,
not full-arena or lower-end GPU qualification. Alpha-prepass model surfaces now
use their hard alpha cutoff on Mobile; authored blended effect materials retain
their own rendering path. Other GPU families were not physically tested.

## Earlier GLES3 fix (2026-10-21)

Golem and Alakazam had overlapping facial and body surfaces on Android while
rendering correctly on desktop. Reproduced with the same v16 PCKs in an isolated
Godot 4.6.2 debug APK on SM-S938B / Adreno 830, OpenGL ES 3.2, driver
V@0800.64.8. The installed ordinary client was 0.3.116; it was not replaced.

The source materials use `TRANSPARENCY_ALPHA_DEPTH_PRE_PASS`. Godot's GLES3
configuration disables the depth prepass for matching GPU vendor names, including
Adreno. Its opaque color pass skips these transparent surfaces; without the
prepass their own overlapping triangles have no opaque depth to test against.
This exposes the mouth interior through the snout and hides eyes behind other
surfaces. CPU skinning and a shorter camera depth range did not fix it.

`project.godot` now enables the depth prepass explicitly on Android and clears
its vendor exclusion **only on Android**. Source materials, alpha, vertex colors,
animations and model packs are unchanged. Forcing opaque materials was rejected:
it fixed Golem but broke Alakazam's authored alpha masking.

Engine references (pinned 4.6.2):

- [GLES3 vendor exclusion](https://github.com/godotengine/godot/blob/4.6.2-stable/drivers/gles3/storage/config.cpp)
- [GLES3 depth and transparent passes](https://github.com/godotengine/godot/blob/4.6.2-stable/drivers/gles3/rasterizer_scene_gles3.cpp)

## Focused verification

- Physical phone: Golem and Alakazam, normal/shiny, `idle`, `special_attack`,
  `sleep` sampled at 50%: all 12 captures visually inspected after the fix.
- The APK logged the effective Android settings: prepass `true`, vendor exclusion
  empty. Tested the actual `.android` overrides, not just base desktop settings.
- Each fixed pose sampled 90 frame intervals at the phone's native viewport:
  p50 8.246–8.332 ms, p95 8.718–9.439 ms. This is a small isolated model smoke,
  **not** a full battle benchmark or a measurement of the incremental pass cost.
- `tests/android_quality_performance_check.gd` passed in slot-a.
- `git diff --check` passed.

Local retained evidence is in `.tmp/android-face-probe/`: `app/main.gd`,
`app/project.godot`, `face-probe.apk`, `verified-phone.log`, individual captures,
`contact.png`, and SHA-256 checks in `evidence.json`. The isolated package is
`com.pokeaether.faceprobe.slot_a`; it uses no game account or network service.
The final probe loads the original model packs from its own `user://`, renders
three poses of both appearances, and logs the effective settings and frame times.

Original v16 pack SHA-256:

- Golem: `79e45e2895e08a8374ceb61aeaa71093bda8c3921af8c9bc9a44802b0ae17604`
- Alakazam: `43a5ce10098e266c299cc9e1fa428b2096c959df327aecaa738fee4211fa864c`

## Remaining scope

The extra depth pass applies to Android scenes generally, so lower-end GPU and
full-arena performance still need release/device qualification. Other GPU families
were not physically tested. A new ordinary Android client build is needed to ship
the settings; reinstalling model packs alone cannot apply them.
