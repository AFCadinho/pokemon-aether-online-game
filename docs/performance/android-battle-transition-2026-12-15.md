# Fase 28 — Overgang naar 2D-gevechten op Android

**De eerste herhaling was gemiddeld 150 ms eerder volledig zichtbaar**
(577 naar 427 ms, 26%). Bij de volgende herhalingen daalde de mediaan
van 494 naar 332 ms (33%). Het eerste zichtbare beeld verscheen bij beide
versies na ongeveer 245 ms voor de eerste herhaling. De winst zit vooral
in het kortere vervolg van de overgang. De eerste hapering blijft.

## Wat is aangepast

[Fase 23](android-battle-text-2026-12-15.md) bereidde veelgebruikte tekens
voor tijdens het verkennen van de wereld. Toch bleef de overgang naar de
eerste herhaling in [fase 27](android-pvp-memory-2026-12-15.md) boven de
grens van 100 ms. Bovendien kon het eerstvolgende getekende beeld nog
volledig uit de wereld bestaan.

De schermvullende interface op Android houdt in 2D ook verborgen teksten
bij. Ze berekent de lettergrootte en stelt het lettertype in zodra een
tekst zichtbaar is. Een al bekende tekst hoeft daarvoor niet te wachten
op de volgende inventarisatie van nieuwe onderdelen om de 200 ms.

De overgang van 180 ms gebruikte overal minimaal twaalf stappen. Bij een
limiet van 30 FPS nemen twaalf beelden ongeveer 400 ms in beslag. Android
gebruikt bij 2D en een ingestelde limiet van 30 FPS nu minimaal zes stappen.
Eén traag frame kan hoogstens een zesde van de overgang afspelen. De game
geeft de bediening pas vrij als ook de voorbereiding klaar is. De instellingen
voor 60 FPS, 2.5D, 3D, desktop en browser blijven gelijk.

## Meetopzet

Beide testversies gebruiken frontend `979356384` en dezelfde uitgebreide
[wereldproef](android-validation.md). Alleen de nieuwe versie bevat de twee
aanpassingen hierboven. Elke proef startte een nieuw proces met de offline
test-APK en de release-engine van Godot 4.6.2. We wisselden Cerulean City
met 25 gesimuleerde spelers af met drie vaste 2D-herhalingen en openden
daarna de menu's. De emulator draaide Android 13 met twee virtuele
x86_64-kernen, 2 GiB RAM, 1280 × 720, Vulkan Mobile en de RTX 3070 Laptop
van de host. Het profiel was Performance met 30 FPS.

Alle tijden in de volgende tabel lopen vanaf de start van de herhaling.
De eerste drie tijdstippen meten het einde van de startfunctie, het
eerstvolgende getekende beeld en het eerste beeld met zichtbare inhoud
van het gevecht. De laatste tijd is het eerste beeld met volledige dekking.
De proef meet de dekking in de engine. Er is geen meting van de fysieke
schermvertraging of de tijd tot de eerste toegestane actie.

## Eerste herhaling per proef

| Proef | Versie | Startfunctie (ms) | Volgend beeld (ms) | Eerste zichtbare inhoud (ms) | Volledig zichtbaar (ms) |
|---|---|---:|---:|---:|---:|
| ab1 | oud | 147,52 | 205,33 | 241,06 | 573,28 |
| ab2 | nieuw | 155,08 | 223,60 | 263,71 | 453,33 |
| ab3 | nieuw | 111,37 | 189,61 | 225,31 | 399,92 |
| ab4 | oud | 157,59 | 213,27 | 249,36 | 579,92 |

Bij de eerste herhaling daalde de gemiddelde tijd voor de eerste
maatvoering van 27,47 naar 2,82 ms. De hele startfunctie ging van
152,55 naar 133,22 ms. Na terugkeer uit die functie duurde het gemiddeld
langer tot het volgende beeld. Daardoor veranderde de totale tijd tot
dat beeld nauwelijks (209,30 naar 206,61 ms). De tijd voor het vullen van
de spelstatus wisselde sterk en bleef aanzienlijk (58 tot 86 ms in de
aangepaste versie).

## Alle overgangen

De eerste kolommen hieronder zijn gemiddelden van de eerste herhaling in
elk proces. De laatste twee zijn medianen van de vier volgende herhalingen
per versie. We rekenen met de onafgeronde waarden.

| Meting | Eerste oud | Eerste nieuw | Volgende oud | Volgende nieuw |
|---|---:|---:|---:|---:|
| Startfunctie (ms) | 152,55 | 133,22 | 81,58 | 67,58 |
| Volgend beeld (ms) | 209,30 | 206,61 | 133,98 | 130,18 |
| Eerste zichtbare inhoud (ms) | 245,21 | 244,51 | 162,67 | 163,51 |
| Volledig zichtbaar (ms) | 576,60 | 426,62 | 494,38 | 331,56 |
| Zichtbare beelden tot volledige dekking | 12 | 7 | 12 | 7 |

## Speelvensters en geheugen

| Proef | Versie | Stad (FPS) | Gevecht (FPS) | Gevechtsframes boven 50 ms | Langste gevechtsframe (ms) | Hoogste PSS (MiB) |
|---|---|---:|---:|---:|---:|---:|
| ab1 | oud | 30,10 | 30,16 | 0 | 42,80 | 474,08 |
| ab2 | nieuw | 30,10 | 29,91 | 6 | 74,79 | 475,08 |
| ab3 | nieuw | 30,09 | 30,15 | 0 | 45,44 | 486,29 |
| ab4 | oud | 30,09 | 30,15 | 0 | 44,65 | 508,21 |

De FPS-vensters beginnen na het eerstvolgende getekende beeld. In ab2
zaten zes gevechtsframes boven 50 ms. Dit herhaalde zich niet in ab3.
Geen van de vier gevechtsvensters bevatte een frame boven 100 ms.
PSS is de hoogste losse meting over wereld, gevechten, chat en menu's.
De uitschieter in ab4 trad op bij de eerste scènemeting, vóór het gevecht.
Uit de verschillen in PSS volgt geen aantoonbare geheugenbesparing.

Alle vier de rapporten waren geldig en de Android-logboeken bevatten
geen scriptfouten. De strenge controle gaf vier keer code 2 voor
`drawMs` vanaf 100 ms en bij ab4 ook voor de PSS-meting vanaf 500 MiB.
De offline proef gaf waarschuwingen over een ongeldige UID, ontbrekende
muziek en ontbrekende aanmelding.

De 80 Python-tests en acht gerichte Godot-controles slaagden. De nieuwe
controle `tests/android_2d_transition_check.gd` simuleert Android en
controleert de stapgrootte, de schaal van zojuist getoonde tekst en de
blokkering van invoer tijdens een vroege overgang. Enkele lokale Godot-tests
meldden bij afsluiten nog actieve ObjectDB-instanties.

De vergelijking betreft twee proeven per versie. Ze geeft een indicatie voor
deze emulator. Een fysieke ARM-telefoon, serverreacties en lange speelsessies
vallen buiten deze proef.
