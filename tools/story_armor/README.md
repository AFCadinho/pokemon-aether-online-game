# Mewtwo story armor preview

The armor is an original 3D interpretation of the supplied front sprite. The
back and side details are inferred. The GLB contains only rigid armor plates
in the base actor's rest pose. Each mesh is named after its attachment bone.
The local viewer mounts the hash-checked v16 base pack read-only and attaches
the plates outside the actor. It does not register a form or change battles,
trainer Pokémon, saves, the launcher, or the model catalog.

From the game workspace, use the assigned slot and an absolute path to the
local v16 Mewtwo base PCK.

```sh
ops/worktrees/slot-env "$SLOT" -- godot --path ".worktrees/$SLOT/frontend" \
  --script res://tools/story_armor/preview.gd -- "$MEWTWO_PCK"
```

Drag horizontally to orbit, scroll to zoom, and press Space to toggle armor.
Keys 1–5 select idle, physical attack, second physical attack, special attack,
and damage. Escape exits.

Add `--headless` before `--script` for the attachment check. It samples nine
poses per action and compares each mount with its animated joint. This checks
transform alignment, not clearance between plates. Review intersections
visually before using this prototype in a story encounter.
