# Sevii Islands

Open [the atlas](../tools/sevii_preview.tscn) in Godot and press **F6**. It starts at One Island. Choose a map from the list or use the arrow keys. **Exits** follows the selected scene's actual destinations. **Back** returns to the previous scene. The atlas never moves a saved character.

For gameplay inspection on a local development server with staff access, select **Sevii Islands → One Island → Seagallop Ferry**. The map ID is `sevii_one_island`, and the point ID is `from_ferry`. The arrival faces north, one tile above the boarding area. Step onto either pier tile to choose another port. Three Island uses Three Isle Port. Both Navel Rock and Birth Island have ferry service.

## Authoring

- The artist sources live under `kanto/artist/exterior/towns/sevii_islands/`. Each generated scene retains the source path in its visual metadata. Reimport a changed TMX with the existing visual ID and preserve the separate [overworld scenes](../scenes/overworld/sevii/).
- The region contains 33 outdoor scenes, 39 dungeon scenes and 43 interiors. The lighthouse interior is a standalone design with no exterior entrance. All other maps are linked within Sevii. There is no Kanto route or change to the player starting area.
- Collision layers are empty for manual painting. Obstacles and Surf boundaries still need authoring in Godot. This pass covers scenery and travel. It does not populate shops, NPCs, encounters, story events or puzzles.
- Keep scene markers centered on their 32-pixel cells. The exit sets the arrival direction. The twelve wrong passages in Dotted Hole return to the first floor. Each pier has eight authorized routes sharing a single selector.
- Regenerate the world access catalog after changing transitions, and keep the account service copy in sync. The browser downloads the `sevii-maps` module separately. The focused Godot check is [sevii_region_check.gd](../tests/sevii_region_check.gd).
