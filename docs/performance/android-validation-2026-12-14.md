# Fase 9 · Android-validatie van 13 en 14 december 2026

**De offline stad haalt de beoogde 30 FPS. De geheugendoelstelling van
500 MiB en de gewenste gelijkmatigheid van 2D-gevechten blijven open.**
In de [herhaalprocedure](android-validation.md) staan de opdrachten, grenzen
en het protocol voor een vrijwillige test op echte toestellen.

Getest op lokale development `0076642dc` met de testcode van deze wijziging,
Godot 4.6.2, Android 13 x86_64, twee virtuele kernen, 2 GiB RAM, 1280 × 720,
Mobile/Vulkan en de RTX 3070 Laptop van de host. Frame pacing stond voor deze
emulator uit. De APK gebruikte geen internet of spelersdata. De emulator heeft
minder RAM dan de beoogde toestellen en een veel krachtigere GPU. De eerste
minuten liepen ook enkele korte lokale testprocessen op de host.

## Dertig volledige rondes

De gemeten rondes duurden samen 1.842,43 seconden. De test wisselde tussen
Cerulean en Pewter met 25 bewegende avatars in een vast raster. Elke ronde
opende dezelfde 2D-herhaling met twee lokaal geladen animaties, schade, status,
een uitgeschakelde tegenstander en een winnaar. De herhaling herstart steeds
binnen het venster van 15 seconden. De twee voorbereidende proeven zonder
volledige weergave zijn uitgesloten.

| Meetpunt | Stad | 2D-herhaling |
| --- | ---: | ---: |
| Speeltijd zonder overgangen | 1.350,98 s | 450,31 s |
| Frames | 40.530 | 13.528 |
| Gemiddeld FPS | 30,00 | 30,04 |
| Bovengrens p95-klasse | 34 ms | 50 ms |
| Boven 50 ms | 2 | 474 (3,50%) |
| Boven 100 ms | 0 | 0 |
| Langste interval | 66,54 ms | 89,35 ms |
| CPU-renderen viewport, mediaan van rondemedianen | 0,847 ms | 0,263 ms |
| GPU-renderen viewport, mediaan van rondemedianen | 0,155 ms | 0,136 ms |

De engine bereikte de eerste offline stadsweergave na 10,08 s inclusief
opstarten en voorbereiding van testdata. De eerste kaart kostte 4.751 ms.
De mediaan van alle 30 kaartopbouwen was 988 ms, die van het openen van de
herhaling 168 ms. Deze tijden vallen **buiten** de framehistogrammen.
De normale route van inloggen tot kunnen lopen is nog niet gemeten.
Controleer of de gevechtspieken ook optreden tijdens live beurten zonder
het voortdurend herstarten van de tijdlijn. De rendersteekproeven alleen
verklaren de haperingen niet.

Uit 62 Android-metingen kwam een mediaan van 604,53 MiB proces-PSS en een
hoogste steekproef van 682,32 MiB. De mediaan van de eerste en laatste tien
monsters was 632,00 en 600,75 MiB. Swap-PSS bereikte 62,97 MiB. Rond minuut
20 en 25 schreef Android circa 508 MiB toe aan de native heap en meldde
0 voor Graphics. Dat laatste is geen bruikbare GPU-meting op deze emulator.

Geen crash of herstart. Na iedere ronde bleven 421 nodes over, zonder
weesnodes. De oude kaart en het gevecht werden iedere keer vrijgegeven.
Van ronde 2 tot en met 30 veranderde het texturegeheugen na opruimen met
0,00 MiB en groeide Godots statisch geheugen met 2,09 MiB. De test bewaart
zelf ook alle meetvensters. Dit geeft geen aanwijzing voor een groot
doorlopend lek in deze route. Een klein lek of groei bij andere inhoud blijft
mogelijk. Splits als eerste de native heap uit bij opstarten, kaart laden,
gevecht openen en opruimen op een ARM64-telefoon.

## Vergelijking met eerdere deelproeven

