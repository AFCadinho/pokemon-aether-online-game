# Geheugengebruik van desktop en browser op 14 december 2026

## Desktop met en zonder modelgegevens

Vergelijking met `d0a7c672c` op Linux met Godot 4.6.2 in headless-modus.
Elke kolom gebruikt een eigen proces. Voor 2D begon de test met een leeg
slotprofiel. Voor 3D gebruikte de test een bestaand slotprofiel met lokale
modellen. De proef wachtte op de controle van geïnstalleerde versies,
maakte een losse wereldinstantie en voegde het gevechtsscherm één frame
toe aan de scène. De laatste meting volgde tien frames na het vrijgeven
van beide instanties. Er waren geen gevechtsacteurs of downloads.

| Godot-geheugen in MiB | 2D voor | 2D na | 3D voor | 3D na |
| --- | ---: | ---: | ---: | ---: |
| Eerste meting tijdens opstarten | 193,6 | 116,1 | 288,5 | 335,2 |
| Na controle van lokale modellen | 193,5 | 116,0 | 441,0 | 353,7 |
| Gevechtsscherm open | 340,0 | 226,4 | 912,1 | 788,8 |
| Na sluiten | 287,9 | 174,4 | 858,9 | 735,6 |
| Hoogste waarde tot dat moment | 447,5 | 331,5 | 948,1 | 824,7 |

De tabel gebruikt `Performance.MEMORY_STATIC` en `MEMORY_STATIC_MAX`.
De eerste 3D-meting valt tijdens het parallel laden en kan daardoor hoger
uitvallen. De machine gebruikte veel swap. De metingen geven geen
betrouwbare vergelijking van laadtijden, fysiek RAM of videogeheugen.
Bij beide 3D-metingen kon een lokaal model niet worden geverifieerd.
De opruimroutine behield de vorige bestanden. Ook meldde Godot bij
afsluiten nog bestaande objecten. Een herhaling met uitgebreide logging
liet bij afsluiten één RefCounted-object zien. De Android-geheugenproef
en Pokédex-proef gaven ook een ObjectDB-waarschuwing bij afsluiten.

Bij een 2D-start slaat de desktop de controle op overtollige 3D-versies
over. De registratie bij de launcher blijft actief. Na een download of
bij een volgende start in 2,5D of 3D kan de client oude versies weer
opruimen. Bij de keuze voor 2,5D of 3D laadt de client de twee grote
tabellen op de achtergrond. Terugschakelen naar 2D geeft de verwijzingen
vrij, ook als het laden nog bezig was.

De index voor gedeelde modellen gebruikt eerst de actieve versie. Pas
bij een ontbrekende combinatie van identiteit en SHA-256 zoekt de client
in oudere catalogi. De historische gegevens worden eenmaal per model
gecodeerd vanuit de meegeleverde tabellen. De lokale installatie levert
geen gegevens voor die index.

De controle vergeleek 15.724 verwijzingen uit vier generaties met
11.962 unieke sleutels. Vier lezers vroegen tegelijk modellen op en
wijzigden hun eigen kopie. Alle verwijzingen bleven gelijk aan de
meegeleverde gegevens. De v16-controle met de launcher slaagde voor
1.420 paren en 2.840 verschijningsvormen. De launcher zelf is ongewijzigd.
De oudere vergelijking op byte-identieke scripts is hier niet toepasbaar.
Al op `d0a7c672c` verschilde de verwerking van gedeelde vormen en
textuurpaden tussen client en launcher.

## Desktop met 25 bewegende spelers

De Linux-proef op een RTX 3070 Laptop met Forward+, 1280 × 720, VSync
uit en een limiet van 60 fps begon in een 2D-profiel zonder modelhistorie.
Elke ronde bestond uit 45 seconden in Cerulean of Pewter en 15 seconden
met een gevechtsherhaling. De opbouw van kaart en gevecht viel buiten
de framevensters. Na elke ronde bleven 417 nodes en nul verweesde nodes
over. De statische geheugenteller eindigde op 198,1 MiB.

| Eerste steekproef | Frames | P95 in ms | Maximum in ms | Boven 50 ms |
| --- | ---: | ---: | ---: | ---: |
| Stad | 8.103 | 16,72 | 22,11 | 0 |
| Gevecht | 2.704 | 19,19 | 46,58 | 0 |

De drie gevechten kostten 2.169, 1.999 en 2.084 ms om op te bouwen.
Een extra korte proef met drie seconden per stadsbezoek kwam uit op
382 en 196 ms. Beide tabellen met 3D-gegevens bleven daarbij ongeladen.
De eerdere steekproeven uit de vorige taak varieerden tussen 255 en
4.790 ms en draaiden met een ander startprofiel. De wisselende
machinebelasting en profielen beperken de vergelijkbaarheid.

De nieuwe regel `BATTLE_MOUNT` splitst het aanvragen van het profiel,
het maken van de scène, het toevoegen aan de boom, het wachten op het
volgende frame, het ophalen van het profiel en de start van de replay.
Bij een frame boven 50 ms splitst `SLOW_FRAME` het verstreken interval
rond de signalen `frame_pre_draw` en `frame_post_draw`. Bij ontbrekende
tekensignalen blijft die uitsplitsing leeg. De intervallen zijn gemeten
met de systeemklok en kunnen ook wachttijd bevatten. De gemeten
GPU-tijd van de viewport staat apart.

| Tweede steekproef | Frames | P95 in ms | Maximum in ms | Boven 50 ms |
| --- | ---: | ---: | ---: | ---: |
| Stad | 7.997 | 16,75 | 1.763,32 | 1 |
| Gevecht | 2.703 | 18,37 | 61,84 | 1 |

