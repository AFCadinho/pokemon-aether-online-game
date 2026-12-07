# Kanto Safari Zone visuals

Imported unchanged from artist/exterior/safari_zone/Safari_1.tmx through Safari_4.tmx
using import_pokeaether_tmx_cli.gd, with visual IDs kanto_safari_1 through kanto_safari_4.
All four maps are 80 × 60 at 32 pixels per tile.

Gameplay scenes: scenes/overworld/kanto/safari_zone/safari_1.tscn through safari_4.tscn.
The Collision, Water and TallGrass layers are intentionally empty for the owner to author.
No encounters, Safari admission rules, rest-house interiors or Safari battle mechanics are added.
These scenes are not yet ready for a gameplay release until the owner completes collision.

## Painted path pairings

- Fuchsia Safari gate north ↔ Safari 1 south gate.
- Safari 1 east ↔ Safari 2 lower west.
- Safari 1 north ↔ Safari 3 southeast.
- Safari 1 west ↔ Safari 4 east.
- Safari 2 upper west ↔ Safari 3 east.
- Safari 4 north → Safari 2 upper west.
- Safari 3 southwest ↔ Safari 4 south.

The source files contain no connection markers or world placement. These are
runtime pairings inferred from the painted path openings, including routes that
turn between maps; they do not assert seamless geographic alignment. Arrivals
are two tiles inside edge apertures, outside return triggers. Safari 1's gate
arrival is north of the painted gate roof.

Validation: native Tiled renders reviewed for all four sources; CSV/atlas audit
reports no errors or unassessed features. The focused safari_zone_gate_check.gd
loads all five scenes, checks active exits, destination markers, return-trigger
avoidance, browser lookup and generated catalog endpoints. This does not prove
walkability or a server-authorized gameplay round trip.
