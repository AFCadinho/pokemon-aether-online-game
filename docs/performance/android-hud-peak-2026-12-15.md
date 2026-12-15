# Android — Geheugenpiek van de wereldinterface

Bij het laden van de wereld daalde de hoogste gemeten proces-PSS op de
emulator met **111 tot 113 MiB (ongeveer 16%)**. Beide configuraties
blijven boven het doel van 500 MiB. Dit is een resultaat voor de offline
testroute. Het zegt nog weinig over een halfuur spelen op een telefoon.

## Verandering

De wereldinterface bestond uit één script van ruim 53.000 regels. Godot
kan nu eerst de gedeelde toestand, stijlen, meldingen, beheertools,
Pokédex en PvP-code in `ui_overlay_base.gd` verwerken. Daarna laadt
Android `ui_overlay.gd` en pas daarna de scène. De laadfunctie houdt de
afhankelijkheden vast totdat het volgende onderdeel ze overneemt.
Desktop en browser laden de scène nog rechtstreeks. Geen venster hoeft
op de eerste klik een van de twee scripts te compileren.

De basisklasse bevat 1.247 functies en de afgeleide klasse 1.097. Bij
vergelijking met frontend `d4adf0f93` waren alle 2.344 functieteksten
gelijk, afgezien van witruimte aan de randen. De interfacecontroles
lezen beide bestanden via `tests/fixtures/overlay_source.gd`. Bij
nieuwe wijzigingen moet de basis zelfstandig kunnen laden. Het
afzonderlijke script voor de PvP-ruimte blijft op aanvraag beschikbaar.

De kleinere splitsing in [fase 20](android-world-peak-2026-12-14.md)
gaf amper winst. Een nieuwe proef met alleen de bouw van 18 vensters
gaf sterk uiteenlopende pieken van 843,78 en 678,87 MiB. De emulator
reageerde na die laatste proef niet meer op ADB. Deze variant is
vervallen. De metingen hieronder zijn met twee ongeveer even grote
scripts en een opnieuw opgestarte emulator.

## Meting

De [opzet van fase 30](android-final-assessment-2026-12-15.md) is
herhaald met het eerste proces voor de laadmeting en het tweede voor
de speelproef. Eén nieuwe meting per combinatie, op Android 13 met
twee virtuele kernen, 1280 × 720, x86_64, Godot 4.6.2 release, Vulkan
Mobile en de RTX 3070 Laptop van de host. Frame pacing stond uit op
de emulator. De [offline wereldproef](android-validation.md) gebruikte
Prestaties, 2D, 30 FPS en 25 bewegende avatars in Cerulean City.

### Opstarten met `--startup-memory`

| RAM | PSS voor (MiB) | PSS na (MiB) | Daling (MiB) | Native Heap na (MiB) | Metingen vanaf 500 MiB voor → na |
|---|---:|---:|---:|---:|---:|
| 3 GiB | 695,67 | 584,21 | 111,46 | 513,18 | 13/39 → 8/37 |
| 4 GiB | 698,47 | 585,67 | 112,81 | 517,33 | 12/34 → 6/40 |

De hoogste steekproef viel beide keren na het signaal `world_scene`.
Tijdens `hud_script` was de hoogste meting 576,25 respectievelijk
575,18 MiB. Het laatst gemelde signaal geeft de laadstap aan. Eerder
gereserveerd geheugen kan nog meetellen. ADB kan korte pieken missen.
De dalingen zijn berekend met de ongeronde waarden.

De tijd tussen `hud_script` en `hud_scene` ging op 3 GiB van 3,37 naar
2,64 seconden en op 4 GiB van 2,21 naar 2,52 seconden. Met deze
spreiding is er geen overtuigend bewijs voor kortere laadtijden.

### Spelen zonder extra ADB-steekproeven

| RAM | Stad FPS | 2D FPS | Stad MiB | Gevecht MiB | Chat en menu's MiB | Langste speelframe |
|---|---:|---:|---:|---:|---:|---:|
| 3 GiB | 30,09 | 30,15 | 438,22 | 453,52 | 490,35 | 44,95 ms |
| 4 GiB | 30,09 | 30,14 | 435,82 | 450,76 | 487,88 | 53,73 ms |

De stadskolom is een momentopname na het plaatsen van de avatars.
Gevecht en menu's tonen de hoogste PSS van de vaste meetpunten.
Op 4 GiB duurde één speelframe langer dan 50 ms. Geen van de
speelframes duurde langer dan 100 ms. De overgangen vallen buiten
die vensters. De eerste overgang naar een gevecht kostte 183 en
181 ms tot het volgende beeld. Het gevecht was na 430 respectievelijk
397 ms volledig zichtbaar. De mediaan tot het volgende beeld bij
gevechten twee en drie was 116 en 109 ms.

De vier processen voltooiden alle scenario's zonder scriptfouten.
De strenge analyse gaf vier keer code 2. Alle overgangen naar een
gevecht overschreden de grens van 100 ms tot het volgende beeld.
In de twee laadproeven kwam daar de opstartpiek bij. De menu's in
de gewone speelproeven bleven onder 500 MiB. Een langere sessie op
fysieke hardware moet uitwijzen of die marge standhoudt.

Voor verder onderzoek zijn de gelijktijdig aanwezige resources tijdens
`world_scene` en de eerste weergave van een gevecht de nuttigste
meetpunten. Houd de test met 3 en 4 GiB op echte telefoons op de agenda.

## Aanvullende controle van co-op

De Android-cijfers hierboven horen bij de interfacewijziging in
`0c35fdfb5`. De daaropvolgende desktopcontrole van co-op bracht een
afzonderlijk geheugenprobleem aan het licht. De callback voor het einde
van een spriteanimatie hield de tween zelf vast. Na het gevecht bleven
de animatierouter en vijf bijbehorende scripts in gebruik.

De callback krijgt nu alleen de sprite en het nummer van de tween mee.
De router herstelt de houding uitsluitend als dezelfde tween nog actief
is. Een controle met een zwakke verwijzing in `coop_gameplay_check.gd`
faalde vóór de wijziging en slaagde erna. Godot meldde in die proef
geen achtergebleven scripts meer. De winst voor co-op op een telefoon
is niet gemeten.
