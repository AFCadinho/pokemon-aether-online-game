# Fase 19 — Chatgeschiedenis, geheugen en 2D-overgangen op Android

**De chat blijft begrensd. De game haalt nog geen stabiele 30 FPS
onder 500 MiB.** De [duurproef](android-validation.md#dertig-minuten-met-de-volledige-wereldinterface)
liep 30 minuten en 18 seconden in één Android-proces. De stad haalde
29,57 FPS en de 2D-herhalingen 28,70 FPS. De grootste geheugenpiek
trad op bij het laden van de wereld.

De basis is frontend `d27ec623c`. De gewijzigde spelcode staat in
`26d75b864`. Latere wijzigingen in development vallen buiten de APK's.
Beide offline debugversies draaiden met Godot 4.6.2 op Android 13,
twee virtuele x86_64-kernen, 2 GiB RAM en 1280 × 720. Vulkan Mobile
gebruikte de RTX 3070 Laptop van de host. Het profiel was Performance,
met 2D en een limiet van 30 FPS.

## Wat is veranderd

- De gedeelde berichtenlijst op Android bewaart de laatste 120 rijen
  over alle kanalen samen, inclusief systeemmeldingen en bijlagen.
  Een druk kanaal kan dus oudere regels van andere kanalen verdringen.
  Privégesprekken behouden hun eigen geschiedenis. Verwijderde regels
  laten hun vertaalbediening en tijdelijke lettertype-instellingen los.
- De interface bundelt gelijktijdige verzoeken om naar beneden te
  scrollen. Als het gevechtslog zichtbaar is, slaat de game de indeling
  en lettertypecontrole van de verborgen chat over. De gedeelde
  interface gebruikt deze wijzigingen ook op desktop en in de browser.
- Android maakt het evolutiescherm en twee moderatievensters pas bij
  gebruik. Na de evolutie laat de interface de drie textuurverwijzingen los.
- In Performance met 2D kan de wereld tijdens de overgang achter het
  gevecht blijven staan. Zonder aangeleverde overgangsafbeelding en met
  een actieve wereldinterface vervalt een schermkopie. Een aangeleverde
  afbeelding blijft behouden. Ook het 3D-laadscherm vermijdt een kopie
  die het voorheen direct weer vrijgaf.

## Chatproef met 360 berichten

Twee nieuwe Godot-processen op desktop gebruikten dezelfde interface.
Elke drie frames kwamen er tien lokale meertalige systeemberichten bij.
Vooraf stond er één systeemregel. De node-telling omvat de lijst, het
verborgen sjabloon en interne kinderen. De MiB-kolommen tonen de groei
van de statische Godot-teller sinds het begin van de proef.

| Toegevoegd | Nodes zonder limiet | Nodes met limiet | MiB zonder limiet | MiB met limiet |
| ---: | ---: | ---: | ---: | ---: |
| 120 | 488 | 484 | 25,05 | 24,84 |
| 240 | 968 | 484 | 49,91 | 24,92 |
| 360 | 1.448 | 484 | 75,16 | 25,04 |

Het verschil na 360 berichten was **50,12 MiB**. De proef isoleert de
limiet in dezelfde codeversie. Android-PSS en berichten met grote
bijlagen kunnen anders uitvallen. De APK controleert na de tijdmetingen
ook een reeks berichten in één frame, inclusief een spelersbericht,
een systeemrij en een waarschuwing. De oudste regel moet vrijkomen
terwijl het sjabloon en de juiste laatste 120 regels blijven bestaan.

Herhaal vanuit de werkruimte met het toegewezen slot.

```sh
slot=slot-b
for mode in unlimited android; do
  ops/worktrees/slot-env "$slot" -- godot --headless \
    --path ".worktrees/$slot/frontend" \
    --script res://tests/startup_lazy_popups_check.gd -- "--chat-$mode"
done
```

## Vier korte proeven op dezelfde emulator

Elke proef startte een nieuw proces met twee rondes van vijf seconden
stad en vijf seconden herhaling. De overgang eindigt bij het volgende
getekende frame. De PSS-piek komt uit de meetpunten van de game.

| Volgorde | APK | Nodes stad | Statisch stad (MiB) | Piek PSS (MiB) | Piek swap-PSS (MiB) | Overgang 1 / 2 (ms) |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 1 | Basis | 4.279 | 235,66 | 505,10 | 164,24 | 489 / 184 |
| 2 | Nieuw | 4.183 | 234,50 | 540,40 | 0,18 | 371 / 311 |
| 3 | Nieuw | 4.183 | 234,53 | 535,08 | 0,25 | 513 / 163 |
| 4 | Basis | 4.279 | 235,66 | 531,39 | 0,28 | 390 / 232 |

Er stonden telkens 96 minder nodes in de stad. De proef toont geen
consistente versnelling van de overgang of daling van de PSS-piek.
Het swapgebruik van de eerste poging wijkt sterk af.

## Afzonderlijke opstartmeting

Na een herstart van de emulator en een korte opwarmproef zijn beide
versies met `--startup-memory world` gemeten. Deze processen tellen
alleen voor de opstartmeting. ADB bemonsterde tot de stad in beeld kwam.

| APK | Metingen | Piek PSS (MiB) | Tijdstip (s) | Piek swap-PSS (MiB) | PSS in stad (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: |
| Basis | 56 | 619,12 | 10,63 | 0,32 | 507,48 |
| Nieuw | 57 | 700,96 | 9,73 | 0,31 | 504,33 |

De gemeten piek lag **81,84 MiB hoger**. Dat is een mogelijke regressie.
Het verschil ontstaat al vóór het opbouwen van de stad. Eén poging per
versie in vaste volgorde is te weinig om de oorzaak te bepalen.
Herhaal de opstartmeting in omgekeerde volgorde met aparte tijdstempels
voor laden, compileren en vrijgeven van de wereldinterface.

## Duurmeting met 25 bewegende avatars

De eerste emulatorpoging eindigde met status 143 na 28 geregistreerde
rondes. Tot dan haalde de stad 30,01 FPS en de herhaling 30,04 FPS met
samen één frame boven 100 ms. De reden van beëindiging is onzeker.
Deze poging is uitgesloten van de onderstaande volledige meting.

De tweede sessie voltooide 30 rondes van 45 seconden stad en 15 seconden
2D-herhaling. Alle gevechten gingen vooruit en de scènes kwamen vrij.
De extra pijlen en menucontroles volgden na de rondes.

| Onderdeel | FPS | p95 (ms) | Boven 50 ms | Boven 100 ms | Langste frame (ms) |
| --- | ---: | ---: | ---: | ---: | ---: |
| Stad | 29,57 | 34,35 | 152 | 50 | 2.307,20 |
| 2D-herhaling | 28,70 | 45,81 | 399 | 23 | 2.579,36 |

De eerste overgang duurde 1.152 ms. De mediaan van de volgende 29 was
221 ms. In [fase 18](android-endurance-2026-12-14.md) was dat 854 ms.
De 73 frames boven 100 ms zijn er minder dan de eerdere 494. De host
had ook minder geheugendruk. De mediaan van Linux `full avg10` daalde
van 3,19% naar 0,44%. De piek was nog 33,86%. De grootste haperingen
vielen in rondes 1 en 12, bij nabije drukmetingen van 27,39% en 20,58%.
De verschillen tussen sessies zijn daardoor geen zuivere meting van
de codewijzigingen. In rondes 21–25 haalde 2D ook bij een lage mediane
hostdruk van 0,08% slechts 28,32 FPS.

De game mat maximaal 594,57 MiB PSS bij het laden van de wereld en
556,15 MiB in de gevechten. De 61 periodieke ADB-metingen gaven een
mediaan van 510,53 MiB, een piek van 555,91 MiB en maximaal 19,62 MiB
swap-PSS. De steekproeven hebben een andere frequentie dan de opstartproef.

Na elke terugkeer bleven de texturen op 79,36 MiB, de resources op
1.155 en de losstaande nodes op twee. Tussen de eerste en laatste
terugkeer kwamen er 116 nodes bij. Dit past bij 29 extra berichten
van vier nodes. De duurproef zelf bereikt de limiet van 120 niet.
De statische mediaan steeg van 238,46 naar 244,60 MiB tussen de eerste
en laatste vijf terugkeren.

De strenge analyse gaf code 2 voor stad, 2D, geheugen, overgangen
en groei van het aantal nodes. Alle 67 gerichte Python-tests en negen
Godot-controles slaagden. Bij het afsluiten van de gevechtsherhaling
meldde Godot een ObjectDB-waarschuwing. De offline APK meldde ontbrekende
muziek, een ongeldige UID en ontbrekende aanmelding. De bekende afwijking
van de HP-balk in de korte testopname blijft zichtbaar. Online spelen,
een volledige browsertest en een fysieke telefoon vielen buiten de proef.
