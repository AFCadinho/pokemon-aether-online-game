# Fase 16 — Geheugen van de Android-wereld

De [stadsproef van fase 15](android-world-headroom-2026-12-14.md)
houdt Cerulean City, de wereldinterface, NPC's en 25 gesimuleerde spelers
in het geheugen. De proef opent en sluit drie keer een 2D-herhaling.
Het doel is minder dan 500 MiB proces-PSS op alle acht meetpunten.
De [uitvoerinstructies](android-validation.md#stad-met-volledige-interface)
beschrijven ook de betekenis van de afzonderlijke Godot-tellers.

De offline debug-APK gebruikt Performance en 30 FPS op Android 13 met
2 GiB RAM, twee virtuele x86_64-kernen, 1280 × 720, Vulkan Mobile
en de RTX 3070 Laptop van de host. Er is geen spelersaccount of
netwerkverkeer. De vaste offline selectie laat muziek en een deel van
de accountgegevens weg. De uitkomst voorspelt geen absolute bovengrens
voor een telefoon met 3 tot 4 GB RAM.

## Wat wordt later geladen

- De wereld bevat een verwijzing naar het starthuis. Bij een voorbereide
  Android-sessie kiest de game eerst de opgeslagen kaart. Het huis en de
  bijbehorende portretten blijven dan uit het geheugen. Nieuwe spelers en
  spelers zonder bruikbare kaart krijgen het originele huis en startpunt.
- De regiokaart en het PC-venster worden op Android bij de eerste opening
  opgebouwd. De PvP-ruimte volgt hetzelfde patroon. De timer en het
  netwerkverzoek voor de wachtrij blijven los van het venster bestaan.
- Het instellingenvenster in de Android-wereld maakt de tabbladen bij
  de eerste opening. De instellingen bij inloggen en tijdens gevechten
  behouden hun bestaande gedrag. Geopende panelen blijven herbruikbaar.
- Het portret bij een om te hakken boom verschijnt alleen in de dialoog
  waarin het nodig is. De afbeeldingen en resolutie blijven ongewijzigd.

## Vergelijking tijdens ontwikkeling

De eerste diagnose is afgebroken wegens geheugendruk op de testcomputer
en meer dan 170 MiB swap-PSS in Android. Daarna zijn de Android-proeven
en de lokale Godot-controles na elkaar uitgevoerd.

In één emulatorsessie wisselden de APK van fase 15 en een tussenversie
zonder de uitgestelde instellingentabbladen elkaar af. De eerste nieuwe
proef na de herstart had 109 tot 111 MiB swap-PSS. De volgende vier
proeven hadden bij twee ADB-metingen per proces minder dan 1 MiB swap-PSS.

| Proef | Stad (MiB) | Hoogste van drie gevechten (MiB) | Hoogste van acht (MiB) |
| --- | ---: | ---: | ---: |
| Tussenversie na herstart | 484,16 | 515,39 | 527,21 |
| Fase 15 | 548,03 | 579,66 | 579,66 |
| Tussenversie | 512,73 | 544,31 | 566,79 |
| Fase 15 | 540,13 | 568,95 | 568,95 |
| Tussenversie | 503,91 | 535,36 | 535,36 |

De twee opeenvolgende vergelijkingen geven een besparing van 35,30
en 36,22 MiB in de stad. Tijdens de gevechten daalde de hoogste
steekproef met 35,35 en 33,59 MiB. Bij de tweede meting van de
tussenversie was de hoogste waarde al bij het laden van de wereldscène
bereikt. Dat verklaart het kleinere verschil over alle acht meetpunten.

## Definitieve versie

De APK van fase 16 gebruikt frontend `55a9a4061`, inclusief de wijzigingen
uit `9f3113efc` voor desktop en web die ook gedeelde code raken. Onderstaande
vergelijking met de drie reguliere proeven uit fase 15 meet het verschil
tussen versies. De afzonderlijke bijdragen van elke wijziging zijn onbekend.
Na een korte veldproef startte elke stadsproef in een eigen proces.
De hoogste swap-PSS bij zes aanvullende controles was 3,14 MiB.

| Proef | Wereldscène geladen | Stad | Hoogste 2D | Hoogste terugkeer | Hoogste van acht |
| --- | ---: | ---: | ---: | ---: | ---: |
| Fase 15, mediaan | 436,58 | 567,14 | 590,53 | 580,76 | 590,53 |
| Fase 16, poging 1 | 583,02 | 523,50 | 534,74 | 534,67 | 583,02 |
| Fase 16, poging 2 | 588,83 | 528,71 | 554,92 | 542,35 | 588,83 |
| Fase 16, poging 3 | 486,39 | 526,72 | 551,54 | 544,83 | 551,54 |
| Fase 16, mediaan | 583,02 | 526,72 | 551,54 | 542,35 | 583,02 |

Alle waarden zijn proces-PSS in MiB. De mediaan daalde in de stad met
40,42 MiB en tijdens gevechten met 38,99 MiB. De hoogste van acht
steekproeven daalde mediaan slechts 7,51 MiB. In twee proeven was de
waarde al het hoogst na het laden van de wereldscène, vóór het aanmaken
van de stad. **De grens van 500 MiB is in alle drie de proeven overschreden.**
De meting eindigt vóór het openen van de optionele panelen. Na gebruik
kunnen die panelen in het geheugen blijven.

De stad had 4.285 nodes en 235,92 tot 235,94 MiB statisch geheugen in
Godot. De tussenversie had 4.712 nodes en circa 243,84 MiB. Godot
rapporteerde 67,86 MiB aan texturen in de stad en 96,88 MiB in het eerste
gevecht. De hoogste statische waarde was telkens 362,63 MiB. Deze tellers
dekken slechts een deel van het proces en verklaren de spreiding van de
eerste PSS-meting nog niet.

| Speelvenster | FPS fase 15 | FPS fase 16 | Frames boven 50 ms in fase 16 | Langste frame in fase 16 |
| --- | ---: | ---: | ---: | ---: |
| Stad | 30,09 | 30,14 | 0 van 1.359 | 42,68 ms |
| 2D-herhaling | 30,10 | 30,09 | 1 van 1.359 | 50,12 ms |

De mediaan van het laden van de wereld tot het eerste getekende stadsframe
ging van 8,12 naar 6,71 seconden. De negen overgangen per versie vallen
buiten de speelvensters. De mediaan tot terugkeer uit `start_battle_replay`
ging van 337,24 naar 293,79 ms. Tot het volgende getekende frame ging
de mediaan van 393,25 naar 352,26 ms. Dat frame kan nog de overgang tonen.
Alle drie de rapporten gaven bij `--world --strict` code 2 voor
`pssPeakMiB` en `drawMs`. De meetgegevens waren volledig.

## Opstarten tot de stad

De extra meting via `--startup-memory world` gebruikt twee processen per
versie, afwisselend op dezelfde emulator na een korte veldproef.
Elke rij toont het hoogste gemeten geheugengebruik tot de melding van de
stad met 25 spelers. De swapkolom is het maximum over de hele rij.
De tijd begint bij het starten van de Android-activiteit. De waarden
staan los van de gewone proeven vanwege de extra belasting van ADB.

| Versie | Steekproeven | Hoogste PSS (MiB) | Tijdstip (s) | Hoogste swap-PSS (MiB) |
| --- | ---: | ---: | ---: | ---: |
| Fase 15 | 40 | 620,41 | 7,16 | 0,31 |
| Fase 16 | 37 | 616,28 | 6,50 | 0,31 |
| Fase 15 | 40 | 616,26 | 6,79 | 0,31 |
| Fase 16 | 38 | 616,83 | 7,16 | 0,32 |

De twee versies komen tijdens het laden boven 600 MiB. In de eerste
proef van fase 15 was de hoogste waarde 620,41 MiB. De vaste meting
na het laden van de wereldscène wees toen 407,61 MiB aan. De spreiding
van dit vaste meetpunt maakt het ongeschikt om de opstartpiek te schatten.
De hoogste steekproef kan nog steeds een kortere piek missen. Twee
herhalingen per versie zijn te weinig om een klein verschil te duiden.

## Regressiecontroles en vervolg

Alle 61 Python-tests en 20 gerichte Godot-controles slaagden. Ook een
extra desktopproef zonder grafisch venster laadde de opgeslagen stad
en de interface. Bij deze proef, Skills en de vertaling van de
PvP-interface meldde Godot bij afsluiten
achtergebleven objecten. Enkele scènes gaven waarschuwingen voor ongeldige
UID's en laadden via hun bestandspad. De offline Android-proeven
controleerden ook de interface, 96 sprites, het hervatten in hetzelfde
proces en het wisselen tussen Nederlands, Chinees, Portugees en Engels.
De beelden tonen de wereldinterface, de extra pijlen en het einde van
de herhaling. De proef zonder account geeft een melding over het
ontbreken van toegang tot de post.

De korte veldproef omvat ook de eerste frames na het openen. Daar duurde
het langste 2D-frame 190,93 ms en het eerste frame van de tas 95,52 ms.
Er is geen nieuwe duurtest, volledige browsertest of online sessie
uitgevoerd. Onderzoek bij een volgende meting welke onderdelen tegelijk
in het geheugen staan tijdens het laden. Splits daarnaast de opbouw
van een gevecht uit en herhaal de duurproef op een rustige host.
