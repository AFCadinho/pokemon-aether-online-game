# Fase 21 — Android-geheugen en de eerste opening van PvP

De speler wacht korter na de keuze voor een PvP-modus. Het tekenen van de
ruimte duurt nog steeds langer dan 100 ms. De geheugendoelstelling van
minder dan 500 MiB proces-PSS blijft open.

## Wat er verandert

In [fase 20](android-world-peak-2026-12-14.md) werd de code voor de
PvP-ruimte losgekoppeld van het opstarten. In een verkennende meting
kostte het ophalen van dat script 92,4 ms, de opbouw 105,9 ms en de hele
opening tot en met het eerste getekende frame 241,4 ms.

Android vraagt het script nu op een achtergrondthread aan zodra het
keuzemenu verschijnt. De bediening ontstaat pas bij een keuze. De
interface voegt de indeling in één keer aan het venster toe. Dit laatste
geldt ook op desktop en in de browser. Bij direct openen zonder menu
blijft synchroon laden mogelijk. Bij een zeer snelle keuze of als de
wereld meteen sluit kan Godot nog moeten wachten op het laden.
Herhaald openen van het menu start geen extra verzoek. Bij het verlaten
van de wereld wordt een openstaand verzoek afgehandeld.

## Vergelijking

Basis is frontend `ddae7f16b`. Beide debug-APK's gebruiken dezelfde
[offline proef](android-validation.md) met `--startup-memory world`,
een nieuw proces per ronde en dezelfde Android 13-emulator. Godot 4.6.2
draait met twee virtuele x86_64-kernen, 2 GiB RAM, 1280 × 720, Vulkan
Mobile en de RTX 3070 Laptop van de host. Het profiel is Performance,
2D met een limiet van 30 FPS. De proef doorloopt Cerulean City met
25 gesimuleerde spelers, drie gevechtsherhalingen en de menu's.

### Tijd in milliseconden

Het menu en de ruimte zijn gemeten tot het eerste getekende frame.
Tijdens het kiezen meten we het langste frame over circa 250 ms.
De kolom Script geeft alleen de resterende wachttijd na de keuze.
De ruimte omvat ook opbouw, vertaling, tonen en tekenen. De laatste
kolom betreft de aanroep voor heropening zonder op tekenen te wachten.

| Proef | Menu | Langste keuzeframe | Script | Opbouw | Ruimte | Heropening |
|---|---:|---:|---:|---:|---:|---:|
| 1 · Referentie | 42,45 | 38,24 | 69,61 | 101,36 | 226,17 | 0,41 |
| 2 · Nieuw | 44,55 | 36,44 | 0,04 | 99,10 | 145,01 | 0,33 |
| 3 · Nieuw | 39,89 | 39,44 | 0,03 | 96,47 | 141,79 | 0,30 |
| 4 · Referentie | 41,25 | 34,78 | 63,81 | 98,54 | 208,84 | 0,30 |

De gemiddelde tijd vanaf de keuze daalde in deze vier proeven van
217,5 naar 143,4 ms (34%). De wachttijd voor het script verdween
vrijwel geheel. De bediening opbouwen nam nog 96–99 ms in beslag.
De proef meet het openen van Tournaments en daarna Custom / Casual
zonder serververkeer. Bij een kortere keuzeperiode kan de winst kleiner zijn.

### Geheugen in MiB

De categorieën komen uit de PSS-kolom van Androids App Summary op het
tijdstip van de hoogste ADB-steekproef. Overig omvat Stack, Graphics,
Private Other en System. De laatste kolom is een afzonderlijke
momentopname in de app na het tekenen van de PvP-ruimte.

| Proef | Piek opstart | Native Heap | Code | Java Heap | Overig | PvP |
|---|---:|---:|---:|---:|---:|---:|
| 1 · Referentie | 676,75 | 579,57 | 68,66 | 9,04 | 19,48 | 551,82 |
| 2 · Nieuw | 613,56 | 513,56 | 71,59 | 9,03 | 19,38 | 581,88 |
| 3 · Nieuw | 619,04 | 513,45 | 75,31 | 8,99 | 21,29 | 593,42 |
| 4 · Referentie | 603,32 | 521,02 | 56,60 | 8,71 | 16,99 | 584,85 |

Native Heap vertegenwoordigt 83–86% van de opstartpiek. Deze categorie
omvat ook enginegeheugen. Het verschil met de Godot-teller is geen
afzonderlijke geheugenpost. Graphics was hier nul, waardoor deze
emulator geen bruikbare uitsplitsing van GPU-geheugen geeft. De
swap-PSS bij de piek bedroeg 0,08–0,10 MiB. Tijdens het opstarten was
de hoogste Linux-geheugendruk op de host 0,51% (`full avg10`).

In drie proeven viel de hoogste steekproef bij het interfacescript,
in de vierde bij de interfacescène. De stap is bij benadering en ADB
kan kortdurende pieken missen. Godot zelf rapporteerde bij het laden
van het script 355,68 MiB in de referentie en 355,72 MiB in de nieuwe
versie. Het keuzemenu wordt pas veel later geopend. Er is geen
aangetoonde geheugenbesparing bij het opstarten of in de PvP-ruimte.
De volgende geheugenproef kan zich richten op de tijdelijke native
allocaties tijdens de scriptlading.

## Controles en beperkingen

De vier korte runs haalden 30,09–30,11 FPS in de stad en 30,13–30,15 FPS
in de 2D-herhalingen. In die meetvensters was geen frame langer dan
100 ms. De strenge analyse gaf vier keer code 2 wegens het opstartgeheugen,
de proces-PSS in de app, de tijd tot het eerste gevechtsframe en de
eerste opening van PvP. De mediaan tot het eerste gevechtsframe lag
per proef tussen 149,5 en 156,4 ms.

De losse desktopvergelijking telde in beide PvP-vensters 871 nodes.
De twee afwijkende teksten hoorden bij de verborgen lijst van live
gevechten. De nieuwe opbouw startte daar geen voortijdig laadverzoek.
Een test met een lokaal resultaat controleert dat de lijst ververst
zodra Battles wordt geselecteerd. In de Android-momentopname bij PvP
waren er in de hele game 6.461 in plaats van 6.463 nodes. Beide versies
hadden twee losstaande nodes, 1.158 resources en 86,59 MiB aan texturen.

Alle 70 gerichte Python-tests en tien Godot-controles slaagden. Enkele
desktoptests meldden ObjectDB-waarschuwingen bij afsluiten en ongeldige
UID's met terugval op bestandspaden. De offline APK meldde ook ontbrekende
muziek en ontbrekende aanmelding. Een echte telefoon, online PvP, de
browser en een duurtest van 30 minuten vielen buiten deze fase.
