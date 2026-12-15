# Fase 29 — Dertig minuten spelen en batterijbesparing op Android

**De game hield 30 FPS vast in de stad en in de 2D-herhalingen.** Het
proces bleef 30 minuten en 9 seconden lang actief voor alle dertig rondes.
Tijdens het spelen duurde één van de 54.068 frames langer dan 50 ms.
Alle dertig afzonderlijk gemeten overgangen naar gevechten duurden meer
dan 100 ms tot het eerstvolgende getekende beeld. De hoogste geheugenmeting
bij het laden kwam op 502,75 MiB. Daarmee blijft de grens van 500 MiB open.

De bestaande batterijbesparingsmodus verlaagde bij stilstand de CPU-tijd
per seconde in twee proeven met **45,77% en 44,97%**. Deze fase voegt
metingen toe. Het spelgedrag en de standaardinstellingen blijven gelijk.

## Opstelling

De [wereldproef en de afzonderlijke spaarproef](android-validation.md#duurtest-en-batterijbesparing-met-de-release-engine)
gebruiken de spelcode van frontend `0c1033ee5` met de meetcode uit deze
fase. Ze draaien offline met de release-engine van Godot 4.6.2 in speciaal
gebouwde testpakketten. De emulator gebruikt Android 13, twee virtuele
x86_64-kernen, 2 GiB RAM en 1280 × 720 pixels. Vulkan Mobile gebruikt de
RTX 3070 Laptop van de host. Het profiel is Performance, 2D, 30 FPS.

Een ronde begint met een lokaal chatbericht. De speler staat 45 seconden
in Cerulean City tussen 25 bewegende avatars. Daarna volgt 15 seconden
van een vaste herhaling met twee beurten. Het eindscherm kan al in beeld
zijn. De proef controleert of de herhaling vooruitgaat en de gevechtsscène
bij terugkeer is vrijgegeven. De 30 rondes duurden 1.809,34 seconden,
waarvan 1.801,22 seconden in de twee speelvensters. Laden vooraf, extra
overgangspijlen en menucontroles achteraf vallen buiten de rondetijd.

## Stabiliteit tijdens het spelen

| Onderdeel | FPS | Eerste 5 rondes | Laatste 5 rondes | p95 (ms) | Langste frame (ms) | Boven 50 ms |
|---|---:|---:|---:|---:|---:|---:|
| Stad | 30,00 | 30,01 | 30,00 | 33,51 | 43,44 | 0 |
| 2D-herhaling | 30,06 | 30,05 | 30,06 | 38,25 | 51,16 | 1 |

Het enige langere frame viel in de vijftiende herhaling. De proef meet
frame-intervallen in Godot. De opbouw van het gevecht valt buiten deze
vensters. De [metingen uit fase 28](android-battle-transition-2026-12-15.md)
laten de overgang apart zien.

| Tijd vanaf de startaanroep | Eerste gevecht | Mediaan volgende 29 |
|---|---:|---:|
| Eerstvolgend getekend beeld | 262,01 ms | 119,34 ms |
| Eerste zichtbare gevechtsinhoud | 301,44 ms | 150,62 ms |
| Volledig zichtbaar | 474,97 ms | 314,42 ms |

De app gebruikte per verstreken seconde gemiddeld 570,92 ms CPU-tijd,
opgeteld over alle threads. De eerste vijf rondes vroegen 567,54 ms per
seconde en de laatste vijf 573,11 ms (+1,0%). Geen van de 30 Android-metingen
meldde een verhoogde warmtestatus of actieve systeemspaarstand. De
367 metingen van geheugendruk op de host hadden een maximale tussenpoos
van 5,35 seconden. De mediaan van Linux `full avg10` was 0,00%, de hoogste
waarde 1,42%. De [eerdere debugproef](android-endurance-2026-12-14.md)
had een andere engine en veel meer geheugendruk op de host. Een direct
winstpercentage tussen die twee proeven zou misleidend zijn.

## Geheugen

| Meetpunt | Procesgeheugen (PSS) |
|---|---:|
| Hoogste ADB-meting bij laden, na 11,7 s | 502,75 MiB |
| Mediaan van alle 62 ADB-metingen | 444,64 MiB |
| Hoogste in de app gemeten 2D-herhaling | 456,70 MiB |
| Hoogste in de app gemeten terugkeer naar de stad | 447,06 MiB |
| Hoogste meting in de extra menucontroles | 486,75 MiB |

De eerste ADB-meting was de enige boven de grens. De mediaan van de
terugkeren daalde van 446,81 naar 437,14 MiB tussen de eerste en laatste
vijf rondes. Swap-PSS liep tijdens de proef op tot 171,16 MiB. We kunnen
uit de lagere PSS dus geen geheugenbesparing afleiden. Steekproeven kunnen
ook korte pieken missen.

Bij terugkeer bleven het aantal resources (1.153) en het textuurgeheugen
(80,61 MiB) gelijk. De release-engine gaf geen bruikbare statische
geheugenteller. Het rapport toont daarvoor `null`. Het aantal nodes steeg
per blok van vijf rondes met medianen van 4.200, 4.225, 4.242, 4.247,
4.252 en 4.257. Elke ronde kwam er een chatbericht bij. Vanaf het
twaalfde nieuwe bericht nam de telling met één node per ronde toe.

Een afzonderlijke Godot-proef zonder gevechten gebruikte dezelfde
systeemberichten met de Android-instelling voor de chat. Bij bericht 3
was het aantal nodes in de berichtenlijst 15 hoger dan bij de start.
Bij bericht 28 waren dat er 72. De toename van 57 komt precies overeen
met het verschil tussen de eerste en laatste vijf terugkeren in de stad.
Bij 120, 180 en 240 toegevoegde berichten bleef de lijst gelijk op
120 berichten en 163 extra nodes. Dit verklaart de groei in deze proef.
Het sluit andere geheugenlekken niet uit.

Voer deze controle uit vanuit de hoofdmap van de werkruimte met de
`slot` en `base` uit de [handleiding](android-validation.md).

```sh
ops/worktrees/slot-env "$slot" -- godot --headless --fixed-fps 60 --path "$base" \
  --script res://tests/startup_lazy_popups_check.gd -- --chat-soak
```

## Batterijbesparing in de stad

Twee nieuwe processen draaiden dezelfde stad met dezelfde bewegende
avatars en de batterijbesparingsmodus van de game ingeschakeld. De lokale
speler stond stil. Na vijf seconden opwarmen kreeg de sessieregeling
een gesimuleerde aanraking. Na de echte wachttijd en het meetvenster op
15 FPS volgde nog een gesimuleerde aanraking. Elk meetvenster duurde
15 seconden. De referentie per proef is het gemiddelde van de CPU-tijd
per seconde vóór en na het venster op 15 FPS.

| Proef | Tijd tot 15 FPS | Vooraf (ms/s) | Inactief (ms/s) | Na aanraking (ms/s) | Verschil |
|---|---:|---:|---:|---:|---:|
| 1 | 60,43 s | 533,76 | 288,85 | 531,56 | −45,77% |
| 2 | 60,50 s | 537,68 | 293,70 | 529,70 | −44,97% |

Beide proeven maten achtereenvolgens 30,00, 15,00 en 30,00 FPS.
De ingestelde limiet ging binnen de aanroep voor de gesimuleerde aanraking
terug naar 30 FPS. De proef meet geen vertraging tussen het aanraken van
een echt scherm en het eerste getoonde beeld. Beide analyses gaven code 0.
Het scherm, de GPU, de radio en het verbruik van het hele toestel vallen
buiten de CPU-meting.

## Grenzen en controles

Alle 83 gerichte Python-tests slaagden, evenals de Godot-controles voor
sessiebeleid, chatweergave en chatgroei. De drie Android-proeven leverden
volledige rapporten zonder scriptfouten.

De strenge analyse van de duurtest gaf code 2 voor `drawMs`,
`adbPssPeakMiB` en `growth.nodes`. De waarschuwingen in het Android-log gaan onder meer over een ongeldige UID,
ontbrekende muziek en ontbrekende aanmelding bij de offline proef.

De resultaten gelden voor deze emulator en vaste scenario's. Ze geven geen
zekerheid over een fysieke ARM-telefoon met 3 tot 4 GB RAM, de invloed van
een echte serververbinding, de accuduur in uren of de temperatuur tijdens
langdurig spelen.
