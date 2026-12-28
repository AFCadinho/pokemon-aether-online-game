# Official Rock Smash Guide

[Topic 59](https://forums.pokeaether.com/t/official-rock-smash-guide/59) is the existing guide by adinho in Exploration & Activities, a public subcategory of Official Guides. The Skills panel links to this topic.

`59-guide.md` matches the published Markdown of post 66. Revision 7 covers 65 daily rocks, rewards, all 15 fossil items, the four Galar combinations, Dr. Nova’s encounter boxes and Collector Hugo’s ore sale. It describes the development catalog in the present tense. The forum edit did not deploy game changes.

`publication.json` records the post version and digest, the four new uploads and the public verification. The anonymous public topic page and JSON were checked after editing. All six images loaded, and the four new images matched the local pixels.

## Skills screenshots

`capture-rock-expansion.gd` renders the real Skills panel without signing in or starting a backend. The synthetic Level 80 player has completed two rocks on Route 18. The fixture uses the account service’s `_rock_smash_rocks`, `total_experience_for_level` and `rock_smash_reward_catalog(80)` with no boosts or prior misses. `capture-provenance.json` records the source commits, fixture digest and completed rock IDs.

Run this command from the game workspace, replacing both occurrences of slot-a with the assigned slot if needed.

    ops/worktrees/slot-env slot-a -- godot --path .worktrees/slot-a/frontend --rendering-method gl_compatibility --script res://docs/forum-guides/legendary-mining/capture-rock-expansion.gd

- `04-daily-rocks-route18.png` shows 2/8 in the area and 2/65 overall.
- `05-daily-rocks-rock-tunnel.png` shows eight rocks across two floors.
- `06-item-rewards.png` is a local reference for the item table. The guide uses the percentages as text because the three Repel icons render as question marks.
- `07-victory-road.png` shows one rock per floor and the Tier 5 rock on 3F.
- `08-fossil-rewards.png` shows all eleven complete fossils and four Galar parts.

## Museum and mining screenshots

`capture.gd` renders the museum, Hugo’s confirmation and the Legendary Mining Drops panel. Use the same command with `capture.gd` as the script. The fixture has two Emberite Ore and one of every other ore worth 445,000 Pokédollars in total. The reward panel uses base chances at Level 100.

The guide retains `02-sell-all-confirmation.png` and `03-legendary-mining-rewards.png`. The unobstructed museum view in `01-museum-ore-buyer.png` is a local reference.
