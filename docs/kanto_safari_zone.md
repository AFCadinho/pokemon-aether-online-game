# Kanto Safari Zone

Imported unchanged from artist/exterior/safari_zone/Safari_1.tmx through Safari_4.tmx
using import_pokeaether_tmx_cli.gd, with visual IDs kanto_safari_1 through kanto_safari_4.
All four maps are 80 × 60 at 32 pixels per tile.

The gameplay scenes use authored water, tall grass and collision layers. Each map
has two dialogue NPCs and three visible Pokémon. Grass, Surf and fishing use the
standard wild encounter system with the following starters.

| Area | Tall grass | Surf |
| --- | --- | --- |
| Safari 1 | Bulbasaur, Charmander | Squirtle |
| Safari 2 | Chikorita, Cyndaquil | Totodile |
| Safari 3 | Treecko, Torchic | Mudkip |
| Safari 4 | Turtwig, Chimchar | Piplup |

## Painted path pairings

- Fuchsia Safari gate north ↔ Safari 1 south gate.
- Safari 1 east ↔ Safari 2 lower west.
- Safari 1 north ↔ Safari 3 southeast.
- Safari 1 west ↔ Safari 4 east.
- Safari 2 upper west ↔ Safari 3 east.
- Safari 4 north → Safari 2 upper west.
- Safari 3 southwest → Safari 4 north.

The source files contain no connection markers or world placement. These are
runtime pairings inferred from the painted path openings, including routes that
turn between maps; they do not assert seamless geographic alignment. Arrivals
use authored markers outside return triggers. Safari 1's gate
arrival is north of the painted gate roof.

Validation: native Tiled renders reviewed for all four sources; CSV/atlas audit
reports no errors or unassessed features. The focused safari_zone_gate_check.gd
loads all five scenes, checks active exits, destination markers, return-trigger
avoidance, browser lookup and generated catalog endpoints. This does not prove
walkability or a server-authorized gameplay round trip.
