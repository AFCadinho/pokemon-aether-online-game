# Mewtwo story armor

The 13 rigid plates are a 3D interpretation of the supplied front sprite.
Side and rear details are inferred. The plates follow the base Mewtwo rig
and the visor has a local pulse. The 2D view uses the static front sprite.

## Story encounter

To opt a scripted NPC into this effect, give its backend trainer definition
a regular, non-shiny Mewtwo and the following options.

```json
{
  "battleOptions": {
    "teamPreview": false,
    "storyMewtwoArmor": true
  }
}
```

The server returns the visual flag on initial entry and resume. It omits it
for rematches and keeps it out of the simulator. The setting applies to
every regular Mewtwo on the opponent's side of this single battle. Use a
dedicated story NPC with one Mewtwo. Player Pokémon, stats, saves, moves
and the model catalog stay unchanged. No existing encounter opts in.

## Armor break

The first damage event leaving Mewtwo alive below half HP releases the armor.
An exact half or a direct knockout skips the effect. Each hit uses its own HP
snapshot. A later heal or switch does not restore the armor. On reconnect
the current team and retained damage history determine the appearance
without replaying the animation. Use the standard Mewtwo name for the NPC
so historical event targets match the opponent.

The effect is cosmetic. With animations off, fast reconciliation or an
active Substitute, the appearance changes immediately. The 3D camera
moves only when move camera motion is enabled. The 2D and 3D effects
share the same reveal timing and respect battle playback speed.

## Local review

From the workspace, use an assigned slot and an absolute path to the v16
Mewtwo base pack. The viewer checks the pack hash and mounts it read-only.

```sh
ops/worktrees/slot-env "$SLOT" -- godot --path ".worktrees/$SLOT/frontend" \
  --script res://tools/story_armor/preview.gd -- "$MEWTWO_PCK"
```

Drag to orbit, scroll to zoom, press Space to toggle armor and Escape to
exit. Keys 1–8 select idle, two physical attacks, special attack, damage,
sleep, faint start and faint loop. Add `--headless` before `--script` to
compare each attachment with its animated joint in 72 poses. Inspect plate
clearance visually.

The battle fixture uses a local trainer response with Mewtwo on both sides.
Omit both arguments after `--` for the 2D checks alone. The screenshot
directory is optional and must already exist.

```sh
ops/worktrees/slot-env "$SLOT" -- godot --path ".worktrees/$SLOT/frontend" \
  --script res://tests/story_mewtwo_armor_check.gd -- "$MEWTWO_PCK" "$SCREENSHOT_DIR"
```
