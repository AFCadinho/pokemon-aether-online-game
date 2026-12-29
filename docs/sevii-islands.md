# Sevii Islands

Open [the atlas](../tools/sevii_preview.tscn) in Godot and press **F6**. It starts at One Island. Choose a map from the list or use the arrow keys. **Exits** follows the selected scene's actual destinations. **Back** returns to the previous scene. The atlas never moves a saved character.

For gameplay inspection on a local development server with staff access, select **Sevii Islands → One Island → Seagallop Ferry**. The map ID is `sevii_one_island`, and the point ID is `from_ferry`. The arrival faces north, one tile above the boarding area. Step onto either pier tile to choose another port. Three Island uses Three Isle Port. Both Navel Rock and Birth Island have ferry service.

## Authoring

- The artist sources live under `kanto/artist/exterior/towns/sevii_islands/`. Each generated scene retains the source path in its visual metadata. Reimport a changed TMX with the existing visual ID and preserve the separate [overworld scenes](../scenes/overworld/sevii/).
- The region contains 33 outdoor scenes, 39 dungeon scenes and 43 interiors. The lighthouse interior is a standalone design with no exterior entrance. All other maps are linked within Sevii.
- Edit the hidden `Collision` and `Water` TileMapLayers directly in the overworld scenes. Paint solid obstacles at their bases. Use `Water` alone for navigable water and keep bridge decks, stairs and piers clear on both layers. NPCs and quest objects handle their own movement blocking.
- Keep scene markers centered on their 32-pixel cells. Keep the full exit width and arrival tile on the correct surface. At the map edge, retain the blocking cells just beyond the exit so players cannot leave the map if travel fails.
- The exit sets the arrival direction. The twelve wrong passages in Dotted Hole return to the first floor. Each pier has a single selector for the other eight ports. One Island also offers a return trip to Cinnabar.
- Regenerate the world access catalog after changing transitions, and keep the account service copy in sync. The browser downloads the `sevii-maps` module separately. The focused Godot check is [sevii_region_check.gd](../tests/sevii_region_check.gd).

## Battle scenery

Open [the arena viewer](../tools/sevii_arena_preview.tscn) in Godot and press **F6**. Select a location or use the arrow keys. Switch between 2D and 3D, set **Night** outdoors and use **Orbit** for the 3D camera. The four event locations can be previewed without starting a battle. The preview does not change saves or progression.

[Location groups](../scripts/battle/sevii_environments.gd) select the same [environment profile](../resources/battle/environments/sevii/) for both renderers. Fishing, Surf and water-bound trainers use the ocean or the Icefall Cave pool. Each Trainer Tower floor from 2F to 9F has its own palette. The [pixel art](../assets/background/battle/sevii/) uses a 480 × 300 background and transparent foreground per design. The [3D builder](../scripts/battle/arenas/maps/sevii/arena.gd) batches scenery by mesh and animation.

The [focused arena check](../tests/sevii_arenas_check.gd) exercises actual map and trainer metadata. Run it with a graphics driver to include the orbit clearance test. Godot’s headless renderer does not retain per-instance transforms.

## Population and encounters

Each map has residents and visible Pokémon. Their dialogue, including Pokémon cries, lives in the four localized `sevii/islanders.json` files in game-content. Residents and trainers use `npcs/sevii/islanders.json`. The two story chapters keep their separate quest actors. Visible Pokémon respond when approached and are independent of random battles.

The [FireRed and LeafGreen encounter records](https://github.com/PokeAPI/pokeapi/tree/master/data/v2/csv) inform the species, level ranges and relative weights in `battle-orchestrator/data/encounters/sevii`. Each method pools both versions, combines the weights of repeated slots and uses each species’ lowest and highest levels. The game applies its own rarity and fishing progression rules. The two stretches of Green Path and Outcast Island use nearby Water Path grass. The Tanoby chambers use the shared Unown species. The spa, puzzle rooms, homes and event islands have no random battles.

Paint the hidden `TallGrass` layer only beneath tall grass on `Visual/Grass`. Keep trainer sight lines and Pokémon movement clear of doors and ferry arrivals. Use water-bound trainers for swimmers. Regenerate the co-op trainer anchors and catalog when moving trainers, and update the co-op grass catalog when changing encounter grass.
