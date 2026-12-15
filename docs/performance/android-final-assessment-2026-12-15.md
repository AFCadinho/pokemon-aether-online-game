# Fase 30 — Eindbeoordeling van Android-prestaties

**Mijn advies is om spelers met 3 tot 4 GB RAM te laten beginnen met
Prestaties, 2D en 30 FPS.** De resultaten rechtvaardigen een praktijkproef
met die instellingen. Voor een officiële minimale toesteleis ontbreekt nog
een halfuurmeting op fysieke telefoons in beide geheugengroepen.

De vier gewone speelproeven haalden ongeveer 30 FPS. De hoogste meting
tijdens een gevecht was 465 MiB. Bij de menu's kwam de app tot 503 MiB.
Het grootste risico is het laden van de wereld. In vier afzonderlijke
opstartproeven piekte het proces tussen **696 en 709 MiB**. Ik zou eerst
deze laadpiek aanpakken en de huidige grafische kwaliteit behouden.

De [vervolgmeting van de wereldinterface](android-hud-peak-2026-12-15.md)
laat na het opsplitsen van het script pieken van 584 en 586 MiB zien.
De metingen hieronder blijven de referentie van vóór die wijziging.

## Oorspronkelijke doelen

| Doel | Beoordeling |
|---|---|
| 3–4 GB, 30 FPS in de wereld en in 2D | Gehaald in de korte emulatorproeven met 25 bewegende avatars. De GPU van een goedkope telefoon blijft een open vraag. |
| 3–4 GB, minder dan 500 MiB procesgeheugen in 2D | Gegevens uit de stad en de gevechten staan hieronder. De laadpieken overschrijden het doel. |
| Minstens 30 minuten spelen zonder ernstige terugval of crash | Gehaald in één offline sessie met 2 GiB op de emulator. De proef met 3 en 4 GiB was korter. |
| 6 GB, 60 FPS in de wereld en 2D, 30 FPS in 3D, minder dan 700 MiB in 2D | Onvoldoende meetgegevens voor deze combinatie op fysieke hardware. |
| 8+ GB, 60 FPS in de wereld, 2D en 3D, minder dan 900 MiB in 2D | Onvoldoende meetgegevens voor de volledige game. Eerdere 3D-metingen verschillen sterk per kwaliteitsinstelling. |
| Geen spelonderdelen afsluiten voor goedkope toestellen | Het profiel wijzigt de weergave. Alle gebieden en alle soorten gevechten doorlopen valt buiten de geteste route. |

## Welke instelling krijgen spelers?

De [lokale toesteltest](android-advice-2026-12-13.md) combineert de
gerapporteerde hoeveelheid geheugen met onder meer de renderer, de
beschikbare ruimte in het werkgeheugen en een korte proef tijdens het
inloggen. Een snelle proef kan de geheugenlimiet voor het profiel niet
opheffen. Onder 5 GiB is het advies Prestaties, van 5 tot 7 GiB hoogstens
Gebalanceerd en vanaf 7 GiB hoogstens Kwaliteit.

| Opgegeven RAM | Advies bij gunstige omstandigheden | FPS-limiet | Na accepteren | Kwaliteit bij eigen keuze voor 3D |
|---|---|---:|---|---|
| 3 of 4 GB | Prestaties | 30 | 2D | Laag |
| 6 GB | Gebalanceerd | 60 | 2D | Laag |
| 8+ GB | Kwaliteit | 60 | 2D | Gemiddeld |

Dit zijn limieten en voorkeuren. Ze voorspellen de werkelijk behaalde
framerate niet. Ultra blijft handmatig beschikbaar. Een nieuwe installatie
met weinig RAM start al in 2D met 30 FPS. Bestaande handmatige keuzes
kunnen afwijken. Via **Instellingen → Beeld → Toestel opnieuw testen**
kan een speler het advies opnieuw toepassen. Bij een handmatige
[profielkeuze](android-profiles-2026-12-13.md) zijn de gevechtsmodus
en een losse FPS-limiet afzonderlijke instellingen. Kies 2D en **Volg
profiel** voor de FPS-limiet bij Prestaties.

## Nieuwe metingen op 3 en 4 GiB

De offline test gebruikt spelcode uit frontend `7c62e94a4`, de
release-engine van Godot 4.6.2 en een lokaal ondertekende x86_64-test-APK.
Android 13 draait met twee virtuele kernen, 1280 × 720 en Vulkan Mobile
op de RTX 3070 Laptop van de host. Frame pacing is voor de emulator
uitgeschakeld. De APK heeft geen internettoegang. Ze gebruikt een vaste
selectie assets, geen spelersaccount en geen live server. De meting
stelt Prestaties, 2D en 30 FPS expliciet in. Een aparte test controleert
het advies met gesimuleerde geheugenwaarden.

