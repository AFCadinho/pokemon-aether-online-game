# Fase 22 — Debug en release op Android

**Gebruik de release-engine voor de korte geheugenproef.** De
releaseversie gebruikte bij de 2D-gevechten mediaan 71,49 MiB minder
dan debug. Na de reeks menu's zat het proces in beide gewone
releaseproeven nog boven 500 MiB. Ook de opstartpiek blijft een risico.
Dit verschil komt van de geteste versies van de engine. In deze fase
zijn alleen de meetmiddelen veranderd.

## Opzet

De basis is frontend `f8bbd9911` uit [fase 21](android-memory-breakdown-2026-12-15.md).
De [herhaalbare proef](android-validation.md#debug-en-release-vergelijken)
gebruikt de debug- en release-engine van Godot 4.6.2. De gedeelde
testcode, assets, kaart, profiel en frameratelimiet zijn gelijk.
De lokale APK's zijn voor x86_64 gebouwd en met dezelfde testsleutel
getekend. De releaseproef gebruikt een eigen pakket zonder debugtoegang.
Beide pakketten missen internettoegang. Ze dienen uitsluitend voor
lokale validatie. De APK's zijn geen distributiebestanden.

De Android 13-emulator heeft 2 GiB RAM, twee virtuele kernen en een
resolutie van 1280 × 720. Vulkan Mobile gebruikt de RTX 3070 Laptop van
de host. De emulator draait met de bestaande instelling om frame pacing
uit te schakelen. De game gebruikt Performance, 2D en een limiet van
30 FPS. Elke proef start in een nieuw proces, laadt Cerulean City met
25 gesimuleerde spelers en doorloopt drie gevechtsherhalingen en een
reeks menu's. De eerste PvP-keuze is Tournaments.

Acht proeven bemonsteren het opstarten via ADB. Vier aparte proeven
meten het spelen zonder deze extra belasting. De volgorde in de eerste
emulatorsessie was `mem1–4` en daarna `time1–4`. De tweede sessie begon
na een herstart zonder snapshot met de andere template en bevat
`mem5–8`. De labels staan ook in de lokale uitvoermappen.

Een voorafgaande releaseproef leverde een onvolledig rapport op.
Godot kapte lange regels in het Android-log af. De controle wees het
rapport af. Sindsdien verstuurt de offline proef per regel maximaal
800 tekens aan gecodeerde gegevens. De runner controleert de delen,
de uitslag en de actieve template. De onvolledige proef telt nergens
mee.

## Opstartpiek

Elke rij geeft de hoogste bemonsterde proces-PSS in MiB en twee
gelijktijdige waarden uit dezelfde Android-meting. Native Heap omvat ook
enginegeheugen. Tel de kolommen niet bij elkaar op. De stap is het
laatste signaal vóór de aanvraag van de meting en is bij benadering.

| Proef | Template | Stap | Proces | Native Heap | Swap-PSS |
|---|---|---|---:|---:|---:|
| mem1 | Release | Interfacescript | 711,85 | 657,21 | 0,53 |
| mem2 | Debug | Interfacescript | 611,40 | 518,75 | 0,08 |
| mem3 | Debug | Interfacescript | 608,75 | 516,95 | 0,09 |
| mem4 | Release | Wereldscène | 548,56 | 486,77 | 0,18 |
| mem5 | Debug | Interfacescript | 606,18 | 520,04 | 0,07 |
| mem6 | Release | Wereldscène | 557,18 | 490,07 | 0,15 |
| mem7 | Release | Wereldscène | 559,88 | 496,39 | 0,16 |
| mem8 | Debug | Interfacescript | 604,78 | 513,11 | 0,08 |

De mediane piek was circa 607 MiB in debug en 559 MiB in release.
De hoogste gemeten releasepiek was 712 MiB. Alleen tijdens de eerste
releaseproef zagen we die uitschieter. De host had toen ook de meeste
geheugendruk (maximaal 2,54% Linux `full avg10` tijdens het opstarten).
De oorzaak is niet vastgesteld. De herstart met debug als eerste
gaf geen vergelijkbare uitschieter. ADB neemt steekproeven en kan korte
pieken missen. Zelfs de laagste gemeten releasepiek lag boven 500 MiB.

## Spelen zonder extra ADB-metingen

De geheugenwaarden zijn proces-PSS in MiB. Stad is één momentopname na
het plaatsen van de spelers. Gevecht is de hoogste van drie metingen,
telkens na vijf seconden 2D-herhaling. PvP is het hele proces na de
eerste weergave van de PvP-ruimte. Eerder in dezelfde proef zijn onder
andere de instellingen, de regiokaart en de PC geopend. Het verschil
met Stad is dus geen maat voor het geheugen van één venster.

| Proef | Template | Stad | Gevecht | PvP | FPS stad | FPS 2D |
|---|---|---:|---:|---:|---:|---:|
| time1 | Debug | 499,75 | 520,75 | 585,02 | 30,11 | 30,12 |
| time2 | Release | 427,98 | 447,83 | 509,68 | 30,10 | 30,12 |
| time3 | Release | 490,78 | 449,10 | 508,81 | 30,10 | 30,11 |
| time4 | Debug | 497,82 | 519,17 | 584,76 | 30,11 | 30,16 |

De twee releaseproeven bleven in de stad en tijdens de gemeten gevechten
onder 500 MiB. In de stad varieerde de uitkomst met bijna 63 MiB.
De mediaan van de hoogste gevechtsmetingen lag 71,49 MiB lager dan in
debug. Bij PvP bedroeg het verschil 75,65 MiB. De resterende overschrijding
bij PvP was circa 9 MiB. Zo'n kleine marge is geen garantie voor langere
speelsessies.

## Wachttijden

Medianen in milliseconden, alleen uit `time1–4`. De wereldtijd loopt
vanaf de aanvraag van de wereldscène tot het eerste getekende frame.
De gevechtstijd omvat de opbouw en het eerste getekende frame. Voor de
volgende gevechten nemen we per proef de mediaan van gevecht twee en
drie. PvP begint bij de keuze in het al zichtbare menu.

| Moment | Debug | Release |
|---|---:|---:|
| Wereld laden | 6.122 | 5.649 |
| Eerste 2D-herhaling | 333 | 359 |
| Volgende 2D-herhalingen | 141 | 139 |
| PvP-ruimte tonen | 134 | 118 |

In de gewone meetvensters voor stad en gevechten was er geen frame
boven 100 ms. Overgangen vallen buiten die vensters. De eerste
gevechtsovergang kostte in de releaseproeven 355 en 363 ms. Daarvan
ging 206 en 210 ms naar het toevoegen van de gevechtsscène aan de
scèneboom, inclusief de eerste indeling. In debug was dat 178 en
188 ms. Met twee proeven per variant is de oorzaak van het verschil
niet vast te stellen. Die stap is een concreet vervolgonderzoek waard.

## Advies voor volgende metingen

Gebruik de lokale release-engine als hoofdmeting voor procesgeheugen
en wachttijden van de korte stadsproef. Gebruik debug daarnaast voor
de interne geheugentellers van Godot en de schermafbeeldingen. In
release waren de twee tellers voor statische allocaties overal nul.
De analyse rapporteert daarvoor `null`. Er is geen vaste correctie
waarmee een debugmeting kan worden omgerekend naar een releasemeting.

Voor de volgende optimalisatie zou ik de eerste aanroep van
`_attach_battle_ui` verder uitsplitsen. Controleer daarnaast na elke
afzonderlijke menuopening hoeveel geheugen na sluiten overblijft.
De huidige PvP-meting omvat alle eerder geopende menu's.

## Validatie en grenzen

De gerichte controles omvatten 74 Python-tests en twaalf voltooide
Android-proeven. De strenge analyse gaf code 2. Het proces overschreed
de geheugendoelstelling en de wachttijden voor de eerste weergave van
gevechten en PvP waren langer dan 100 ms. In de offline logs staan
waarschuwingen over een ongeldige UID, ontbrekende muziek en ontbrekende
aanmelding. De test werkt zonder netwerk, account of productiediensten.

Deze vergelijking meet het verschil tussen twee Godot-templates in
dezelfde testomgeving. De host-GPU, de x86_64-architectuur en de korte
offline sessies beperken de toepasbaarheid op een goedkope ARM-telefoon.
Een fysieke telefoon, een online sessie, een nieuwe duurtest van 30
minuten en een versie voor publicatie vielen buiten deze fase. De spelcode
is ongewijzigd.
