# Framestabiliteit op desktop en in de browser

## Wat verandert er?

Als een andere speler stilstaat, berekende de client nog elk frame
de positie, loopanimatie en tekenvolgorde. In Cerulean controleert de
tekenvolgorde ook of de speler in een bergzone staat. Op desktop en in
de browser stopt die herhaling zodra de laatste stap, interpolatie en
loopanimatie zijn afgerond. Een nieuw bericht of een verandering van
zichtbaarheid hervat de controle. Het personage blijft zichtbaar en
aanklikbaar.

Een volger kan nog onderweg zijn. Die stopt pas bij zijn eigen doel.
Zwevende rijdieren en glinsteringen blijven hun tijd bijhouden.
Animaties van stilstaande rijdieren gebruiken hun eigen klok. Android
blijft per frame controleren of een speler weer in beeld komt.

## Meetmethode

De offline proef in Cerulean gebruikt 50, 100 en 200 spelers. Een kwart
zit op een rijdier en de helft heeft een volger. De camera beweegt over
dezelfde groep. De proef wisselt tussen doorlopend bijwerken en pauzeren
bij stilstand, met dezelfde spelers in hetzelfde proces. Per variant
volgen na 30 opwarmframes 180 meetframes. De tijd tot en met het tekenen
loopt van het begin van de camera-update tot `frame_post_draw`. Daarin
zit ook eventuele wachttijd. De tijd tot het volgende `process_frame`
bevat bovendien de wachttijd van de fps-limiet.

Linux, Godot 4.6.2, Forward+, NVIDIA RTX 3070 Laptop, 1280 × 720, VSync
uit. De browsercontrole gebruikt de lokale debugexport van dezelfde
client met Chromium en SwiftShader. De desktopcijfers zijn niet
overdraagbaar op de browser.

## Stilstaande groepen

Tijd van camera-update tot en met het tekenen in milliseconden.
De meting op 120 fps begon met de ruststand, die op 60 fps met
doorlopend bijwerken. Iedere kolom gebruikt de volledige 180 frames.

| Fps-limiet | Spelers | Mediaan continu | Mediaan rust | P95 continu | P95 rust |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 60 | 50 | 2,76 | 2,08 | 3,27 | 2,56 |
| 60 | 100 | 4,19 | 2,70 | 6,26 | 3,63 |
| 60 | 200 | 6,54 | 3,84 | 7,66 | 4,88 |
| 120 | 50 | 2,58 | 1,93 | 3,20 | 2,28 |
| 120 | 100 | 4,11 | 2,64 | 4,90 | 3,17 |
| 120 | 200 | 6,25 | 3,67 | 7,10 | 4,18 |

In de groep van 200 spelers gingen 300 terugkerende bewegingscontroles
per frame naar nul. De mediaan vóór het tekenen ging op 60 fps van
2,96 naar 0,24 ms en op 120 fps van 3,08 naar 0,22 ms. De tekenfase
zelf nam iets meer tijd in beslag, van 3,54 naar 3,60 ms en van 3,16
naar 3,45 ms. De totale tijd tot het einde van het tekenen daalde in
beide gevallen met ongeveer 41%. De mediaan van het volledige
frame-interval bleef rond 16,66 en 8,33 ms bij de ingestelde limieten.

## Controle van de animaties

De proef met een andere speler liep in Godot en in de lokale browser.
Twee opeenvolgende stappen, volgafstand, interpolatie buiten beeld,
terugkeer in beeld, glinsteringen, zweven en de zelfstandige animatie
van een stilstaand rijdier slaagden. De browsertest voltooide ook zes
rondes met de tas en gevechtsinterface en haalde de testmodule één keer
op. Dit is een functionele controle van de browser.

## Bewegende groepen

De bewegingsproef stuurde elke halve seconde een nieuwe stap door de
visuele wachtrij. Alle spelers bereikten in alle twintig rondes per
combinatie hun positie op tijd. Van de 5.501 gemeten intervallen
duurde er geen langer dan 50 ms.