Voor elke RAM-instelling doorliepen we twee emulatorsessies zonder
snapshot. De volgorde was 3, 4, 4, 3 GiB. De eerste twee sessies
begonnen met extra geheugenmetingen tijdens het laden en daarna een
gewone speelproef in een nieuw proces. In de laatste twee sessies was
de volgorde omgekeerd. Alle proeven gebruiken hetzelfde pakket. Een
eerste proces na het starten van de emulator kan nog gegevens van een
eerdere installatie hebben. De steekproef is klein.

### Piek bij het laden

De kolom **Proces** geeft aan welk proces als eerste of tweede startte
na het opstarten van de emulator. De piek is de hoogste steekproef van
proces-PSS tijdens het laden. PSS telt een evenredig deel van gedeeld
geheugen mee. Native Heap is een deel van dezelfde meting. Alle
geheugenwaarden hieronder zijn in MiB.

| RAM | Proces | Laatste laadstap | Metingen | Vanaf 500 MiB | Piek | Native Heap |
|---|---|---|---:|---:|---:|---:|
| 3 GiB | eerste | hud_script | 39 | 13 | 695,67 | 624,81 |
| 4 GiB | eerste | hud_script | 34 | 12 | 698,47 | 630,64 |
| 4 GiB | tweede | hud_script | 33 | 11 | 696,15 | 628,53 |
| 3 GiB | tweede | hud_script | 33 | 12 | 708,77 | 631,30 |

In alle vier proeven was het laatst ontvangen signaal `hud_script`, de
voorbereiding van het interfacescript. Ook bij de tweede processtart
bleef de piek rond 700 MiB. Dit signaal is een aanwijzing voor gericht
onderzoek. Het wijst de gebruikte bytes niet aan één script toe. Android
meldde via `MemTotal` ongeveer 2.971 en 3.914 MiB voor de twee configuraties.

De [duurtest](android-endurance-power-2026-12-15.md) bemonsterde
het proces via ADB om de 30 seconden. De 502,75 MiB uit die test was
één steekproef tijdens het laden. De nieuwe opstartproef meet meerdere
keren per seconde. Andere RAM-instellingen en meetfrequenties maken
een directe regressieclaim onbetrouwbaar. Ook [fase 22](android-templates-2026-12-15.md)
vond in een aparte releaseproef al een piek van 712 MiB op 2 GiB.

### Spelen en menu's

De vier gewone proeven hadden geen intensieve ADB-meting. Elke proef
bevatte drie keer vijf seconden Cerulean City en vijf seconden van een
2D-herhaling. Daarna volgden extra overgangspijlen, chat en menu's.
De stadskolom voor PSS is één meting na het plaatsen van de avatars.
Gevecht is de hoogste PSS van de drie herhalingen. De laatste kolom is
de hoogste PSS van de afzonderlijke chat-, menu-, tas- en PvP-metingen.
Alle waarden betreffen het hele proces.

| RAM | Proces | Stad FPS | 2D FPS | Stad MiB | Gevecht MiB | Chat en menu's MiB |
|---|---|---:|---:|---:|---:|---:|
| 3 GiB | tweede | 30,09 | 30,15 | 450,12 | 465,11 | 502,53 |
| 4 GiB | tweede | 30,08 | 30,15 | 447,36 | 462,38 | 499,89 |
| 4 GiB | eerste | 30,09 | 30,16 | 447,14 | 462,04 | 499,59 |
| 3 GiB | eerste | 30,08 | 30,17 | 449,88 | 465,02 | 502,44 |

In de vier gewone proeven was het langste frame tijdens het spelen
45,22 ms. Bij 3 GiB overschreed de menureeks in beide proeven de grens
van 500 MiB. Bij 4 GiB was er hooguit 0,41 MiB marge. De hoogste waarde
viel steeds in de PvP-ruimte na eerdere menu's. De kleine verschillen
tussen beide RAM-instellingen leveren geen betrouwbare rangorde op.

### Overgang naar een gevecht

De FPS-vensters beginnen na het volgende getekende beeld. Dat beeld
kan nog de wereld tonen. Het laatste tijdstip is het eerste beeld
waarop het gevecht volledig zichtbaar is. De tijden lopen vanaf de
startaanroep in milliseconden. De kolommen voor de volgende gevechten
geven de mediaan van herhalingen twee en drie.

