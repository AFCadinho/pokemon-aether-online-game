# Desktop en browser op 14 december 2026

## Tas met 120 items

De proef gebruikt een raster van vijf kolommen en 120 lokale pictogrammen.
De desktopvergelijking wisselt de oorspronkelijke HUD uit `e017d28d0` en de
aangepaste HUD af in hetzelfde Godot-proces. De overige diensten zijn gelijk.
Vier metingen per combinatie, inclusief de eerste poging, op Linux met Godot
4.6.2, Forward+, RTX 3070 Laptop, 1280 × 720 en VSync uit. Alle tijden zijn
medianen in milliseconden. De gemeten framegrenzen zijn de eerste
`process_frame` na het toevoegen van voldoende vakjes. Netwerkverkeer en
daadwerkelijke presentatie op het scherm vallen buiten deze meting.

| Meting | 60 fps voor | 60 fps na | 120 fps voor | 120 fps na |
| --- | ---: | ---: | ---: | ---: |
| Eerste 15 vakjes | 96,11 | 14,66 | 101,67 | 15,43 |
| Alle 120 vakjes | 96,11 | 194,23 | 101,67 | 210,97 |
| Langste interval tijdens opbouw | 96,11 | 17,04 | 101,67 | 10,08 |
| Ongewijzigde inhoud verwerken | 55,57 | 0,84 | 62,75 | 0,88 |
| Eén aantal wijzigen | 61,16 | 1,04 | 66,06 | 1,01 |
| Eerste item achteraan zetten | 61,89 | 1,55 | 64,25 | 1,48 |

Een nieuwe lange lijst kost meer tijd tot de laatste rij. De eerste rijen
zijn eerder beschikbaar. Bij opnieuw openen blijven de oude vakjes tijdens
het ophalen verborgen. Hergebruik vereist overeenkomende gegevens, taal,
selectie en uiterlijk. Gewijzigde aantallen krijgen direct nieuwe waarden
voor weergave en slepen. Zoeken en sluiten annuleren onafgemaakte lijsten.

## Kaarten en gevechten

Op desktop begint het inlezen van de kaart tijdens de bestaande fade van
600 ms. De scène komt pas na de fade in beeld. De proef wisselt Cerulean en
Pewter af en draait de volgorde van de seriële en overlappende variant om.
Het verschil hangt af van schijfcache en systeembelasting. De browser
gebruikt geen laadthread. De client controleert lokale pakketten tegen de
SHA-256 uit het manifest en verwerkt grote bestanden in delen. Na een
geslaagde wissel ruimt hij eerdere versies van dezelfde kaartmodule op.

Beide clients laden het laatste gevechtsprofiel op aanvraag en maken de
infokaarten bij de eerste interactie. De twaalf kleine teamiconen houden
hun status en HP-gegevens. Alleen volledige teamknoppen bouwen de HP-balk.
De 3D-weergave koppelt de posities van de acteurs bij wisseling van
presentatie. De resolutie, camera, belichting en kwaliteitsinstellingen
blijven gelijk.

## Lokale controle

Voer de opdrachten uit vanaf de gamemap in een voorbereid slot. De
browserproef heeft een lokale server nodig die ook de gegenereerde
testmodule serveert. Gebruik een leeg browserprofiel en open dezelfde
pagina drie keer. Controleer in het netwerklog dat alleen de eerste keer
`modules/fixture.pck` wordt opgehaald als lokale opslag beschikbaar is.
`window.battleEntryQA` bevat per controle de afsluitcode. De waarde 0
betekent geslaagd.

```bash
ops/worktrees/slot-env slot-a -- godot --path .worktrees/slot-a/frontend \
  --script res://tests/desktop_web_performance_check.gd
ops/worktrees/slot-env slot-a -- godot --headless --path .worktrees/slot-a/frontend \
  --script res://tests/android_map_overlap_check.gd -- --desktop
ops/worktrees/slot-env slot-a -- godot --path .worktrees/slot-a/frontend \
  --disable-vsync --resolution 1280x720 \
  --script res://tests/android_field_soak_check.gd -- --desktop
ops/worktrees/slot-env slot-a -- python3 .worktrees/slot-a/frontend/tools/export_battle_entry_web_qa.py \
  --platform web --suite web-performance --output .worktrees/slot-a/.tmp/web-performance
python3 -m http.server 18942 --bind 127.0.0.1 --directory .worktrees/slot-a/.tmp/web-performance
```

