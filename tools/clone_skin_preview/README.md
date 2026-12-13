# Clone skin preview

Local art review for normal Charizard, Blastoise and Venusaur. The masks target
the body material names and UVs of the normal model pairs used for this review.
The reverse angles extrapolate the supplied references. The tools do not
register gameplay appearances, alter existing assets or implement items.

From the game workspace, use the assigned slot and supply three trusted local
model pair directories. Each contains the matching `asset.json` and
`candidate.pck` from the model tooling. Use a graphical session for the
turntable. The renderer uses Godot's compatibility renderer and the idle clip.

```sh
slot=slot-b
frontend="$PWD/.worktrees/$slot/frontend"
output="$PWD/.worktrees/$slot/.tmp/clone-review"
mkdir -p "$output"
ops/worktrees/slot-env "$slot" -- godot --headless --path "$frontend" \
  --script res://tools/clone_skin_preview/followers.gd -- "$output"
ops/worktrees/slot-env "$slot" -- godot --path "$frontend" \
  --rendering-method gl_compatibility --resolution 320x240 \
  --script res://tools/clone_skin_preview/render.gd -- "$output" 48 \
  "$CHARIZARD_PACK_DIR" "$BLASTOISE_PACK_DIR" "$VENUSAUR_PACK_DIR"
python3 "$frontend/tools/clone_skin_preview/build_preview.py" "$output" 48
```

Open `clone-skins.html` in the output directory. It embeds all frames and
sheets for offline review. Keep that file, the generated PNGs and WebPs
outside the source tree. The preview targets source checkouts only.

- `followers.gd` draws on a duplicate, checks alpha and the 2× pixel grid,
  and builds the standard idle and walk animations for all four directions.
- `scripts/services/clone_model_skin.gd` applies instance overrides to standard materials on the
  preview actor. The renderer checks that all required masks were applied
  and that removing them restores the original active materials.
- The turntable samples two idle cycles per rotation. It is a sequence of
  rendered views, so changing the angle also changes the animation phase.
