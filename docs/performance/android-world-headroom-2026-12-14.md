# Fase 15 — Cerulean City met de volledige interface

De eerdere duurtest haalde 30 FPS, maar die test verwijdert onder meer
de pijlen bij uitgangen. Met de echte wereldscène bleken juist die pijlen
een grote vertraging te veroorzaken. De nieuwe [stadsproef](android-validation.md#stad-met-volledige-interface)
blijft daarom naast de bestaande duurtest beschikbaar.

## Opstelling

De basis is frontend `295d63ab0` uit [fase 14](android-startup-stability-2026-12-14.md).
De offline debug-APK draait op Android 13 met twee virtuele x86_64-kernen,
2 GiB RAM, 1280 × 720, Vulkan Mobile en een RTX 3070 Laptop als host-GPU.
Performance gebruikt 2D en een limiet van 30 FPS. De emulator zegt weinig
over de GPU, warmteontwikkeling en batterijduur van een goedkope telefoon.

De proef laadt de wereld via het laadscherm en herstelt een lokale positie in
Cerulean City. De camera, HUD, NPC's en wereldklok zijn actief. De test
verplaatst 25 gesimuleerde spelers elke halve seconde. Ze hebben dezelfde
uitrusting en volgen een vast raster zonder padvinding. De APK heeft geen
internettoegang. De proef gaat zonder account, met lege metadata, lokale
sprites en een korte 2D-herhaling. Het log bevat waarschuwingen voor
ontbrekende muziek, inloggegevens en de UID van de gegenereerde testscène.

De nulmeting gebruikt dezelfde route met de spelcode van fase 14 en één
correctie. Als de opgeslagen kaart de eerste kaart vervangt, slaat een
uitgestelde verhaalactie op de losgekoppelde kaart zichzelf over. De extra
proef met zichtbare pijlen en de controle op menuhergebruik kwamen later
en vallen buiten de drie vergelijkbare speelvensters.

## Oorzaak en aanpassingen

Bij een aparte diagnose bleef de kaart zichtbaar terwijl de verwerking per
groep werd ingeschakeld. Met alleen de elf routeaanwijzingen actief kostte
een frame circa 103 ms. Met alle groepen samen was dat 110 ms. Met alleen
de zes deuraanwijzingen was het circa 33 ms. Deze metingen overlappen.

- Android bouwt de lijnen van een pijl pas op wanneer die in beeld komt.
  De animatie hergebruikt de lijnen en wijzigt positie en dekking. Bij
  het verlaten van de scène worden de tekenobjecten vrijgegeven. De
  richting, kleuren, animatiesnelheid en het aantal banen blijven gelijk.
- De arenacatalogus laadt het script voor een 3D-arena bij gebruik. Hij
  bewaart het laatst gebruikte script voor de tweede renderpass. De
  bosindeling, 3D-bal, Substitute en het systeemportret laden ook op aanvraag.
- Android maakt Skills en Mounts bij de eerste opening. Bij een overgang
  naar een gevecht bewaart de game alleen de invoerinstellingen van
  onderdelen die invoer verwerken.

## Drie keer stad en gevecht per proces

| Proef | Stad (FPS) | 2D (FPS) | Extra pijlen (FPS) | PSS in de stad (MiB) | Hoogste PSS (MiB) | Opbouw mediaan (ms) | Tot volgend getekend frame mediaan (ms) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Nulmeting | 8,63 | 8,22 | — | 582,48 | 607,43 | 359,4 | 510,6 |
| Fase 15, poging 1 | 30,09 | 30,13 | 30,07 | 547,62 | 570,11 | 363,5 | 426,8 |
| Fase 15, poging 2 | 30,09 | 30,09 | 30,06 | 567,18 | 590,53 | 310,5 | 368,7 |
| Fase 15, poging 3 | 30,09 | 30,09 | 30,09 | 567,14 | 590,76 | 335,4 | 393,3 |

Tijdens de nulmeting duurden alle 257 gemeten speelframes meer dan
100 ms. In de drie nieuwe pogingen kwam geen van de 1.359 stadsframes
boven 50 ms. Vier van de 1.359 gevechtsframes duurden meer dan 50 ms.
Het langste duurde 55,69 ms. De FPS tellen intervallen tussen
`process_frame`-signalen. Een korte reeks kan iets boven de limiet uitkomen.

De overgangen vallen buiten de FPS-vensters. Over de negen overgangen was
de mediaan 337,24 ms voor het opbouwen en 393,25 ms tot en met het eerste
volgende getekende frame. Dat kan nog een overgangsbeeld zijn. De volledige
wereld laden tot en met het eerste getekende frame duurde 8,01 tot 8,49 s
tegen 8,90 s in de nulmeting. Eén nulmeting is te weinig voor een nauwkeurige
schatting van de tijdwinst. De belasting van de host wisselde.

De acht PSS-steekproeven per proces omvatten het laden van de wereldscène,
de stad, drie gevechten en de terugkeer na elk gevecht. Een tussentijdse
build haalde 533,84 MiB, maar dat resultaat herhaalde zich niet in de
definitieve build. Alle drie de controles met `--world --strict` gaven
code 2 voor geheugen boven 500 MiB en overgangen vanaf 100 ms.

## Afzonderlijke geheugentest

De test met 96 spritebladen controleerde dat de bosindeling, de
stadionsupporters en de twee 3D-modellen in 2D buiten de cache bleven.
Het textuurgeheugen was 12,23 MiB bij het wereldscript, 29,92 MiB bij de
eerste gevechtsscène en 15,86 MiB na opruimen. Elk meetpunt ligt 4 MiB
lager dan in fase 14. Deze cijfers zijn geen extra kosten boven op proces-PSS.

## Opstarten en hervatten

De aparte proef `--startup-memory field` gebruikt de HUD en wisselt van
taal, met een gesimuleerde wereld. ADB bemonstert het proces tot de
herhaling actief is. Een korte piek tussen de meetpunten kan ontbreken.

| Hoogste PSS (MiB) | 1 | 2 | 3 | Mediaan |
| --- | ---: | ---: | ---: | ---: |
| Fase 14 | 623,75 | 668,43 | 667,29 | 667,29 |
| Fase 15 | 645,38 | 640,13 | 635,35 | 640,13 |

De mediaan daalde met 27,16 MiB. De reeksen overlappen en de drie
nieuwe pogingen blijven boven 550 MiB. Na drie seconden op het
startscherm keerde de app alle keren terug in hetzelfde proces.
De extra ADB-metingen kunnen de frametijden beïnvloeden.

De aparte Android-sessietest hervatte ook in hetzelfde proces en schakelde
bij inactiviteit van 30 naar 15 FPS. Na afronding stopte de emulator met
code 139. Het emulatorlog meldde herhaaldelijk `error null ctx` in de
grafische laag van de host. Er was toen geen volgende proef gestart.
De oorzaak is niet vastgesteld. De volgende proeven gebruikten dezelfde
APK op de opnieuw gestarte emulator.

## Korte sessies zonder opstartmetingen

Dezelfde `field`-proef als in fase 14 meet ook een eerste 2D-frame met
de lokale prestatiemeter. De proef gebruikt een gesimuleerde wereld en
koppelt de gevechtsscène rechtstreeks. De volledige overgang vanuit de
stad bevat extra werk. Vergelijk de twee tijdmetingen daarom afzonderlijk.

| Proef | Opbouw (ms) | Eerste 2D-frame (ms) | FPS | >50 ms | >100 ms | Hoogste PSS (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 na herstart | 479,22 | 328,30 | 28,51 | 10 | 2 | 403,61 |
| 2 | 186,52 | 144,70 | 29,65 | 4 | 2 | 451,38 |
| 3 | 191,41 | 135,56 | 29,29 | 4 | 3 | 455,41 |
| Mediaan fase 15 | 191,41 | 144,70 | 29,29 | 4 | 2 | 451,38 |
| Mediaan fase 14 | 172,21 | 130,92 | 29,73 | 5 | 2 | 485,52 |

De eerste proef na herstart duurde duidelijk langer. Ook in de andere
twee proeven overschreed het eerste frame de grens van 100 ms. In deze
reeks is de mediaan verslechterd. De sessiemeter neemt slechts twee
PSS-monsters per poging na het opstarten.

## Duurtest met vereenvoudigde kaarten

De bestaande duurtest voltooide 30 rondes in 1.866,70 seconden. Elke
ronde wisselt tussen Cerulean en Pewter met 25 bewegende spelers,
45 seconden stad en 15 seconden 2D-herhaling. De proef laat onder meer
de HUD van de wereld, NPC's en de overgangspijlen weg. Alleen deze
vereenvoudigde proef bleef onder de extra grens van 450 MiB.

| Meetpunt | Stad | 2D-gevecht |
| --- | ---: | ---: |
| FPS | 29,20 | 29,48 |
| p95 (ms) | 33,48 | 37,80 |
| Langste frame (ms) | 21.606,36 | 1.820,37 |
| Frames boven 50 ms | 70 van 39.944 | 68 van 13.288 |
| Frames boven 100 ms | 32 | 32 |

De duur en de 62 ADB-metingen zijn gecontroleerd met
`android_validation.soak`. De hoogste PSS was 437,31 MiB en de mediaan
412,27 MiB, tegen 472,06 en 457,54 MiB in fase 14. De mediaan van de
eerste tien metingen was 420,11 MiB en die van de laatste tien 412,74 MiB.
De hoogste swap-PSS was 0,50 MiB. Na elke ronde bleven 421 nodes en geen
losse nodes over. Het statische geheugen groeide na opruimen vanaf ronde
twee met 1,35 MiB. Het textuurgeheugen bleef 28,66 MiB.

Het doel voor lange sessies zonder ernstige vertraging is **niet gehaald**.
De eerste tien rondes hadden geen frames boven 100 ms. In ronde 22 en 23
duurden de langste stadsframes respectievelijk 7,37 en 21,61 seconden.
Ronde 23 liep van ongeveer 17.21.37 tot 17.22.56. Op de host meldde
het systeemlog tussen 17.22.37 en 17.22.45 geheugendruk. Dat is een
mogelijke verstoring van de meting. De oorzaak is niet vastgesteld.
Alle frames tellen mee. De opbouw van de herhaling wordt apart gemeten
en duurde mediaan 135,4 ms tegen 109,6 ms in fase 14. Bij het afsluiten
meldde de emulator opnieuw een ongeldige kleurbuffer.

Een volgende proef moet de lange sessie op een rustige host herhalen,
met gelijktijdige registratie van geheugendruk op de host. Meet ook
afzonderlijk welke stappen bij `start_battle_replay` de meeste tijd kosten.

## Gerichte regressiecontroles

Alle 59 Python-tests en 20 gerichte Godot-controles slaagden. Ze
controleren onder meer de animatie en het vrijgeven van de pijlen,
de gevechtsovergang, menu's, herhalingen, de arenacatalogus en 3D.
De stadiontest gebruikt nu de actuele tribune-indeling en de spelcamera
voor 324 combinaties van draaihoek, kanteling en zoom. De controle op
zichtbaarheid van supporters is met een grafisch venster uitgevoerd.
Bij afsluiten meldden de desktoptests voor Skills, herhalingen en
3D-gevechtsintroducties nog ObjectDB-waarschuwingen. Een volledige
browsertest, een online sessie en een fysieke telefoon vallen buiten
deze meting.
