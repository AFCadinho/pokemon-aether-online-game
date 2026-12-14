# Fase 12 — lokale prestatietest op Android

De [praktijkroute](android-validation.md#praktijkproef-met-vrijwilligers) kan
vanaf de speelbare wereld worden gemeten zonder ADB of extra meetapp.
In **Instellingen → Hulp** staat onderaan **Lokale prestatietest**.
Kies **Test starten** en sluit het menu. Keer daar na de route terug en kies
**Test stoppen**. De regels laten per onderdeel de actieve tijd, gemiddelde
FPS, p95 en aantallen frames boven 50 en 100 ms zien.

De test staat standaard uit. Het overzicht blijft in het werkgeheugen
tot wissen, een nieuwe test of het verlaten van de wereld. Alleen de knop
**Resultaten kopiëren** plaatst de JSON op het systeemklembord. Wissen
in de game wist een eerder gekopieerde tekst niet uit het klembord.
De proef stuurt niets op en verandert de bestaande instelling voor het
delen van diagnostiek niet. De JSON bevat spelversie, Android-API, door
Android gemeld RAM, profiel, FPS-limiet en technische tellers. Namen,
apparaat-ID, chat, kaartnamen en logs ontbreken.

## Een vrijwillig gedeelde samenvatting beoordelen

Gebruik vanuit de frontend van het slot een lokaal bestand met alleen de
gekopieerde JSON. Houd individuele resultaten buiten Git.

```sh
python3 tools/performance/android_field_report.py --strict "$rapport"
python3 -m unittest discover -s tests -p test_android_field_report.py
```

- Code 1 betekent dat het bestand onleesbaar is of het schema niet klopt.
  De controle accepteert uitsluitend bekende velden.
- Code 2 met `--strict` wijst op ontbrekende dekking of signalen voor
  onderzoek. Onder `missing` staan de nog ontbrekende onderdelen. De
  richtlijn is 1.800 actieve seconden, waarvan minimaal 600 in de wereld
  en 600 in 2D-gevechten, tien laadmomenten, drie bezoeken per menu en
  drie hervattingen bij een stabiel Performance-profiel met 30 FPS.
- Onder `review` staan onderdelen met frames boven 100 ms, PSS vanaf
  500 MiB of warmtestatus vanaf 3. Voor wereld en 2D-gevechten met elk
  voldoende speeltijd gelden ook gemiddeld minder dan 29,5 FPS of p95
  boven 34 ms. Code 0 met `--strict` betekent dat deze automatische
  controles geen aandachtspunten vonden. Controleer daarnaast zelf
  apparaattype, testroute, speelervaring, starttijd, uitval en accuverloop.

De meting gebruikt intervallen tussen engineframes. De p95 is naar boven
afgerond op 0,1 ms tot 100 ms. Langere intervallen delen één klasse.
`firstEntryMs` en `entryPeakMs` meten het eerste en het langste frame
bij binnenkomst. Ze omvatten ook ander werk in dat frame. Serverlatentie
en tijd van aanraken tot schermverversing vragen afzonderlijke metingen.
Een bezoek is een overgang naar een andere gemeten toestand. Een kaart
die tussen twee frames volledig wordt geladen kan ontbreken. Hervattingen
tellen ook tijdelijke focuswissels mee. Pauzes en door de bestaande
Android-runtime herkende inactiviteit tellen niet mee als lange frames.

De test hergebruikt beschikbare Android-metingen of leest lokaal ongeveer
elke zes seconden PSS en warmtestatus uit. Een streepje betekent dat een
meting ontbreekt. De hoogst gemeten waarde over de hele sessie kan korte
pieken missen. De warmtestatus is een niveau van 0 tot 6, geen temperatuur
in graden. Een crash kan de volledige lokale meting verloren laten gaan.

## Offline controle op 14 december 2026

Gebaseerd op `4afba635a` met de wijzigingen van deze fase. De offline
diagnose-APK draaide op Android 13 met twee virtuele x86_64-kernen,
2 GiB RAM, 1280 × 720 en Vulkan Mobile via de RTX 3070 Laptop van de host.
De emulator meet geen representatieve telefoonwarmte of mobiele GPU-belasting.
Er was geen fysieke telefoon aangesloten en er is geen online test uitgevoerd.

De aparte korte proef met `--soak-probe soak` doorliep twee rondes met
25 gesimuleerde spelers en een herhaling van een 2D-gevecht. De camera
bewoog circa 36 seconden door twee steden. De gevechtsherhaling liep
in totaal circa 12 seconden. De lokale prestatietest stond hierbij uit.

| Onderdeel | Gem. FPS | p95 (ms) | Maximum (ms) | >50 ms | >100 ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| Wereld | 30,00 | 33,47 | 43,20 | 0 | 0 |
| Gevecht | 30,01 | 37,42 | 82,05 | 2 | 0 |

De hoogste PSS-steekproef via ADB bedroeg 483,1 MiB. Beide haperingen
vielen bij de eerste start van de herhaling. De p95 bij gevechten en de
beperkte geheugenmarge verdienen een vervolgmeting op fysieke hardware.
Deze korte proef vervangt de [duurtest uit fase 11](android-headroom-2026-12-14.md) niet.

## Opening van vensters en gevechten

De aparte `interface`-proef mat in drie nieuwe processen het eerste
opbouwen en tonen van elk venster tot het volgende engineframe. De
Pokédex ging één keer over 100 ms. Bij heropening bleven de drie menu's
in deze reeks onder 34 ms. De proef bevat geen serververzoeken.

| Venster | Eerste opening 1 (ms) | 2 (ms) | 3 (ms) |
| --- | ---: | ---: | ---: |
| PC | 71,89 | 67,53 | 65,76 |
| Pokédex | 120,51 | 92,01 | 92,24 |
| Tas | 71,05 | 69,06 | 61,50 |

Het scenario `field` gebruikt een gesimuleerde wereld en kaartwissel,
de echte menu's en een offline 2D-herhaling. De test gaat tijdens het
gevecht drie seconden naar Home en controleert het proces en de actieve
duur. De test leest de samenvatting vóór het wissen rechtstreeks uit
en laat het systeemklembord ongemoeid. Een aparte controle gebruikt
54.000 kunstmatige tijdstippen voor de histogrammen. Elk rapport uit
de test-APK bevat een extra veld `failures`. De beoordelaar markeert
het daarmee altijd als oefenmeting.

De eerste versie van deze proef las de hele gevechtsscène pas bij
binnenkomst vanaf schijf. Dat leverde drie openingsframes van 1.948,
1.966 en 1.979 ms op. PSS piekte in dezelfde runs op respectievelijk
499,22, 528,82 en 528,63 MiB. In de game houdt `world.gd` de scène
via `BATTLE_SCENE` al vanaf het laden van de wereld vast. Daarom laadt
de definitieve proef deze scène vooraf. De proef bouwt de interface nog
wel op bij de start van de herhaling. De game kan bij wilde gevechten
ook de interface al voorbereiden. De cijfers beschrijven dus één
specifiek pad door de client.

## Drie proeven met vooraf geladen scène

In elk nieuw proces stond het delen van prestatiegegevens uit. De proef
registreerde telkens één hervatting in hetzelfde proces en twee lokale
PSS-metingen gedurende ongeveer elf actieve seconden. De warmtestatus
op de emulator bleef 0. De FPS hieronder omvatten het openen van het
gevecht, de eerste acties en de hervatting, samen ruim negen actieve
seconden per proef. De achtergrondtijd is uitgesloten.

| Proef | Eerste frame 2D (ms) | FPS 2D | p95 (ms) | >50 ms | >100 ms | Hoogste PSS hele sessie (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 167,54 | 29,22 | 46,6 | 6 | 2 | 494,51 |
| 2 | 170,42 | 29,31 | 43,1 | 10 | 2 | 515,47 |
| 3 | 178,10 | 29,34 | 44,0 | 5 | 2 | 519,04 |

De strenge controle gaf telkens code 2 door de beperkte dekking en
frames boven 100 ms. Bij proef 2 en 3 meldde ze ook het overschrijden van
500 MiB. De verschillende opstellingen van de stadsproef en de menuproef
laten geen conclusie toe over de kosten van de meetfunctie zelf.
De correctie van de laadvolgorde geldt uitsluitend voor de test.

Meet in een vervolg het opbouwen, koppelen en voor het eerst tekenen van
de 2D-interface apart, ook als het spel de interface vooraf voorbereidt.
Vergelijk PSS vlak vóór, tijdens en na het gevecht met dezelfde HUD.
Controleer daarna met vrijwilligers de volledige online route. Zonder die
gegevens blijft de speelbaarheid op een toestel met 3–4 GB RAM onzeker.
