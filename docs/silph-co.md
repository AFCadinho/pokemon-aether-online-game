# Silph Co. in Saffron City

Open `scenes/overworld/kanto/towns/saffron_city/silph_co_1f.tscn` through
`silph_co_11f.tscn` or `silph_co_elevator.tscn`. The Tiled imports live under
`generated/tiled_visuals/`. Each playable scene owns its editable
`Tiles/Collision`, `Spawns` and `Exits`. Coordinates below are zero-based
32 px tiles, measured from the top left. The provisional static layers can be repainted directly in Godot.

## Doors and stairs

The city entrance spans (47–48, 50) and returns to (47, 52). The lobby
exit spans (8–10, 26) with arrival at (9, 25). In the cabin, the panel
is at (3, 4). Face up from (3, 5) to use it. Entry lands at (5, 7).
The shared door spans (4–6, 9) and leads to the current floor.

Each floor's lift door covers three tiles centered on the listed tile.
The arrival tile is directly below it. The table gives the top left tile
of each stair trigger and its return marker. The 7F coordinates follow
the painted stairs.

| Floor | Lift center | Up stairs (2×1) → return | Down stairs (2×2) → return |
| --- | --- | --- | --- |
| 1F | 23,8 | 33,7 → 32,8 | — |
| 2F | 24,9 | 29,8 → 32,8 | 33,7 → 32,7 |
| 3F | 24,9 | 33,8 → 31,8 | 29,7 → 31,7 |
| 4F | 26,9 | 29,8 → 32,8 | 33,7 → 32,7 |
| 5F | 24,9 | 33,8 → 31,8 | 29,7 → 31,7 |
| 6F | 25,9 | 16,8 → 19,8 | 34,7 → 33,7 |
| 7F | 30,9 | 36,8 → 35,8 | 26,7 → 25,7 |
| 8F | 29,9 | 20,8 → 23,8 | 36,7 → 35,7 |
| 9F | 30,9 | 24,8 → 22,8 | 19,7 → 21,7 |
| 10F | 19,8 | 7,7 → 10,7 | 11,6 → 10,6 |
| 11F | 18,8 | — | 9,6 → 11,6 |

## Warp panels

Each row works both ways. Arrival is one tile below the destination
panel, except on 5F (above) and at 7F (8,11), 7F (8,17), 8F (15,14),
8F (16,21) and 9F (28,32) (left). Each marker is named `FromPadNN`
after its local panel. The story route uses 3F → 7F → 11F.

| Panel | Paired panel |
| --- | --- |
| 2F (3,12) | 3F (36,11) |
| 2F (16,12) | 8F (4,31) |
| 2F (8,30) | 6F (37,12) |
| 2F (36,30) | 8F (15,14) |
| 3F (5,12) | 5F (18,12) |
| 3F (15,23) | 7F (8,11) |
| 3F (3,23) | 9F (12,11) |
| 3F (32,23) | 3F (35,31) |
| 4F (20,12) | 6F (3,12) |
| 4F (3,29) | 10F (19,27) |
| 4F (20,23) | 10F (19,16) |
| 5F (12,31) | 9F (28,32) |
| 5F (36,12) | 7F (32,30) |
| 7F (8,17) | 11F (3,10) |
| 8F (16,21) | 8F (4,24) |
| 3F (4,31) | 10F (13,23) |

The last pair joins the two remaining panels because the Tiled layouts
for 4F and 5F each omit one panel from the
[FireRed and LeafGreen route](https://strategywiki.org/wiki/Pok%C3%A9mon_FireRed_and_LeafGreen/Silph_Co.).
