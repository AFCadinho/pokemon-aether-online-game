# Pokémon skins

Open **Summary → Skins** to preview a compatible appearance, including skins
you do not own. **Bag → Cosmetics → Pokémon skins** shows the available
stacks. Choose a skin and an eligible party member to open the same preview.
Only the equip and remove buttons change ownership of a copy.

## Clone Collection

| Exact species | Skin ID | Item ID |
| --- | --- | --- |
| charizard | charizard-clone | skin-charizard-clone |
| blastoise | blastoise-clone | skin-blastoise-clone |
| venusaur | venusaur-clone | skin-venusaur-clone |

The catalog grants no items. Rarity, price and distribution are undecided.

- Leaving the tab cancels an unconfirmed choice. The server persists the
  equipped item on the Pokémon independently of held items and battle stats.
- A free copy can be traded. Equipping consumes one free copy, swapping returns
  the old one and removing or releasing returns the equipped copy to the Bag.
  Aethering also returns the donor’s skin and preserves the recipient’s skin.
  Remove the skin before trading, lending, mailing or listing the Pokémon.
- Only exact species match. Borrowed and rental Pokémon cannot equip skins.
  Box summaries display the saved appearance. Move a Pokémon to the party to
  change its skin before or after a battle.
- In 2.5D and 3D the existing Summary viewer loads the normal model for a
  clone, even on a shiny. Original restores the Pokémon's own variant.
  The shiny flag and badge are preserved. The 2D portrait remains unchanged.
  The four follower animations can be inspected in every presentation mode.
- Material overrides belong to one actor. Missing masks leave its original
  materials intact. Unavailable 3D models use the Summary's existing 2D
  fallback. Missing sheets fall back to the normal follower lookup.

## In the world and in battle

The lead Pokémon wears its skin in every overworld mode. Local and remote
followers share the same directional sheet and keep their shiny sparkles.
Presence updates include the skin even when position and species are unchanged.
The gateway verifies a skinned lead with the account service and caches the
result for up to 30 seconds. If verification fails, the ordinary follower is
shown.

The 3D Team Preview, 2.5D battles and 3D battles use the same skin catalog as
Summary. Two Pokémon of the same species can wear different skins. Switching
appearance replaces the rendered actor before arena lighting runs, reusing
the cached base scene. The shiny flag, 2D battle sprites, moves and stats
stay unchanged. Unsupported forms such as Mega Evolutions use their own art.

PvE uses the account party, PvP uses the saved roster, and co-op stores the
cosmetic alongside the participant’s slot in its checkpoint. Public views
only show a compatible skin for an already visible species. When adding new
items update the public allowlists in Showdown and the battle orchestrator.

## Persistence

Apply account-service migration `0344_pokemon_skin_items` before using the
endpoint. `PUT /game/pokemon/{id}/skin` requires both `itemId` and
`expectedSkinItemId`. JSON null means Original. A successful response returns
the Pokémon, party and inventory together. A repeated request for the current
skin is safe. A conflicting previous item returns HTTP 409. The client reads
`skinItemId` from the server payload and keeps preview choices local to a card.

## Adding art

Register an exact species, stable ID, item ID, name key, sheet path
and model script in `scripts/services/pokemon_skin_catalog.gd`. Localize
the name and item in all four languages. Register matching metadata in
`pokemon-data/data/items/pokemon-skins.json` in the backend. The model script must support reversible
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

Run `tests/pokemon_skin_rendering_check.gd` headlessly for followers and
slot resolution. With the compatibility renderer set `SUMMARY_MODEL_CATALOG`
to a reviewed battle runtime catalog with one entry per variant to exercise
Team Preview, both sides of the field and same-species switches.