De eerste twee kolommen komen uit de afzonderlijke nul- en nametingen van
[geheugen](android-memory-2026-12-13.md) (`be9a0e960`),
[spelers](android-crowds-2026-12-13.md) (`939d57c49`) en
[haperingen](android-frame-stalls-2026-12-13.md) (`bdbdccfb1`).
De getallen tussen haakjes zijn de uitgangscommits. Voor de duurproef,
opstarttijd en volledige menu's ontbreekt een gelijkwaardige oude meting.
De vaste fase 9-referentie gebruikt de volledige nameting bij 30 FPS.
De eerder gemeten duurproef gebruikt dezelfde gamecode en dezelfde route.
Daarna zijn extra profielbeelden en controles op de testafhandeling toegevoegd.

| Meetpunt | Voor | Na deeloptimalisatie | Fase 9 |
| --- | ---: | ---: | ---: |
| Godot-textures na wereldscript, MiB | 190,56 | 121,47 | 121,47 |
| Tijdens eerste 2D-gevechtsscène, MiB | 208,31 | 139,22 | 139,22 |
| Na derde 2D-gevechtsscène, MiB | 194,25 | 125,16 | 125,16 |
| Na 96 spritesheets, MiB | 410,06 | 186,15 | 149,64 |
| 10 lopende spelers, ms per ronde | 14,92 | 3,37 | 3,58 |
| 25 lopende spelers, ms per ronde | 22,46 | 7,48 | 8,32 |
| 50 lopende spelers, ms per ronde | 44,52 | 14,52 | 15,60 |
| 100 lopende spelers, ms per ronde | 112,14 | 28,94 | 30,61 |
| 100 lopende spelers, ms per tick | 8,51 | 1,02 | 1,27 |
| Dieptesortering Cerulean, ms | 28,24 | 27,66 | 22,90 |
| Dieptesortering Pewter, ms | 49,47 | 38,81 | 31,29 |
| Gevechtsscène toevoegen, ms | 125,15 | 84,11 | 91,31 |
| Tas, langste interval, ms | 558,76 | 48,33 | 48,95 |
| Eerste 15 items, ms | 558,76 | 49,02 | 78,78 |
| Alle 120 items, ms | 558,76 | 486,51 | 871,13 |
| Vier sprites, piekinterval, ms | 37,27 | 25,54 | 41,21 |
| Vier sprites, totaal, ms | 37,27 | 55,65 | 105,96 |

Bij deze 2D-meting waren nul van de 324 3D-aanvalsafbeeldingen geladen.
De cache bevatte negen unieke spritesheets met een geschatte 22,76 MiB
bij een limiet van 24 MiB. Het testarchief wordt nu buiten de tijdmeting
eenmaal uitgepakt om herhaald zoeken in een gecomprimeerd APK-bestand te
vermijden. Deze winst in de testvoorbereiding telt nergens als spelwinst.
Een spelersronde verwerkt meerdere ticks. De tabel toont medianen van
verwerkingstijden, geen schermfrequenties.

**De tas blokkeert veel korter, maar de volledige lijst komt later.**
Bij een tweede proef op 30 FPS duurde de hele lijst 875 ms en de eerste
15 items 88 ms. Bij drie runs op 60 FPS waren de medianen per run 539–590 ms
voor de hele lijst, 76–115 ms voor de eerste 15 en 54–58 ms voor de vier
sprites. De langere totale wachttijd past bij werk dat over frames wordt
verdeeld. Ook bij 60 FPS blijven de eerste items achter bij de eerdere 49 ms.
Onderzoek de eerste groep items apart en bewaak tegelijkertijd de langste
blokkade. Een extra controle bij 30 FPS gaf een piekinterval van 50,32 ms.

## Interface en instellingen

De lokale HUD-opbouw duurde 3,14 s. Na het aanmaken van de HUD duurde het
openen van de PC, Pokédex, tas en instellingen respectievelijk 60, 90, 71 en
37 ms tot het volgende procesframe. Heropenen duurde 28–33 ms. Een eerdere
Pokédex-proef nam 262 ms, een extra herhaling 90 ms. Deze afzonderlijke
panelen meten geen wachttijd op accountgegevens. De test voor 120 items
hierboven meet een andere stap.