| RAM | Proces | Volgend beeld, eerste | Volgend beeld, volgende | Volledig zichtbaar, eerste | Volledig zichtbaar, volgende |
|---|---|---:|---:|---:|---:|
| 3 GiB | tweede | 193,62 | 114,61 | 400,63 | 310,20 |
| 4 GiB | tweede | 198,82 | 110,59 | 443,07 | 300,48 |
| 4 GiB | eerste | 200,05 | 109,72 | 409,25 | 300,22 |
| 3 GiB | eerste | 182,99 | 116,31 | 388,36 | 305,27 |

Alle acht processen voltooiden de proef zonder scriptfouten. Alle acht
analyses gaven code 2. De meetgegevens zijn geldig en vragen aandacht.
Alle 24 overgangen gingen over de grens van 100 ms tot het volgende
beeld. Naast de eerder genoemde laad- en menupieken overschreed ook de
losse scènemeting vóór de speelbare stad in drie van de vier gewone
proeven 500 MiB. Geen van de testpakketten is bedoeld voor distributie.

## Duur, energie en stabiliteit

Ik heb de drie ruwe rapporten van [fase 29](android-endurance-power-2026-12-15.md)
opnieuw beoordeeld met de huidige analysesoftware. De uitkomsten zijn
identiek. De proef van 30 minuten en 9 seconden gebruikte **2 GiB** en
dezelfde host-GPU. De speler stond stil. Elke minuut bestond uit 45
seconden stad en 15 seconden gevechtsherhaling, met extra tijd voor de
overgang en het opruimen. De 30 gevechtsscènes kwamen alle vrij.

| Speelvenster | FPS eerste 5 rondes | FPS laatste 5 rondes | p95 frametijd | Langste frame |
|---|---:|---:|---:|---:|
| Stad | 30,01 | 30,00 | 33,51 ms | 43,44 ms |
| 2D-herhaling | 30,05 | 30,06 | 38,25 ms | 51,16 ms |

Van 54.068 frames in die vensters duurde er één langer dan 50 ms en geen
langer dan 100 ms. De p95 van de gevechten ligt boven de richtwaarde
van 34 ms voor een [praktijkproef](android-field-validation-2026-12-14.md).
De mediane proces-PSS was 444,64 MiB. Swap-PSS liep op tot 171,16 MiB.
De toename van 57 nodes tussen de eerste en laatste vijf terugkeren kwam
ook voor in een geïsoleerde proef met dezelfde chatberichten. De lijst
bleef vanaf 120 berichten begrensd. Er was geen aanhoudende groei van
het aantal resources of van het textuurgeheugen.

Met batterijbesparing aan schakelde de game na ongeveer 60 seconden
stilstand terug van 30 naar 15 FPS. De app gebruikte dan 44,97% en 45,77%
minder CPU-tijd per seconde dan gemiddeld in de twee vensters op 30 FPS
in dezelfde proef. Bij de gesimuleerde aanraking werd de limiet meteen
weer 30 FPS. De energiebesparing van het hele toestel en de temperatuur
op een fysieke telefoon blijven onbekend.

## Wat de optimalisaties opleverden

De cijfers hieronder zijn vergelijkingen binnen afzonderlijke proeven.
Sommige meten een onderdeel van de engine en andere meten procesgeheugen.
Ze hebben verschillende uitgangsversies en zijn niet optelbaar.