Met `--desktop --quick` doet de duurtest twee korte rondes. De lange
variant meet dertig keer 45 seconden met 25 bewegende spelers en 15
seconden met een 2D-herhaling. Het bestand `user://desktop-soak-details.json`
bevat ook de afzonderlijke opbouwtijden buiten de framevensters.

## Browserproef

Chromium gebruikte lokaal WebGL via SwiftShader en de Godot-debugexport,
zonder login of verbinding met de spelserver. Bij drie starts in hetzelfde
profiel was er één verzoek om het kleine testpakket en waren er twee
lokale treffers. De controle op een onvolledig bestand en een foutieve
download gebruikt daarnaast een lokale test met ruim 1 MiB aan data.

Bij negen rasteropbouwen in drie sessies was de mediaan 85,4 ms voor
de eerste vijftien vakjes en 1,08 s voor de hele lijst. De eerste versie
met een vast tijdsbudget deed 2,79 s over de hele lijst. Deze vergelijking
betreft twee varianten van de nieuwe opbouw. De browser kiest nu een
budget van 3,5 tot 12 ms per vervolgframe op basis van de gemeten
beeldfrequentie. Een enkel duur vakje kan dat budget overschrijden.
Een ongewijzigde lijst verwerken kostte 1,8 ms, een aantal bijwerken
1,9 ms en de volgorde aanpassen 2,6 ms. Dit zijn CPU-tijden in een lokale
proef met softwarematige rendering. Een mobiel apparaat of een browser
met hardwareversnelling kan andere resultaten geven.

Voor de duurproef opent de browser `/?soak` in dezelfde lokale export.
Installeer voor het starten van de pagina een meetfunctie als
`window.pokeaetherMemoryProbe = {record: sample => console.log(sample)}`.
De metingen met label `after_cleanup` volgen twee frames na het vrijgeven
van de tas en gevechtsinterface. De andere metingen kunnen midden in de
opbouw vallen.

De webcontrole vond acht kaarten die in de exportbeschrijving ontbraken.
Het basispakket bevatte Route 20 en twee gebouwen in Saffron. De
vijf verdiepingen van Seafoam ontbraken ook in de geselecteerde pakketten.
Alle acht scènes en hun kaartbeelden horen nu bij het uitgebreide
Kanto-pakket. Dit bevat 122 kaartscènes en meet 28,4 MiB. Voor de
pakketproef serveert de lokale server op `/modules/` het echte lokale
Kanto-pakket en het bijbehorende manifest. Open `/?kanto` om te toetsen
dat de acht scènes buiten het basispakket blijven en na de download
laden. Herhaal deze controle met dezelfde browseropslag.

In drie Chromium-starts met dit pakket werden de acht scènes telkens
succesvol geladen en werd het pakket één keer opgevraagd. De twee
volgende controles en koppelingen van het lokale bestand duurden 1,05
en 1,04 s. De eerste overdracht via de lokale Playwright-testserver duurde
inclusief controle 12,00 s. Daar zit ook de overhead van de testserver
in. Dit voorspelt geen downloadsnelheid voor spelers.

De aparte tabproef duurde 603,6 seconden. Na elk van 59 rondes waren er
419 nodes, nul verweesde nodes, 625 resources en 19,44 MiB aan texturen
volgens de Godot-teller. Dit meet de vrijgave van raster en gevechtsinterface
binnen één tab en zegt niets over het totale geheugen van Chromium.

## Desktopduurtest

De Linux-proef op 60 fps duurde inclusief overgangen 1.853,7 seconden.
De desktopproef begon op de eerste versie van de wijzigingen, voor het
samenvoegen met de gelijktijdige Android-taak. Dezelfde korte proef
slaagde daarna ook op de gecombineerde versie.

