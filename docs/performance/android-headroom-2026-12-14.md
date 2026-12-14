# Fase 11 · Geheugen en haperingen op Android

De stad en de 2D-herhaling halen gemiddeld 30 FPS op de emulator. De
oorspronkelijke PSS-grens van 500 MiB is in de duurtest gehaald. De
extra doelen van minder dan 450 MiB en maximaal 34 ms voor het 95e
percentiel in gevechten blijven open.

## Duurtest

Zelfde [opstelling en procedure](android-validation.md) als in
[fase 10](android-low-end-2026-12-14.md), vanaf lokale development
`058a9e9fe`. Godot 4.6.2, offline debug-APK, Performance, 2D, 30 FPS,
Android 13 x86_64 met twee virtuele kernen en 2 GiB RAM. De host verzorgt
Mobile/Vulkan op een RTX 3070 Laptop, 1280 × 720, frame pacing uit.
De test wisselt tussen Cerulean en Pewter met 25 bewegende spelers en
dezelfde korte herhaling met schade, status, uitschakeling en winnaar.
De 30 rondes duurden samen 1.842,37 seconden inclusief overgangen.

| Meetpunt | Fase 10 | Fase 11 |
| --- | ---: | ---: |
| Eerste offline stadsbeeld inclusief testdata | 9,60 s | 8,67 s |
| Hoogste van 62 proces-PSS-metingen | 490,56 MiB | 469,91 MiB |
| Mediane proces-PSS | 399,27 MiB | 418,13 MiB |
| Hoogste swap-PSS | 77,82 MiB | 34,72 MiB |
| Stadsweergave, FPS | 30,00 | 30,00 |
| 2D-herhaling, FPS | 30,07 | 30,07 |
| P95 stad | 33,43 ms | 33,46 ms |
| P95 gevecht | 37,52 ms | 36,84 ms |
| Frames boven 50 ms in de stad | 1 van 40.530 | 0 van 40.530 |
| Frames boven 50 ms in gevecht | 3 van 13.553 | 2 van 13.556 |
| Frames boven 100 ms in beide vensters samen | 0 | 0 |
| Mediane kaartopbouw | 992,8 ms | 992,5 ms |
| Mediane opening herhaling | 161,9 ms | 165,8 ms |
| Texturen na opruimen | 128,58 MiB | 72,14 MiB |

De langste intervallen waren 44,11 ms in de stad en 81,68 ms tijdens
de herhaling. De kaartopbouw en het openen van de herhaling vallen
buiten de framemetingen. Na elke ronde bleven 421 nodes over, zonder
verweesde nodes. Tussen ronde 2 en 30 steeg het statische Godot-geheugen
met 2,30 MiB en bleef het textuurgeheugen gelijk.

De mediaan van de eerste tien PSS-metingen was 454,91 MiB en die van
de laatste tien 412,06 MiB. De lagere gemeten piek ging samen met een
hogere mediaan. De swap-PSS verschilt ook aanzienlijk. De cijfers geven
geen uitsluitsel over een structurele daling van het totale procesgeheugen.
De steekproeven kunnen korte pieken tussen metingen missen.

## Gevechten en geheugen

- De Android-client houdt alleen het laatst opgevraagde omgevingsprofiel
  warm. Misty, Psychic en Electric Terrain laden hun effect op aanvraag.
  Het gedeelde Grass-effect blijft beschikbaar voor meerdere aanvallen.
  De APK-proef test de gekoppelde bestanden, snel wisselen tijdens het
  laden en het loslaten van de texture bij verbergen.
- In de aparte geheugenproef daalde het textuurgeheugen na het laden van
  het wereldscript van 121,47 naar 55,66 MiB. Bij de eerste 2D-scène
  daalde het van 139,22 naar 73,41 MiB. Deze meting van Godot en de
  proces-PSS van Android kunnen elkaar overlappen. Tel ze niet op.