Bij de lange hapering in de stad vielen 1.762,40 ms tussen de twee
tekensignalen. Het synchrone werk in het testscript kostte 0,066 ms.
De viewport rapporteerde geen bruikbare CPU- of GPU-tijd voor dit
frame. De meting bewijst dus geen specifieke GPU- of driveroorzaak.
Tijdens het lange frame in de replay verstreken 45,93 ms voor het
tekenen, 2,97 ms ertussen en 12,94 ms erna.

De gevechtsopbouw kostte ditmaal 472, 234 en 299 ms. Het toevoegen
van de scène nam respectievelijk 274, 178 en 239 ms in beslag.
De langere opbouw van de eerste steekproef werd niet opnieuw gemeten.
Er is geen betrouwbare conclusie over een verschil in laadtijd.

## Browser gedurende vijftien minuten

Een lokale Chromium-tab met SwiftShader op 1280 × 720 draaide de
Godot-debugexport zonder account of spelserver. In 89 rondes werd de
tas met 120 voorwerpen telkens drie keer opgebouwd, bijgewerkt en
herschikt. De proef opende ook het gevechtsscherm en de teaminfokaart.
De browser haalde het testpakket één keer op. Alle functionele
controles slaagden. De proef mat twee frames na het sluiten van de
panelen steeds 419 nodes, nul verweesde nodes, 624 resources en
19,44 MiB aan texturen.

Godots statische geheugenteller ging na opruimen van 142,55 naar
157,43 MiB. De teller steeg in ronde 2, 3, 5, 10, 19, 37 en 73.
De hoogste waarde inclusief opbouw bleef vanaf de eerste ronde
261,58 MiB. De door Chromium gemelde gebruikte JavaScript-heap ging
van 10,45 naar 28,53 MiB, met een maximum van 34,55 MiB. De proef
dwong geen garbage collection af. De pagina bevat ook meetcode.
Deze tellers mogen niet bij elkaar worden opgeteld om het fysieke
geheugengebruik van de tab te bepalen.

### Losse panelen en lege scène

De vervolgproef opent twaalf keer alleen de gevechtsinterface, twaalf
keer alleen het tasraster en twaalf keer beide. Herhaal met `isolate`
in plaats van `15` bij het Node.js-commando of geef op desktop
`-- --isolate` mee aan `desktop_web_performance_check.gd`.

In Chromium bleef het aantal objecten na opruimen binnen elke reeks
gelijk. De gevechtsproef telde 2.771 objecten, de tas en de combinatie
elk 2.955. Op desktop zonder beeld waren dit 2.965 en 3.235 objecten.
De statische geheugenteller nam in beide clients binnen alle drie de
reeksen stapsgewijs toe.

Hetzelfde patroon trad op in een leeg Linux-project met Godot 4.6.2
in headless-modus. Zes batches van 2.000 nieuwe `Control`-elementen
onder één actieve `Control`, steeds meteen vrijgegeven, gaven na telkens
twee frames de volgende waarden voor `MEMORY_STATIC` in bytes.

| Batch | Actieve scène | Ouder buiten de scène |
| --- | ---: | ---: |
| 1 | 21.985.925 | 21.788.217 |
| 2 | 22.047.365 | 21.788.217 |
| 3 | 22.170.125 | 21.788.217 |
| 4 | 22.170.125 | 21.788.217 |
| 5 | 22.416.205 | 21.788.217 |
| 6 | 22.416.205 | 21.788.217 |

Het objectaantal bleef 1.460. Met `Node2D` in de actieve scène bleef
de geheugenteller ook gelijk. De groei bij `Control` trad eveneens op
met `queue_free()` en bij uitgeschakelde toegankelijkheid. Het patroon
kan dus optreden zonder code van het spel. Of alle groei in Chromium
dezelfde oorzaak heeft en hoeveel geheugen een releasebuild vasthoudt,
blijft open. De tasproef forceert expliciet drie volledige herbouwrondes.
Bij normaal gebruik kunnen ongewijzigde vakjes worden hergebruikt.

## Herhalen in een voorbereid slot

Gebruik een eigen lege datamap binnen het slot voor de 2D-controles.
Voer de opdrachten uit vanaf de gamemap. De geheugenproef verandert
de presentatie tijdens de proef zonder de keuze op te slaan.

```bash
data="$PWD/.worktrees/slot-a/.runtime/desktop-2d"
for test in desktop_model_memory_check desktop_model_lookup_check; do
  ops/worktrees/slot-env slot-a -- env XDG_DATA_HOME="$data" godot \
    --path .worktrees/slot-a/frontend --headless --max-fps 60 \
    --script "res://tests/$test.gd"
done
ops/worktrees/slot-env slot-a -- env XDG_DATA_HOME="$data" godot \
  --path .worktrees/slot-a/frontend --resolution 1280x720 --disable-vsync \
  --script res://tests/android_field_soak_check.gd -- --desktop --sample
```

Maak de lokale `web-performance`-export uit
[de desktop- en browserproef](desktop-web-2026-12-14.md#lokale-controle)
en start de daar beschreven lokale server. Gebruik Linux met Chromium
in `/usr/bin/chromium` en Playwright beschikbaar voor Node.js.
Het getal is de duur in minuten, van 1 tot 60. Zonder getal achter
`?soak` blijft de handmatige proef tien minuten duren.

```bash
POKEAETHER_WEB_PREVIEW_URL=http://127.0.0.1:18942 \
  node .worktrees/slot-a/frontend/tests/web_ui_memory_soak.cjs 15
```