| Venster | Frames | Gemiddelde fps | P95 in ms | Boven 50 ms | Boven 100 ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| Stad | 80.665 | 59,73 | 16,73 | 10 | 10 |
| Gevecht | 26.875 | 59,68 | 18,17 | 22 | 15 |

De mediaan van de kaartopbouw was 579 ms en die van de gevechtsopbouw
192 ms. Na opruimen bleven elke ronde 417 nodes en nul verweesde nodes
over. De textuurteller begon en eindigde op 34,99 MiB en piekte na
opruimen op 35,17 MiB. Het statisch toegewezen geheugen nam tussen
ronde 1 en 30 met 1,10 MiB toe.

Andere lokale proeven en exports liepen tegelijkertijd. De twee langste
intervallen van 2.244,7 ms in de stad en 737,8 ms in het gevecht vielen
in ronde 22 tijdens een export. Deze proef kan de oorzaak van de pieken
niet vaststellen. Godot meldde bij afsluiten van de lange proef een
ObjectDB-waarschuwing. De afzonderlijke korte herhaling met uitgebreide
logging gaf deze waarschuwing niet.

De standaard schermproef zonder modelcatalogus liep tegen de eerder
[gedocumenteerde Team Preview-controle](startup-latency-2026-10-07.md)
aan. De offline variant met de omgevingsvariabele
`POKEAETHER_3D_STAGE_REPORT` op de lege tekenreeks en de afzonderlijke
gerenderde stadionproef met lokale testmodellen slaagden. De rastertest
gebruikt expliciet Ultra voor de verwachte native resoluties. Deze
groottecontrole draaide headless om ook 2560 × 1440 te testen buiten de
fysieke vensterlimiet. Geen productiesessies of metingen op Windows of
macOS.

## Aanvullende controle van afsluiten

Een losse ronde met 45 seconden stad en 15 seconden gevecht reproduceerde
de waarschuwing met twee wachtende functies, `_wait` en `_render_event`.
Annuleren laat de lopende wachttimer nu bij de volgende timertik aflopen.
Een nieuwe presentatie houdt haar eigen timer. De regressietest start
vlak na het annuleren een tweede wachttijd en controleert beide afzonderlijk.

Dezelfde ronde na de correctie sloot zonder ObjectDB-waarschuwing af.
De langste intervallen waren 17,05 ms in de stad en 41,55 ms tijdens
de herhaling. De lange duurtest is voor deze laatste correctie gedraaid.
De bredere bibliotheekproef `battle_replay_check.gd` slaagt met nul
mislukte controles. Daar meldt Godot bij afsluiten nog openstaande
sprite- en PvP-verzoeken. De uitgebreide logging vermeldt daarbij
geen wachtende gevechtsgebeurtenissen meer.

## Vervolgproef met 50, 100 en 200 spelers

De offline proef in Cerulean City gebruikt de echte visuele wachtrij. Elke
groep wisselt twintig keer van richting. Een stap duurt 220 ms. Iedere
500 ms komt er een nieuwe groepsupdate, tenzij de vorige nog in de
wachtrij staat. De proef controleert of alle spelers vóór de volgende
update hun doel bereiken. Bij 200 spelers zijn er 50 rijdieren, 100 volgers
en 200 op kleur aangepaste outfits. De proef controleert de geladen
onderdelen bij het starten. NPC's, netwerkverkeer en de server vallen
buiten de meting.

De tijden voor een groepsupdate tellen het toevoegen aan de wachtrij
en het afhandelen van alle berichten bij elkaar op. Dit werk wordt
verspreid over meerdere frames. De verwerking tussen de updates en het
renderen zitten wel in het gemeten frame-interval. De eerste opbouw van
de groep is apart gemeten. In de tabel staan medianen voor de verwerking
en het aantal frames waarin de wachtrij is verwerkt, en het 95e percentiel
van de frame-intervallen. De fps-limiet is een bovengrens.