| Fps-limiet | Spelers | Frames | P95 in ms | Maximum in ms |
| ---: | ---: | ---: | ---: | ---: |
| 60 | 50 | 620 | 16,70 | 17,03 |
| 60 | 100 | 620 | 16,71 | 16,92 |
| 60 | 200 | 620 | 16,73 | 16,78 |
| 120 | 50 | 1.220 | 8,39 | 10,58 |
| 120 | 100 | 1.220 | 8,43 | 9,77 |
| 120 | 200 | 1.201 | 9,96 | 14,39 |

Bij 200 bewegende spelers op 120 fps kwam het 95e percentiel boven het
framebudget van 8,33 ms. De 500 ms tussen twee stappen omvatten ook
stilstand. De proef meet geen netwerkverkeer.

## Uitschieters tijdens spelen

De desktopproef met 25 bewegende spelers en een gevechtsherhaling bewaart
per fase van elke ronde het traagste frame in `worst_frame` in
`user://desktop-soak-details.json`. Voor intervallen boven 50 ms komen
dezelfde gegevens in `SLOW_FRAME`. De extra tellers registreren onder
meer het aantal tekenopdrachten ten opzichte van het vorige frame,
nieuwe canvas- en draw-pipelines en de vensterfocus. De eerste meting
begint na de scèneovergang. De renderingtellers kunnen achterlopen op
de CPU en zijn geen bewijs van een oorzaak. Deze metingen staan alleen
in de offline proef.

| Venster bij 60 fps | Frames | P95 in ms | Maximum in ms | Boven 50 ms |
| --- | ---: | ---: | ---: | ---: |
| Stad | 8.103 | 16,69 | 16,83 | 0 |
| Gevechtsherhaling | 2.705 | 17,31 | 32,85 | 0 |

De drie rondes eindigden elk met 417 nodes en nul verweesde nodes.
Bij de zes opgeslagen maxima waren de extra compilatietellers nul.
Van het langste interval viel 25,50 ms vóór het tekenen en 1,28 ms
tussen beide tekensignalen. De voorgaande
[hapering van 1,76 seconde](desktop-memory-2026-12-14.md) trad niet
opnieuw op. De oorzaak daarvan blijft onbekend. Deze steekproef van
drie minuten sluit zeldzame onderbrekingen niet uit. Kaartwissels
en de opbouw van het gevecht vallen buiten de framevensters.

## Herhalen

Voer dit uit vanuit de gamemap met een voorbereid slot. De gewone
volgorde is eerst continu bijwerken en dan pauzeren bij stilstand.
Met `--reverse` wordt die volgorde omgedraaid. De bewegingsproef
gebruikt de normale clientinstellingen voor andere spelers.

```bash
run_desktop_probe() {
  ops/worktrees/slot-env slot-a -- env XDG_DATA_HOME="$PWD/.worktrees/slot-a/.runtime/desktop-2d" \
    godot --path .worktrees/slot-a/frontend --resolution 1280x720 --disable-vsync "$@"
}
run_desktop_probe --script res://tests/desktop_idle_crowd_check.gd
run_desktop_probe --script res://tests/desktop_idle_crowd_check.gd -- --120 --reverse
run_desktop_probe --script res://tests/android_crowd_benchmark_check.gd -- --desktop
run_desktop_probe --script res://tests/android_crowd_benchmark_check.gd -- --desktop --120
run_desktop_probe --script res://tests/android_field_soak_check.gd -- --desktop --sample
run_desktop_probe --script res://tests/remote_player_idle_check.gd
```

Bouw voor de browser de lokale
[web-performance-export](desktop-web-2026-12-14.md#lokale-controle)
en gebruik de bijbehorende lokale server en Playwright.

```bash
POKEAETHER_WEB_PREVIEW_URL=http://127.0.0.1:18942 \
  node .worktrees/slot-a/frontend/tests/web_ui_memory_soak.cjs 1
```