De instellingenmenu's en dezelfde uitsnede van Pewter zijn visueel bekeken
voor Performance, Balanced, Quality en Ultra. De drie spelers en naamplaatjes
bleven leesbaar. De lichtstraal en regen varieerden zoals bedoeld. De test
controleerde ook vier talen, bestaande handmatige voorkeuren, automatische
keuze, zelf gekozen FPS, batterijbesparing, herstel van instellingen en
uitgeschakelde effecten. Het advies bleef Performance bij hertesten.
In de losse sessietest bleef na Home en drie seconden achtergrond dezelfde
proces-ID actief. De limiet ging bij stilstand van 30 naar 15 FPS.

## 3D en andere platforms

De Android-proef met SwiftShader gaf opnieuw de geometrieaantallen uit
[fase 5A](android-arenas-2026-12-13.md). Visueel bleven de drie arena's
herkenbaar op Low en Ultra met de witte testbol als lichtprobe. Low tekende
14.590, 9.754 en 137.882 primitieve vormen in de eerste renderpass voor
grot, zee en stadion, Ultra 40.710, 22.674 en 608.582. Op Low ontbrak de
overbodige omgeving in de tweede pass. De modelbudgetproef en de afzonderlijke
effecten voor tien aanvallen slaagden. Alle tien hadden op Low evenveel of
minder gelijktijdige effecten dan op Ultra. De proeven meten losse onderdelen,
geen volledige 3D-gameplay op een mobiele GPU.

Op de host slaagden 19 gerichte Godot-controles zonder venster, onder
andere voor bestaande desktopinstellingen, webgedrag, menu's, instellingen
en de gedeelde replay. Bij het afsluiten van de losse tests
`mobile_browser_ui_check` en `battle_replay_check` meldde Godot openstaande
objecten. De uitgebreide uitvoer wijst op wachtende asynchrone netwerk- en
spriteaanvragen. Dit blijft een apart aandachtspunt. De scènecontrole op
Vulkan gaf voor vijf scènes in drie rondes geen vastgehouden PackedScenes
of weesnodes.

Elf gerichte Vulkan-controles slaagden op de host. Ze omvatten onder meer
24 aanvallen, de voorbereiding van gevechten, doubles en co-op, 216
cameragevallen, actorpixels en publiek. Voor
`android_battle_entry_preparation_check` moet de globale variabele
`POKEAETHER_3D_STAGE_REPORT` ontbreken zodat de proef de eigen lokale modellen
laadt. Met een extern geselecteerde catalogus viel de eerste test terug
naar 2D. Na verwijderen van die overschrijving slaagde de proef met
`CHECK_SINGLE_MOVE=1`.

De lokale Chromium-proef `tests/web_battle_entry_smoke.cjs` slaagde op
1280 × 720 en 844 × 390 met de webexport van `--suite battle-entry`.
Dit dekt vijf controles per formaat, inclusief vertraagde sprites en de
overgang naar het gevecht. Er is geen algemene desktop- of browser-FPS
gemeten.

## Besluit voor volgende builds

De korte vergelijking met de vastgelegde referentie geeft code 0.
`--soak --strict` geeft bij deze meting bewust code 2 met `pssPeakMiB` en
`battle`. Dat zijn de twee gemiste prestatiedoelen. De 11 tests van de
validatietool en de 36 bestaande Python-benchmarktests slaagden. Er zijn
geen productiewijzigingen of aanpassingen van spelersinstellingen gedaan.

Houd voor een definitief oordeel de fysieke ARM64-proef open. Meet vooral
live 2D-gevechten, opstarten tot vrij bewegen, echte multiplayer, langdurige
geheugendruk, temperatuur en accu. Er is geen vrijwilliger benaderd en
er is geen productiediagnostiek ingeschakeld.
