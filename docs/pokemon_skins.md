# Pokémon skins

Open **Summary → Skins** to preview a compatible appearance, including skins
you do not own. **Bag → Cosmetics → Pokémon skins** shows the available
stacks. Choose a skin and an eligible party member to open the same preview.
Previewing a skin leaves the Bag unchanged.

## Clone Collection

| Exact species | Skin ID | Item ID |
| --- | --- | --- |
| charizard | charizard-clone | skin-charizard-clone |
| blastoise | blastoise-clone | skin-blastoise-clone |
| venusaur | venusaur-clone | skin-venusaur-clone |

Visit the **Item Prizes** counter on the right in Celadon Prize Corner.
Each redemption costs **2,000 Casino Tokens** and adds one tradeable skin
to the Bag. You can redeem additional copies and equip a matching Pokémon
later. The Pokémon prize counter still offers boxes.

## Silph Crystal Lapras

The Lapras rescued on Silph Co. 7F comes with the non-tradeable
`skin-lapras-silph-crystal` equipped. Its `lapras-silph-crystal` appearance
uses a pearl shell, nine faceted crystals and a horn attached to the rig.
Shiny Lapras keeps its purple coloring. Only the 3D model changes.
Followers, Surf and 2D battle sprites keep their usual appearance.

## Armored Mewtwo

The skin `mewtwo-armored` uses item `skin-mewtwo-armored` and fits only
base Mewtwo. It can be previewed in Summary. Player distribution is pending.
Neither Celadon prize counter sells it. Authorized testers can grant the item
through Add Items and use the same equip, removal and trading flows as Clone skins.

The wearable skin reuses the story encounter's 3D armor and overworld sheet
(`assets/npcs/story/armored_mewtwo.png`). Shiny Mewtwo keeps its green tail.
Each actor owns its armor. Only scripted story battles can trigger an armor
break. Normal 2D battle sprites and portraits stay unchanged.

## Equipping skins

- Leaving the tab cancels an unconfirmed choice. The server persists the
  equipped item on the Pokémon independently of held items and battle stats.
- Equipping moves one copy out of the Bag. Swapping returns
  the old one and removing or releasing returns the equipped copy to the Bag.
  Aethering also returns the donor’s skin and preserves the recipient’s skin.
  Remove the skin before trading, lending, mailing or listing the Pokémon.
- Only exact species match. Borrowed and rental Pokémon cannot equip skins.
  Box summaries display the saved appearance. Move a Pokémon to the party to
  change its skin before or after a battle.
- Clone markings use the Pokémon's own normal or shiny model in Summary,
  Team Preview and 2.5D and 3D battles. The 2D portrait remains unchanged.
  The four follower animations can be inspected in every presentation mode.
- Material overrides belong to one actor. Missing masks leave its original
  materials intact. Unavailable 3D models use the Summary's existing 2D
  fallback. Missing sheets fall back to the normal follower lookup.

## Testing skins

On a test account with `items:generating`, open **My Powers → Developer Tools
→ Add → Add Items → Pokémon skins**. This shortcut searches for `skin-`.
Choose the skin for a party member, set the quantity and confirm. Use one
copy to test removal and two to test trading a spare. Grants use the normal
inventory and persist on the account.

In **Bag → Cosmetics → Pokémon skins**, preview the skin on its matching
party member, then equip it in Summary. Reopen Summary after reloading the
party. Check the lead follower and remove the skin. The original appearance
and the Bag count should return, including for a shiny Pokémon.

## Trading a skin

Use **Add items** in a player trade and choose the number of copies to offer.
Both players can check the skin icon and quantity before confirming.
In the **Aether Exchange** item tab, search for the collection or full item
name to buy a skin or request one. The Sell tab lists available copies.
A direct trade reservation or an active listing prevents a second sale
and prevents equipping that copy. Cancelling makes it available again.

If you own two copies, you can wear one and trade the other. To sell the
one you are wearing, first select **Original** under **Summary → Skins**.
The Pokémon stays with you when you sell its removed skin.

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
per-instance `apply(actor, species, shiny)` and `restore` operations.
Recheck UVs and material names for both variants when replacing a base model.

Clone follower sheets live in `assets/pokemon_skins/<skin-id>.png`. Each has four
64 px frames per direction, ordered down, left, right, up. The approved
sheets are reproducible with `tools/clone_skin_preview/followers.gd`.
For shiny Clone followers, `shiny_follower` transfers only the marking colours
listed in `SHINY_INK` onto the shiny sheet. Reserve those colours for the
markings and keep the same 2× pixel grid. The catalog caches normal and
shiny frames separately.
See [the offline reviewer](../tools/clone_skin_preview/README.md).

## Focused checks

Use the assigned slot and run `tests/pokemon_summary_skins_check.gd` with
Godot through `ops/worktrees/slot-env`. Headless mode checks controls and
sprites without model downloads. For the graphics check set
`SUMMARY_MODEL_CATALOG` to an existing local runtime catalog containing all
three normal Clone models, shiny Charizard and both Mewtwo variants. Use the compatibility renderer.
Set `SKIN_CAPTURE` to an existing output directory to capture the cards.

Run `tests/pokemon_skin_rendering_check.gd` headlessly for followers and
slot resolution. With the compatibility renderer set `SUMMARY_MODEL_CATALOG`
to a reviewed battle runtime catalog with one entry per variant to exercise
Team Preview, both sides of the field and same-species switches.

Run `tests/pokemon_skin_trading_check.gd` headlessly for the trade selector,
confirmation, Exchange search, inventory refresh and transfer restrictions.
The account-service tests in `test_pokemon_skins.py` and
`test_trade_item_api_e2e.py` exercise resale, requests and direct trades
with two simulated accounts and the real item catalog.
