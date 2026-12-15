# Fase 26 — Geheugen van de Android-inventaris

**Het vullen van de eerste 60 vakken kostte gemiddeld 1,32 MiB extra
procesgeheugen, tegenover 3,52 MiB voorheen.** Dat is 2,20 MiB minder
groei (62%). Bij 240 vakken had Godot 70% minder extra nodes nodig.
In een van de twee aangepaste proeven was de grens van 500 MiB al
overschreden voordat de inventaris openging.

## Wat verandert er?

In [fase 25](android-chat-memory-2026-12-15.md) viel de hoogste
menumeting steeds bij de eerste opening van de inventaris. De nieuwe
[meting](android-validation.md#inventaris) splitst die stap op in het
openen van het venster, het vullen van de lijst en het scrollen.

Android behoudt per item het vak, de invoer, de selectie en de gegevens
voor slepen. De naam, de hoeveelheid en het pictogram worden opgebouwd
voor het zichtbare deel en ongeveer één rij extra aan elke kant. Bij
scrollen kan een vak de weergave van een verdwenen item overnemen.
De game werkt dan ook de kleur van de leenaanduiding en het pictogram
voor de sleepactie bij. Een wijziging in het aantal buiten beeld komt
bij terugscrollen uit de actuele inventarisgegevens.

Dozen voor rijdieren hebben een extra regel met de bewegingsvorm. Die
blijven volledig opgebouwd zodat de rijhoogte gelijk blijft. Desktop en
browser blijven voor elk item alle onderdelen aanmaken.

## Werkwijze

De referentie is frontend `120dcf4ac` met dezelfde uitgebreide proef.
De vier proeven draaiden in de getoonde volgorde op één Android 13-emulator
met twee virtuele x86_64-kernen, 2 GiB RAM en 1280 × 720 pixels.
Godot 4.6.2 gebruikte de release-engine en Vulkan Mobile op de RTX 3070
Laptop van de host. Iedere offline proef startte in een nieuw proces met
Performance, een limiet van 30 FPS, 25 andere spelers in Cerulean en
drie gevechtsherhalingen in 2D.

De eerste reeks gebruikt 60 leenregels met een eigen leen-ID voor
hetzelfde item. Na de tweede sluiting van de Pokédex volgt een extra
proef met 240 leenregels. Deze twee proeven meten de kosten van de
interface met één gedeelde afbeelding. Een inventaris met veel verschillende
texturen of kostuums kan meer geheugen en laadtijd vragen. Elke meting
volgt na vijf getekende frames. Bij het sluiten wacht de proef ook tot
Godot de oude vakken in groepen heeft verwijderd.

## 60 vakken

Alle geheugenwaarden zijn proces-PSS in MiB. Begin is de meting na
de tweede sluiting van PvP. Venster is de verandering bij het tonen van
de lege inventaris. Boven, onder en terug meten ieder de verandering
vanaf dat lege venster. Menupiek is het absolute maximum van de 26
oorspronkelijke menumetingen. De FPS gelden voor het spelen vóór de menu's.

| Proef | Begin | Venster | Boven | Onder | Terug | Menupiek | FPS stad | FPS gevecht |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| ab1 oud | 474,53 | 0,11 | 3,66 | 3,66 | 3,66 | 478,29 | 30,09 | 30,17 |
| ab2 nieuw | 494,55 | -0,58 | 1,32 | 1,46 | 1,32 | 495,28 | 30,11 | 30,13 |
| ab3 nieuw | 502,03 | -0,33 | 1,32 | 1,47 | 1,47 | 503,28 | 30,10 | 30,15 |
| ab4 oud | 498,65 | 0,19 | 3,38 | 3,38 | 3,38 | 502,21 | 30,09 | 30,17 |

## 240 vakken

Begin is de PSS na de menureeks. De overige kolommen geven steeds het
verschil met dat begin in MiB. Sluiten omvat het opruimen van de vakken.

| Proef | Begin | Boven | Onder | Sluiten |
|---|---:|---:|---:|---:|
| ab1 oud | 475,62 | 16,72 | 16,73 | 14,31 |
| ab2 nieuw | 494,89 | -0,72 | -0,36 | -2,03 |
| ab3 nieuw | 503,29 | -0,05 | 0,34 | -1,74 |
| ab4 oud | 501,48 | 16,74 | 16,74 | 15,92 |

Het aantal extra Godot-nodes daalde bij 60 vakken van 597 naar 357 en
bij 240 vakken van 2.400 naar 720. Boven- en onderaan de lijst waren
in de aangepaste versie 30 pictogrammen opgebouwd. Halverwege kan dat
aantal hoger liggen door de extra rijen aan beide kanten. Na sluiting
van de grote inventaris waren de 240 vakken weg en was het aantal nodes
weer gelijk aan de beginmeting.

De PSS van het hele proces kan tijdens het openen dalen als Android
eerder gereserveerd geheugen terugkrijgt. Dat verklaart waarom uit de
negatieve waarden bij 240 vakken geen exacte besparing per vak volgt.
In een aanvullende lokale Godot-proef zonder beeldweergave groeide
het statisch geheugen bij 60 vakken van het lege venster naar de
gevulde lijst met 5,63 MiB vóór en 3,29 MiB na de wijziging. Voor
240 vakken ging het van 22,98 naar 6,21 MiB. Die teller verschilt
van Android-PSS en mag daar niet bij worden opgeteld.

## Controles en grenzen

78 Python-tests en tien gerichte Godot-controles slaagden. De proef
`bag_grid_reuse_check.gd` met `-- --android-window` controleert onder meer
een wijziging buiten beeld, hergebruik tussen geleende en eigen items,
slepen, selectie, zoeken en sluiten tijdens het opbouwen. Een extra lokale
proef doorliep alle 240 vakken vier keer. De zichtbare vakken hadden
telkens het juiste leen-ID, een pictogram en een aantalaanduiding.
Bij afsluiten meldden de losse tests voor inventarisindeling, skins en
itemgebruik achtergebleven ObjectDB-instanties. Diezelfde meldingen
traden ook op met de oorspronkelijke code.

Alle vier de Android-proeven leverden een rapport zonder scriptfouten.
De strenge analyse gaf vier keer code 2 voor de gevechtsovergang
van minstens 100 ms. Bij ab3 en ab4 overschreed ook de menureeks de
grens van 500 MiB. De hoogste waarde in de extra inventarismetingen
was in ab2 495,43 MiB en in ab3 503,62 MiB. De beginstanden verschillen
sterk. Daarom vergelijken we per proef de groei ten opzichte van het
eigen beginpunt, met twee proeven per versie en onafgeronde waarden.

In beide aangepaste proeven draaiden de stad en de gevechten rond
30 FPS zonder frames boven 50 ms tijdens de speelvensters. Dit zegt
niets over de snelheid van een veegbeweging op een fysieke telefoon.
De offline proef omvat geen lange sessie en gebruikt geen account of
netwerk. De Android-logboeken bevatten waarschuwingen over een ongeldige
UID, ontbrekende muziek en ontbrekende aanmelding.

Bij ab3 was de PSS na de PC 480,96 MiB en na de tweede sluiting van
PvP al 502,03 MiB. Bij ab2 steeg de PSS in diezelfde stap van 473,26
naar 494,55 MiB. De inventaris alleen kan het budget van 500 MiB dus
niet garanderen. Een volgende meting kan onderscheid maken tussen het
laden van de PvP-code, het venster en de verschillende tabbladen.