- De 3D-weergave stopt met herhaald opruimen in 2D. Het teamraster
  herkent gelijke momentopnamen, de pictogrammen delen de voorbereiding
  van hun tijdelijke afbeelding en uitgeschakelde debuglogging slaat
  de berekening van samenvattingen over. De herhaling slaat ook de
  verborgen actieknoppen en schadeberekening over.
- Een proef met het laden van de gevechtsscène na de eerste kaart gaf
  eerder beeld, maar ook 569,5 MiB PSS en drie stadsframes boven 50 ms
  in de eerste korte ronde. Deze variant is teruggedraaid. Een eerdere
  proef met een fout in de geëxporteerde testaanroep is uitgesloten.

## Inventaris en eerste opening

De eerste batch maakt maximaal vijf vakjes. Overige batches maken
maximaal tien vakjes per frame. Bij een grote vervanging verdwijnen de
oude bedieningselementen onmiddellijk en worden ze in groepen van tien
vrijgegeven. Dezelfde eigendoms- of uitleensleutels met dezelfde inhoud
kunnen van plaats wisselen zonder nieuwe vakjes te maken.

De test van fase 10 forceerde een vervanging met een andere volgorde.
Nu volstaat die wijziging voor hergebruik. De nieuwe opbouwproef wijzigt
daarom ook de namen van de items. Beide proeven gebruiken dezelfde
120 iconen. Tijden hieronder zijn in milliseconden.

| Meetpunt | Fase 10 | Fase 11 | Herhaling 1 | Herhaling 2 | Controle 60 FPS |
| --- | ---: | ---: | ---: | ---: | ---: |
| Eerste 15 vakjes, mediaan | 72,15 | 41,48 | 40,76 | 42,39 | 72,74 |
| Alle 120 vakjes, mediaan | 475,91 | 475,14 | 444,34 | 472,61 | 481,40 |
| Langste van drie intervallen per reeks | 83,66 | 51,90 | 51,22 | 47,41 | 46,00 |
| Alleen volgorde wijzigen | — | 1,19 | 1,03 | 1,08 | 1,04 |

Over de drie reeksen bij 30 FPS daalde het aantal volledige vervangingen
met een frame boven 50 ms van zes op zes naar twee op zes. Het maximum
daalde van 86,09 naar 51,90 ms. Het herschikken meet de synchrone
bewerking zonder de daaropvolgende layout en tekening. Alleen aantallen
wijzigen kost nu 0,86–1,27 ms tegenover 0,45–0,56 ms in fase 10.

De aparte venstertest mat 232,72 ms voor de eerste opening van de Pokédex
en 270,32 ms voor de tas. In twee nieuwe processen duurde dit 92,34 en
87,05 ms voor de Pokédex en 63,68 en 74,98 ms voor de tas. De eerste
uitschieters bleven uit bij die herhalingen. De strenge vergelijking met
de vaste referentie uit fase 9 geeft code 2 voor beide vensters, de
inventarispiek en de p95 van de gevechten. De oorspronkelijke grenswaarden
blijven behouden.

Een aparte korte startproef met de definitieve APK gaf 7,58 seconden
tot het eerste offline stadsbeeld en een hoogste meting van 476,1 MiB PSS.
Deze proef telt niet mee in de duurtest. Ook de oorspronkelijke duurtest
geeft geen garantie voor fysieke hardware met 3–4 GB RAM, grafisch zware
locaties of lange online sessies.

## Regressiecontroles

De tien Android-scenario's zijn op de definitieve APK doorlopen. Het
hervatten na Home behield hetzelfde proces. De acht profielbeelden van
de grafische instellingen en de stad zijn visueel gecontroleerd. De
51 Python-tests voor benchmarks en validatie slaagden, evenals gerichte
Godot-tests voor terreinen, achtergrondvideo, teamvakjes, gevechtsvolgorde,
inventaris, toeschouwers, 3D-voorbereiding, doubles en co-op. Chromium
doorliep de gevechtsstart op 1280 × 720 en 844 × 390. De aparte desktoptest
voor herhalingen gaf bij afsluiten opnieuw de ObjectDB-waarschuwing uit
fase 10. Onderzoek die apart van de Android-metingen na elke ronde.
