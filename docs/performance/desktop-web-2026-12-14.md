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
