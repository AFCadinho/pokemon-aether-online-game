# Fase 24 — Geheugen van de Android-menu's

**Tijdens de menureeks groeide het procesgeheugen mediaan met 59,72 MiB
tegenover 94,86 MiB voorheen.** Dat is 35,14 MiB minder groei (37%).
Na de laatste sluiting bleven alle drie de aangepaste proeven onder
500 MiB. Bij het heropenen van PvP haalde één proef nog 509,86 MiB.

## Werkwijze

De [proef van fase 23](android-battle-text-2026-12-15.md) mat PvP na de chat,
instellingen, regiokaart en het aanmaken van het PC-venster. Die waarde
omvatte alle eerder geopende onderdelen. Voor deze vergelijking draaide
frontend `16c4ed174` eerst met de nieuwe meetpunten (`ref`) en daarna met
de optimalisaties (`trim`). In een derde emulatorsessie kwam de aangepaste
versie als eerste. De tabel volgt de uitvoeringsvolgorde.

We gebruikten de lokale offline test-APK met de release-engine van Godot
4.6.2 op Android 13, twee virtuele x86_64-kernen, 2 GiB RAM en 1280 × 720
pixels. Vulkan Mobile gebruikt de RTX 3070 Laptop van de host. Iedere proef
start in een nieuw proces met Performance, 2D en een limiet van 30 FPS.
De stad, 25 gesimuleerde spelers en drie gevechtsherhalingen zijn gelijk
aan de vorige proef.

De [menureeks](android-validation.md#geheugen-per-menu) begint na de
overgangspijlen. Na 120 chatregels doorloopt de proef zes menu's, elk
twee keer. De echte bedieningselementen van PC, inventaris en Pokédex
krijgen lokale gegevens. De proef gebruikt twee soorten voor 30 PC-vakken
en 80 Pokédex-rijen, en 60 afzonderlijke leenregels van hetzelfde item.
Zo meten we onder meer de lijstopbouw. Een volle verzameling met veel
verschillende afbeeldingen, detailpagina's en serverreacties kan meer
geheugen vragen.

## Metingen

Begin, einde, groei en hoogste meting betreffen proces-PSS in MiB tijdens
de menureeks. De PvP-kolom meet de tijd vanaf de eerste keuze tot het
eerste getekende frame in milliseconden. De FPS gelden voor het spelen
vóór de menu's. De wachttijd bij het herladen van de regiokaart is niet
apart gemeten.

| Proef | Begin | Einde | Groei | Hoogste | PvP (ms) | FPS stad | FPS gevecht |
|---|---:|---:|---:|---:|---:|---:|---:|
| ref1 | 418,44 | 513,29 | 94,86 | 513,29 | 128,25 | 30,10 | 30,17 |
| ref2 | 438,06 | 529,04 | 90,98 | 529,04 | 117,30 | 30,10 | 30,15 |
| trim1 | 423,44 | 483,16 | 59,72 | 491,11 | 99,92 | 30,09 | 30,16 |
| trim2 | 442,80 | 494,72 | 51,92 | 509,86 | 103,05 | 30,09 | 30,17 |
| trim3 | 416,55 | 478,12 | 61,58 | 483,03 | 105,21 | 30,12 | 30,14 |
| ref3 | 437,84 | 533,07 | 95,23 | 533,07 | 127,05 | 30,09 | 30,12 |

De mediane eindstand daalde van 529,04 naar 483,16 MiB. De beginstanden
verschilden, dus de groei per proef is de beste vergelijking. De mediane
duur van de eerste PvP-weergave ging van 127 naar 103 ms. Geen van de
aangepaste proeven had een frame boven 50 ms tijdens de gemeten vensters
in de stad of het gevecht. Die vensters sluiten de overgangen uit.

### Welke onderdelen blijven staan?

Het verschil in proces-PSS per stap is gemeten vanaf de vorige sluiting
tot en met de tweede sluiting van het huidige menu. De chat wordt gevuld
en blijft zichtbaar. De tabel toont per stap de mediaan van drie proeven.
De medianen van losse stappen tellen niet noodzakelijk op tot het totaal.

| Stap | Verschil vóór (MiB) | Extra nodes vóór | Verschil na (MiB) | Extra nodes na |
|---|---:|---:|---:|---:|
| Chat | 21,66 | 486 | 21,79 | 486 |
| Instellingen | 6,50 | 427 | 6,26 | 427 |
| Regiokaart | 11,24 | 172 | 10,23 | 172 |
| PC | 12,04 | 539 | 7,42 | 209 |
| PvP | 23,48 | 984 | 21,21 | 752 |
| Inventaris | 6,08 | 597 | -11,98 | -3 |
| Pokédex | 13,73 | 915 | 4,50 | 88 |
| Totaal | 94,86 | 4120 | 59,72 | 2131 |

De PC en Pokédex ruimen alleen de oude rijen op, in groepen van maximaal
16 per frame per lijst. Een nieuwe zoekopdracht en snel heropenen mogen
geen nieuwe rijen kwijtraken. Bij sluiten van de Pokédex vervallen ook
openstaande zoekopdrachten en de lokale lijsticonen. De inventaris gebruikt
de bestaande stapsgewijze vrijgave. De itemgegevens voor de snelbalk blijven
bewaard. De drie extra onderdelen die bij de inventaris verdwijnen horen
bij de oorspronkelijke lege weergave.

De regiokaart laadt bij heropenen haar achtergrond opnieuw. De textuurteller
daalde bij sluiting met 6,4 MiB. Dit is geen bedrag dat we bij de PSS-winst
mogen optellen. Het tabblad met beloningen en de AI-infokaart worden nu
pas bij gebruik opgebouwd. De test controleert na de laatste meting dat ze
dan beschikbaar zijn en bij herhaling worden hergebruikt.

De negatieve stap bij de inventaris laat zien dat het proces tijdens die
stap ook eerder gereserveerd geheugen kan teruggeven. De meting omvat
de totale app. Ze zegt niet welk menu die ruimte oorspronkelijk gebruikte.

## Controles en grenzen

76 Python-tests slaagden, waaronder de controle op volgorde en volledigheid
van de 26 menumetingen. De lokale Godot-controles voor de Android-interface,
inventaris, PC, Pokédex en PvP-vertalingen slaagden. Bij het afsluiten van
de drie losse indelingstests voor inventaris, PC en Pokédex meldde Godot
achtergebleven ObjectDB-instanties. Een aparte lokale proef met 200 rijen controleerde
dat zowel de PC als de Pokédex bij snel heropenen de nieuwe rij behielden.
De kaarttest gaf vier fouten voor de
locatiepunten van Pokémon Mansion. Dezelfde vier fouten traden op met
de oorspronkelijke code van het kaartvenster. De kaartgegevens zijn
ongewijzigd.

De zes Android-rapporten waren volledig en bevatten geen scriptfouten.
De strenge analyse gaf steeds code 2 voor de gevechtsovergang. De eerste
PvP-weergave duurde in vijf van de zes proeven minimaal 100 ms en in
vier proeven bereikte de menureeks minstens 500 MiB.

De offline emulatorproef heeft geen account of netwerktoegang. Ze meet
geen opstartpiek, lange sessie of fysieke ARM-telefoon. De log bevat
waarschuwingen over een ongeldige UID, ontbrekende muziek en ontbrekende
aanmelding. De eerstvolgende concrete vraag is hoeveel geheugen de chat
nodig heeft bij een mix van spelersberichten, systeemregels en gedeelde
gegevens. De huidige proef vult de chat vooral met systeemregels.
