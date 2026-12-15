# Fase 27 — Geheugen van de Android-PvP-ruimte

**Na Tournaments en Custom / Casual hield de app gemiddeld 10,14 MiB extra
procesgeheugen vast, tegenover 20,62 MiB voorheen.** Dat scheelt 10,48 MiB
(51%). De eerste weergave van Tournaments duurde gemiddeld 40,70 ms in
plaats van 121,32 ms. De aanroep voor de eerste opening van Custom ging
van 0,52 naar 26,65 ms. De gemiddelden zijn berekend met de onafgeronde
meetwaarden van twee proeven per versie.

## Aanpak

In [fase 26](android-bag-memory-2026-12-15.md) hield de app na twee bezoeken
aan de PvP-ruimte ongeveer 21 MiB extra procesgeheugen vast. Een lokale proef
met Godot zonder beeldweergave liet zien dat de voorbereiding van het script
ongeveer 0,9 MiB statisch geheugen vroeg. Na het openen van Tournaments
was dat al 12,1 MiB. De game had toen ook de bediening van Ranked,
Custom / Casual en AI Sparring opgebouwd.

Op Android maakt de game nu bij de eerste keuze het venster met vier
tabbladen en alleen de inhoud van de gekozen modus. Een volgende modus
vult haar eigen tabblad bij het eerste gebruik. De invoer blijft staan als
de speler terugkomt. De voorbereiding van het script en de wachtrij blijven
onafhankelijk van de opbouw van het venster. Op desktop en in de browser
worden alle vier de modi nog steeds bij de start opgebouwd.

De tegenstanderkeuze en de invoer voor een AI-team horen nu rechtstreeks
bij AI Sparring. Daardoor kan die modus als eerste openen. Ranked kan
een match starten zonder eerst het formulier voor een kamercode te openen.
De game maakt de onderliggende tabbladen buiten de actieve interface aan
zodat het vullen van de lijst met livegevechten pas bij een keuze begint.

## Werkwijze

De referentie is frontend `4be276036` met dezelfde uitgebreide proef.
We gebruikten de offline APK met de release-engine van Godot 4.6.2 op
een Android 13-emulator met twee virtuele x86_64-kernen, 2 GiB RAM en
1280 × 720 pixels. Vulkan Mobile gebruikt de RTX 3070 Laptop van de host.
Elke proef startte in een nieuw proces met Performance, 30 FPS, 25 andere
spelers in Cerulean en drie gevechtsherhalingen in 2D.