De referentie voor de avatars en de wachtrij is `08876f0cc`. De metingen
draaiden met dezelfde Linux-configuratie als de eerdere desktopproeven.
De laatste kolom telt groepsupdates waarbij alle spelers op tijd aankwamen.

| Limiet | Spelers | Werk in ms voor → na | Frames met werk voor → na | Frame P95 in ms voor → na | Op tijd uit 20 voor → na |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 60 | 50 | 21,62 → 18,60 | 10 → 4 | 16,70 → 16,91 | 20 → 20 |
| 60 | 100 | 41,81 → 32,52 | 19 → 8 | 16,71 → 16,80 | 6 → 20 |
| 60 | 200 | 76,03 → 56,52 | 35 → 13 | 16,71 → 19,59 | 0 → 19 |
| 120 | 50 | 24,52 → 15,45 | 11 → 6 | 8,41 → 8,48 | 20 → 20 |
| 120 | 100 | 44,17 → 33,06 | 20 → 11 | 9,33 → 10,63 | 20 → 20 |
| 120 | 200 | 83,46 → 54,59 | 38 → 13 | 16,09 → 18,59 | 0 → 20 |

De wachtrij liep sneller leeg bij beide limieten. De langzamere frames
duurden in deze vergelijking langer, vooral met 200 spelers. Bij de
120-fps-limiet duurde een doorsnee frame met 200 spelers 12,44 ms.
De eerste opbouw van 200 spelers duurde bij 60 fps 3,31 s voor en 2,81 s
na de wijziging. Bij 120 fps ging deze van 1,83 s naar 2,28 s. De
geheugendruk op de machine varieerde. De langste uitschieter tijdens het
lopen was 203,40 ms bij 50 spelers en de 120-fps-limiet. De proef op
60 fps gaf één fout bij 200 spelers omdat minstens één speler nog liep.
Dezelfde uitvoering met de limiet op 120 fps slaagde.

Op desktop mag een wachtrij van meer dan 32 opdrachten tijdens een piek
tussen 2 en 4 ms per frame gebruiken. De werkelijk gemeten fps bepaalt
het budget. Het maximum blijft 32 opdrachten per frame. Een lopende
opdracht kan de tijdslimiet overschrijden. Web en Android houden 2 ms.
De animaties van kleding en rijdieren volgen de relevante framewisselingen.
Een nieuw uiterlijk of een andere houding maakt de opgeslagen verschuivingen
per kijkrichting ongeldig.

Voer elke proef afzonderlijk uit met Godot 4.6.2. De optie `--sample` kiest
drie rondes van een minuut. Zonder deze optie blijft de standaardduur van
de desktopduurtest dertig rondes.

```bash
ops/worktrees/slot-env slot-a -- godot --path .worktrees/slot-a/frontend \
  --resolution 1280x720 --disable-vsync --script res://tests/android_crowd_benchmark_check.gd -- --desktop
ops/worktrees/slot-env slot-a -- godot --path .worktrees/slot-a/frontend \
  --resolution 1280x720 --disable-vsync --script res://tests/android_crowd_benchmark_check.gd -- --desktop --120
ops/worktrees/slot-env slot-a -- godot --path .worktrees/slot-a/frontend \
  --resolution 1280x720 --disable-vsync --script res://tests/android_field_soak_check.gd -- --desktop --sample
```

## Onderzoek naar lange frames

Beide steekproeven gebruiken dezelfde cyclus met 25 bewegende spelers in
Cerulean City en Pewter City en een 2D-replay. Tijdens de metingen draaide
geen export vanuit dit slot. Het systeem werd ook voor andere taken
gebruikt. In de eerste steekproef telden we 35 intervallen boven 50 ms
en een maximum van 604,13 ms. Linux rapporteerde op meerdere momenten
meer dan 10% volledige geheugenwachttijd over de voorgaande tien seconden
(`/proc/pressure/memory`, `full avg10`).

| Tweede steekproef | Frames | P95 in ms | Boven 50 ms | Maximum in ms |
| --- | ---: | ---: | ---: | ---: |
| Stad | 8.095 | 16,80 | 3 | 67,22 |
| Gevecht | 2.695 | 19,26 | 1 | 50,44 |

