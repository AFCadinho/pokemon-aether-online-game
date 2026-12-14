# Fase 18 — Een halfuur in Cerulean City met 2D-gevechten

**De sessie bleef draaien. De doelen van 30 FPS en minder dan 500 MiB
zijn in deze proef niet gehaald.** De host had tijdens de meting veel
geheugendruk. Deze proef geeft onvoldoende zekerheid over speelbaarheid
op Android-telefoons met 3 tot 4 GB RAM.

## Opstelling

De [duurproef](android-validation.md#dertig-minuten-met-de-volledige-wereldinterface)
gebruikt de spelcode van [fase 17](android-startup-battle-2026-12-14.md)
op frontend `f42604915` met de test van `43931ffbe`. De latere wijzigingen
in de verwerking van andere spelers uit `d0a7c672c` zaten buiten deze APK.
De offline debugversie draaide op Android 13 met twee virtuele x86_64-kernen,
2 GiB RAM en 1280 × 720. Godot 4.6.2 gebruikte Vulkan Mobile en de RTX 3070
Laptop van de host, met Performance, 2D en een limiet van 30 FPS.

Na een korte controle startte een nieuw Android-proces. De wereld, NPC's,
overgangspijlen, chat en interface bleven geladen. Iedere ronde voegde
één lokaal bericht met Latijnse en Chinese tekens toe. Daarna volgden
45 seconden met 25 bewegende testspelers en 15 seconden met dezelfde
2D-herhaling. Die duurt twee beurten. Het eindscherm kan al zichtbaar
zijn binnen het meetvenster. De proef meet geen 15 seconden onafgebroken
aanvalsanimaties. De speler zelf staat stil.

Alle 30 herhalingen gingen vooruit en de scène kwam elke keer vrij.
De 30 rondes duurden samen **31 min 1,36 s**, inclusief de overgangen.
De afzonderlijke speelvensters besloegen samen 1.802,25 seconden.
Het laden vooraf, vijf seconden met extra pijlen en de menucontroles
achteraf vallen buiten de rondetijd. Het proces bleef hetzelfde.

## Framestabiliteit

| Onderdeel | Frames | FPS | p95 (ms) | Boven 50 ms | Boven 100 ms | Langste frame (ms) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Stad | 37.473 | 27,73 | 39,42 | 990 | 291 | 13.750,30 |
| 2D-herhaling | 11.301 | 25,05 | 59,05 | 908 | 203 | 3.481,95 |
| Extra pijlen | 151 | 30,18 | ≤ 50 | 0 | 0 | 42,80 |

Alle haperingen tellen mee. De FPS volgt uit het aantal frames gedeeld
door de gemeten tijd. De p95 van de stad en de gevechten komt uit alle
Godot-frame-intervallen per onderdeel. Voor de extra pijlen is alleen de
bovengrens uit het histogram beschikbaar.

| Rondes | Stad (FPS) | 2D (FPS) | Overgang (ms) | Geheugendruk host (%) |
| --- | ---: | ---: | ---: | ---: |
| 1–5 | 27,48 | 23,03 | 1.733,81 | 8,18 |
| 6–10 | 24,08 | 17,92 | 2.866,57 | 10,54 |
| 11–15 | 29,91 | 28,78 | 296,90 | 0,91 |
| 16–20 | 29,49 | 26,87 | 764,66 | 1,56 |
| 21–25 | 26,14 | 24,92 | 1.214,81 | 7,12 |
| 26–30 | 29,32 | 28,81 | 498,44 | 1,71 |

De laatste twee kolommen tonen medianen per blok. De overgang loopt
van de startaanroep tot het volgende getekende frame. De eerste duurde
1.084,51 ms, de 29 volgende mediaan 853,79 ms. Van alle afzonderlijk
gemeten stappen kostte het koppelen van de scène de meeste tijd
(mediaan 367,50 ms). Het instellen van de herhaling kostte 197,03 ms.

De blokken gebruiken de tijdstippen van de stad en de terugkeren in het
Android-log en Linux `full avg10` op de host. Van de 336 hostmetingen
was de mediaan 3,19% en de piek 37,38%. Er waren twee gaten van 18,99
en 17,25 seconden. Beide langste frames vielen in ronde 7. De dichtstbijzijnde
hostmeting bij het langste stadsframe lag 8,31 seconden na het einde
van dat frame. De samenhang per blok is zichtbaar, maar de precieze
oorzaak van een afzonderlijke hapering blijft onzeker.

## Geheugen en chat

De hoogste van 62 metingen in de app was **544,45 MiB PSS** in de
eerste herhaling. De 63 ADB-metingen hadden een mediaan van 476,55 MiB,
een piek van 543,96 MiB en maximaal 36,11 seconden tussen twee metingen.
De hoogste swap-PSS was 66,10 MiB. Een dalende PSS bij oplopend
swapgebruik bewijst geen geheugenbesparing. De tellers overlappen.
De grove steekproeven kunnen korte opstartpieken missen.

| Na terugkeer in de stad | Mediaan ronde 1–5 | Mediaan ronde 26–30 |
| --- | ---: | ---: |
| PSS (MiB) | 500,49 | 478,40 |
| Statisch Godot-geheugen (MiB) | 239,66 | 245,84 |
| Texturen (MiB) | 79,36 | 79,36 |
| Nodes | 4.292 | 4.394 |
| Resources | 1.155 | 1.155 |
| Losstaande nodes | 2 | 2 |

Tussen de eerste en laatste terugkeer kwamen er per saldo 114 nodes
bij. Een afzonderlijke Godot-controle zonder gevechten voegde dezelfde
30 berichten toe aan de berichtenlijst van de wereldinterface. Inclusief
interne kinderen groeide de lijst met 120 nodes. Elk bericht voegt een
tekstlabel, schuifbalk, timer en aanraakbediening toe. De 29 extra
berichten tussen beide terugkeren verklaren daarmee ongeveer de
waargenomen groei. Het herhaald gebruik van dezelfde tekens test een
beperkte verzameling glyphs. Het aandeel van het lettertype in de
stijging van 6,18 MiB statisch geheugen is onbekend.

## Beoordeling en vervolg

Alle 67 gerichte Python-tests slaagden. De korte proef werd als
duurmeting geweigerd (code 1). De volledige proef gaf met `--strict`
code 2 voor stad, gevechten, PSS, overgangstijd, groei van het aantal
nodes en de gaten in de hostmetingen. De schermafbeeldingen bevestigen
de stad, het gevechtsvenster en de extra pijlen met het dertigste bericht.
Bij het eindscherm meldt het log een uitgeschakelde tegenstander terwijl
diens balk nog 100% toont. Het laatste frame van de testopname bevat
het uitschakelevenement zonder bijgewerkte HP voor de tegenstander.

De offline APK meldde ontbrekende muziek, een ongeldige UID en
accountfuncties zonder aanmelding. De proef omvat geen online sessie,
kaartwissels of thermische belasting van een telefoon. Herhaal eerst op
een rustige host met de actuele avatarcode. Meet daarna tijdens normaal
online spelen op een fysiek toestel van 3 tot 4 GB, met extra aandacht
voor de eerste gevechtsovergang, drukke chat en geheugenpieken. Tot die
tijd blijft Performance met 2D en 30 FPS een voorlopig advies.