De [PvP-proef](android-validation.md#pvp) opent eerst Tournaments en daarna
Custom / Casual. De extra controle voor Ranked en AI Sparring volgt na de
andere menu's. Deze controle bouwt de lokale bediening in het verborgen
venster. Ze start geen wachtrij en haalt geen catalogus op. De eerste
zichtbare weergave van die twee modi is dus niet gemeten. De controle van
de beloningen en de AI-infokaart volgt na de geheugenmetingen.

## Geheugen na twee modi

De tabel toont proces-PSS in MiB. Begin is de meting na de tweede sluiting
van de PC. De vier volgende kolommen zijn telkens verschillen met dat begin.
Menupiek is het absolute maximum van de 26 oorspronkelijke menumetingen.

| Proef | Begin | Voorbereid | Tournaments | Custom | Gesloten | Menupiek |
|---|---:|---:|---:|---:|---:|---:|
| ab1 oud | 460,44 | 9,21 | 19,54 | 19,90 | 19,90 | 481,67 |
| ab2 nieuw | 469,36 | 8,95 | 9,04 | 10,26 | 10,27 | 481,05 |
| ab3 nieuw | 485,08 | 9,05 | 8,86 | 10,00 | 10,00 | 497,04 |
| ab4 oud | 475,95 | 8,75 | 20,60 | 21,34 | 21,34 | 498,28 |

## Alle modi en laadtijden

De eerste drie kolommen geven de cumulatieve verandering in MiB sinds
het begin van de extra proef, achtereenvolgens na Ranked, AI Sparring
en opnieuw selecteren van alle vier modi. De twee tijdmetingen komen
uit de eerdere menureeks. De eerste loopt van de keuze voor Tournaments
tot het eerste getekende frame. De tweede meet de aanroep voor Custom
zonder het wachten op een frame. De FPS zijn gemeten vóór de menu's.

| Proef | Ranked | AI | Herhaling | Tournaments (ms) | Custom (ms) | FPS stad | FPS gevecht |
|---|---:|---:|---:|---:|---:|---:|---:|
| ab1 oud | 0,00 | 0,00 | -0,15 | 110,57 | 0,38 | 30,09 | 29,92 |
| ab2 nieuw | 0,88 | 4,12 | 4,12 | 48,81 | 32,19 | 30,14 | 29,73 |
| ab3 nieuw | 0,96 | 4,42 | 4,41 | 32,59 | 21,11 | 30,11 | 30,16 |
| ab4 oud | -0,10 | -0,12 | -0,11 | 132,08 | 0,66 | 30,13 | 30,01 |

Bij de eerste keuze daalde het aantal extra Godot-nodes van 752 naar 41.
Na de tweede sluiting waren het er 143. Ranked en AI Sparring voegden
in de extra proef samen nog 609 nodes toe. Na opnieuw wisselen bleef
dat aantal gelijk. Wie alle modi bezoekt, komt daarmee weer op 752 uit.

De winst bij Tournaments gaat samen met extra werk bij de eerste keuze
voor Custom. In de referentie stond dat formulier al klaar. Daarom geeft
de tijd in de kolom Custom geen zuivere vergelijking van het heropenen
van een eerder bezocht formulier. Bij een volgend bezoek worden bestaande
formulieren hergebruikt.

De PSS omvat de hele app. De voorbereiding omvat zowel het keuzemenu als
het laden van het script op de achtergrond. De toename in die stap kan
ook eerder gereserveerd geheugen omvatten. De Godot-teller uit de lokale
proef en de PSS op Android meten verschillende dingen. We tellen ze niet
bij elkaar op. De eerste en de extra reeks hebben elk hun eigen beginpunt.

## Controles en grenzen

79 Python-tests en twaalf gerichte Godot-controles slaagden.
`startup_lazy_popups_check.gd` met `-- --pvp-sections` controleert de
vier mogelijke eerste keuzes, wisselen van taal, behoud van de kamercode,
de livegevechten en een gesimuleerde start van een Ranked-match zonder
Custom. De tests voor wachtrijherstel, wachtrijgedrag, teamvalidatie,
toeschouwers en banlijsten meldden bij afsluiten achtergebleven
ObjectDB-instanties. Diezelfde vijf waarschuwingen traden op met de
oorspronkelijke interface.

Vier Android-rapporten waren volledig en bevatten geen scriptfouten.
De strenge analyse gaf bij alle vier code 2 voor gevechtsovergangen
van minstens 100 ms. Beide referenties bereikten ook 100 ms bij het
openen van Tournaments. Geen van de vier proeven bereikte de grens
van 500 MiB op de gemeten punten. De hoogste PvP-meting in de twee
aangepaste proeven was 497,92 MiB.

In de gevechtsvensters registreerde ab2 negen frames boven 50 ms en
ab3 geen. De referenties hadden respectievelijk vijf en twee van zulke
frames. Er waren in deze vensters geen frames boven 100 ms.

De offline proef gebruikt geen spelersaccount, server of fysieke
ARM-telefoon. De logboeken bevatten waarschuwingen over een ongeldige UID,
ontbrekende muziek en ontbrekende aanmelding. De speelvensters in de stad
en tijdens 2D-gevechten gaan vooraf aan PvP. Daaruit kunnen we dus geen
FPS-winst door deze wijziging afleiden.