De tweede steekproef eindigde iedere ronde met 417 nodes en nul
verweesde nodes. De vier lange intervallen hadden 0,022 tot 0,136 ms
synchroon werk in het testscript, 0,59 tot 7,79 ms CPU-tijd voor de
viewport en 0,83 tot 1,48 ms GPU-tijd. De meetpunten vallen niet exact
samen. De synchrone tijd omvat de expliciete wachtrij of replaybesturing.
Andere Godot-callbacks, laden, wachttijd en het presenteren van frames
vallen daarbuiten. De belasting van de gedeelde machine verschilde tussen
de steekproeven. Deze cijfers bewijzen geen oorzaak van de lange frames.
Herhaal bij nieuwe pieken met dezelfde belasting en vergelijk de
`SLOW_FRAME`-regels per fase. De overgangen worden apart gemeten.

## Browserpakket voor 2D

De vorige lokale debugexport van de webproef bevatte 19.347 bestanden
en was 260.752.756 bytes groot. De nieuwe export inclusief de verwijzingen
naar de vier kamers van het Cinnabar-lab bevatte 19.340 bestanden en was
183.757.640 bytes groot. Dat scheelt 73,43 MiB of 29,5% van de onbewerkte
PCK. WebAssembly, HTTP-compressie en de netwerksnelheid vallen buiten de
vergelijking. De reductie is geen voorspelling van de laadtijd.

Een vergelijking van beide PCK-indexen liet precies zeven verwijderde
bestanden zien. Het gaat om de goedgekeurde modelcatalogus, de
3D-aanhechtingspunten voor aanvallen en de vijf modelcatalogi voor
gedeelde modellen. De browser gebruikt alleen sprites. De controle in
`tools/build_web_preview.py` weigert deze tabellen in een nieuwe webbuild.
De desktop- en Android-exportfilters zijn ongewijzigd.

De uitgebreide Kanto-module van 29.486.428 bytes bevatte alle 126
verwachte kaartscènes. In een lokale Chromium-sessie met software-WebGL
is de webproef drie keer gestart met `?kanto`. Alle twaalf gecontroleerde
scènes, waaronder de vier labkamers, waren afwezig voor het koppelen en
konden daarna als PackedScene worden geladen. De browser vroeg de module
één keer op. De controles van de tas en de gevechtsinterface slaagden bij
alle drie de starts. De webexport ging vooraf aan de lokale integratie van
de gelijktijdige Android-wijzigingen uit `f42604915`.

## Controle met de gelijktijdige Android-wijzigingen

Op de combinatie met `f42604915` bereikten alle 200 spelers bij beide
fps-limieten in alle twintig rondes hun doel op tijd. Bij 60 fps waren
de medianen voor de verwerking in drie uitvoeringen 50,13 / 54,84 /
53,75 ms en het aantal frames met werk 12 / 13 / 13. Bij 120 fps was
dit 59,18 ms verdeeld over 14 frames. Het 95e percentiel van de
frame-intervallen bij 200 spelers lag tussen 17,38 en 19,30 ms.

Bij 50 spelers op 60 fps miste de groep in de eerste twee uitvoeringen
telkens één deadline. De langste frames waren respectievelijk 459,62 en
118,93 ms. Na toevoeging van detailinformatie aan de foutmelding slaagde
de derde uitvoering met dezelfde grens van 500 ms voor alle groepsgroottes.
De proef op 120 fps slaagde ook voor alle groepsgroottes, met een
uitschieter van 386,77 ms bij 200 spelers. Een gehaalde deadline sluit
een zichtbare hapering dus niet uit. De oorzaak van de incidentele
vertraging kon niet betrouwbaar worden vastgesteld.

De pixelvergelijking over 48 rijdieren, 4.608 wissels en 20 houdingen
per acteur slaagde voor de lokale en de externe speler. Deze proef
controleert de zichtbare lagen bij het wisselen van rijdier.
