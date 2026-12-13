# Pokémon skins · Summary prototype

The interactive party Summary exposes **Skins** in Godot debug builds.
The preview lives for the lifetime of the UI overlay. It never writes to the
party, save, Bag, held-item slot, battle payload or multiplayer presence.
Read-only cards and release clients keep their existing controls.

## Clone Collection

| Exact species | Skin ID | Reserved item ID |
| --- | --- | --- |
| charizard | charizard-clone | skin-charizard-clone |
| blastoise | blastoise-clone | skin-blastoise-clone |
| venusaur | venusaur-clone | skin-venusaur-clone |

The empty ID selects Original. The item IDs are reserved for later inventory
work. They do not grant any items. Rarity, price and distribution are undecided.

- Select a row to preview. Leaving the tab cancels an unconfirmed choice.
  Equip or remove to keep the appearance across tabs and reopened party cards.
- The local fixture supplies one of each skin. A second Pokémon can preview
  a locked copy. Removing the skin makes it available on the other card.
- The catalog uses exact form keys. Mega forms and other unsupported species
  keep their own art. Evolution and permanent ownership rules belong to the
  future server implementation.
- In 2.5D and 3D the existing Summary viewer loads the normal model for a
  clone, even on a shiny. Original restores the Pokémon's own variant.
  The shiny flag and badge are preserved. The 2D portrait remains unchanged.
  The four follower animations can be inspected in every presentation mode.
- Material overrides belong to one actor. Missing masks leave its original
  materials intact. Unavailable 3D models use the Summary's existing 2D
  fallback. Missing sheets fall back to the normal follower lookup.

## Adding art

Register an exact species, stable ID, reserved item ID, name key, sheet path
and model script in `scripts/services/pokemon_skin_catalog.gd`. Localize
the name in all four catalogs. The model script must support reversible
per-instance `apply` and `restore` operations. Recheck UVs and material names
when replacing a base model.

Follower sheets live in `assets/pokemon_skins/<skin-id>.png`. Each has four
64 px frames per direction, ordered down, left, right, up. The approved
sheets are reproducible with `tools/clone_skin_preview/followers.gd`.
See [the offline reviewer](../tools/clone_skin_preview/README.md).

## Focused checks

Use the assigned slot and run `tests/pokemon_summary_skins_check.gd` with
Godot through `ops/worktrees/slot-env`. Headless mode checks controls and
sprites without model downloads. For the graphics check set
`SUMMARY_MODEL_CATALOG` to an existing local runtime catalog containing all
three normal models and shiny Charizard. Use the compatibility renderer.
Set `SKIN_CAPTURE` to an existing output directory to capture the cards.