| Onderdeel | Uitkomst in de bijbehorende proef |
|---|---|
| [2D en sprites](android-memory-2026-12-13.md) | Na 96 animaties daalde de textuurteller van 410,06 naar 186,15 MiB. Een verse 2D-sessie laadde geen van de 324 geteste 3D-aanvalsafbeeldingen. |
| [Drukte](android-crowds-2026-12-13.md) | De mediane tijd voor de gemeten verwerkingsronde met 100 lopende avatars ging van 112,14 naar 28,94 ms. Voor 100 live spelers is geen stabiele FPS aangetoond. |
| [Menu's](android-menu-memory-2026-12-15.md) | Tijdens de menureeks daalde de mediane toename van proces-PSS van 94,86 naar 59,72 MiB. |
| [PvP](android-pvp-memory-2026-12-15.md) | Na twee modi bleef gemiddeld 10,14 MiB extra in gebruik, voorheen 20,62 MiB. |
| [Gevechtsstart](android-battle-transition-2026-12-15.md) | Het eerste gevecht was 26% eerder volledig zichtbaar. De wachttijd tot de eerste zichtbare inhoud bleef vrijwel gelijk. |

## Advies voor 3D

Houd 2D beschikbaar als eerste keuze. De oudere fysieke [Galaxy Tab A7-proef](../android-tab-a7-benchmark.md)
met circa 3 GB RAM en een Adreno 610 verloor in de volledige 3D-bosarena
het Vulkan-apparaat. De losse modelproef slaagde. De huidige 2D-route is
daarmee nog niet op deze tablet getest.

Op een Galaxy S25 Ultra haalde een [vaste arena op Medium](../android-quality-medium-soak.md)
in een eerdere proef 60,03 FPS over twintig minuten. [High en Ultra](../android-quality-high-soak.md)
kwamen in de laatste vijf minuten op 45,46 en 45,17 FPS. Het ging om
eerdere debugversies met stilstaande camera en bevroren animaties. Voor
krachtige toestellen is Medium daarom een logisch beginpunt voor 3D.
Bied de hogere standen als eigen keuze aan zonder een aanhoudende 60 FPS
te beloven.

## Besluit en vervolg

1. **Begin met de laadpiek.** Meet het laden van het interfacescript,
   de wereldscène en hun gedeelde afhankelijkheden afzonderlijk op ARM64.
   Kijk welke resources tijdelijk tegelijk in het geheugen staan. Herhaal
   de opstartproef bij iedere wijziging. Controleer ook de eerste opening
   van de uitgestelde menu's om verschoven werk te vinden.
2. **Meet de blokkade bij gevechtsstart.** Houd de tijd tot het volgende
   getekende beeld, de eerste zichtbare inhoud en het volledig zichtbare
   gevecht apart. De eerste grens is 100 ms. Onderzoek vooral het vullen
   van de beginsituatie en het tekenen van het eerste beeld.
3. **Onderbouw de minimale toesteleis.** Gebruik de bestaande
   [praktijkroute](android-validation.md#praktijkproef-met-vrijwilligers)
   op een fysiek 3 GB- en een 4 GB-toestel met verschillende GPU's.
   Kies dezelfde build en minimaal 30 actieve minuten, met lopen, tien
   kaartwissels, tien minuten 2D-gevechten, herhaald menugebruik en
   drie hervattingen. Registreer een koude start apart. Een lokale test
   die in de wereld begint mist die piek.

Via **Instellingen → Hulp → Lokale prestatietest** kunnen vrijwilligers
zonder extra meetapp een samenvatting maken. Vergelijk elke route met
`tools/performance/android_field_report.py --strict`. Onderzoek een crash
of herstart, minder dan 29,5 FPS, een p95 boven 34 ms, frames boven
100 ms, PSS vanaf 500 MiB en een warmtestatus vanaf 3. Beoordeel daarnaast
de bediening, leesbaarheid, downloads en het accuverloop.

De lokale proef verstuurt zelf geen gegevens. De afzonderlijke
[diagnostiek](../android-quality-performance.md) kent een eigen
spelersinstelling en een serverspecifieke schakelaar. Het beheerdashboard
telt meetvensters. Het aantal unieke spelers is daaruit niet af te leiden.
Deze beoordeling gebruikt geen productiedata. Er zijn geen spelers
benaderd en er is geen productie-instelling gewijzigd.

## Herhalen

De 83 gerichte Python-tests en vier Godot-controles slaagden. Die laatste
controleren het toesteladvies, de grafische profielen, het geheugenbeleid
en de overgang naar 2D. De uitgebreide test voor het toesteladvies
controleert ook met snelle frames de uitkomst voor 3, 4, 6 en 8 GiB.
De offline Android-proeven gaven waarschuwingen over een ongeldige UID,
ontbrekende muziek en ontbrekende aanmelding. De spelcode en de
standaardinstellingen bleven in deze fase gelijk.

Gebruik de [offline proef](android-validation.md#debug-en-release-vergelijken)
met de release-engine, `--android-world-release` en de opdracht `world`.
Start per sessie dezelfde AVD `MemoryBudget33` zonder snapshot met
`-memory 3072` of `-memory 4096`, twee kernen en de host-GPU. Controleer
`MemTotal` uit `/proc/meminfo`. Gebruik voor de ene aanroep
`--startup-memory` en voor de andere de gewone proef. Start voor beide een
nieuw proces en gebruik steeds een nieuwe uitvoermap. Analyseer elke map
met `tools/performance/android_validation.py "$map" --world --strict`.
Geef bij het vergelijken van releases de RAM-instelling, de volgorde
en de opstartmeting apart aan.
