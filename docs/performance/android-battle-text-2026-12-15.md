# Fase 23 — Eerste 2D-gevecht op Android

**De tijd tot het volgende getekende frame daalde van 362 naar 227 ms**
bij de eerste 2D-herhaling. Dat scheelt 136 ms (37%) op de testemulator.
De twee volgende gevechten veranderden weinig. Ook met de kortere
wachttijd blijft de eerste overgang boven de grens van 100 ms.

## Opzet

De [vorige meting](android-templates-2026-12-15.md) wees naar de eerste
aanroep van `_attach_battle_ui`. Een aparte diagnose met extra tijdstempels
liet zien waar de tijd naartoe ging. Van 201,2 ms voor het koppelen
ging 162,4 ms naar de eerste maatvoering. Daarvan zat 161,3 ms in de
tekstverwerking. De chat kostte 1,4 ms. Deze diagnose telt niet mee in
de vergelijking.

Beide versies gebruiken frontend `5d3b7712c` met dezelfde
[meetinstrumenten](android-validation.md) voor de deelstappen.
Alleen de tweede versie bereidt het gedeelde Android-lettertype en
veelgebruikte tekens voor. Dat begint na het laden van de wereld, bij
2D met de schermvullende indeling. Het lettertype krijgt een eigen frame.
Daarna bereidt de game per getekend frame hoogstens één teken voor.
Een gevecht kan meteen beginnen. Ontbrekende tekens en de Chinese
terugvaloptie blijven op aanvraag beschikbaar. Bij een geheugenwaarschuwing
geeft de game het gedeelde lettertype vrij en stopt de lopende voorbereiding.

We gebruikten de lokale offline test-APK met de release-engine van Godot
4.6.2 op een Android 13-emulator met 2 GiB RAM, twee virtuele x86_64-kernen
en 1280 × 720 pixels. Vulkan Mobile gebruikt de RTX 3070 Laptop van de
host. De APK heeft geen internettoegang en is met de testsleutel getekend.
Elke proef startte een nieuw proces met Performance, 2D en een limiet
van 30 FPS. De korte wereldproef wisselt Cerulean City met 25 gesimuleerde
spelers af met drie gevechtsherhalingen en opent daarna enkele menu's.

## Eerste overgang

Tijden in milliseconden. De maatvoering valt binnen het koppelen, dat
zelf onderdeel is van de tijd tot het volgende getekende frame (`drawMs`).
Dit frame kan nog de overgang tonen. De laatste kolom bevat de mediaan
van `drawMs` bij gevecht twee en drie.

| Proef | Versie | Maatvoering | Koppelen | Eerste frame | Volgende gevechten |
|---|---|---:|---:|---:|---:|
| ab1 | Referentie | 164,26 | 211,81 | 367,96 | 150,60 |
| ab2 | Voorbereid | 62,78 | 94,68 | 232,45 | 137,56 |
| ab3 | Voorbereid | 25,75 | 58,44 | 220,63 | 139,10 |
| ab4 | Referentie | 143,23 | 181,84 | 356,26 | 129,05 |
| Mediaan | Referentie | 153,75 | 196,82 | 362,11 | 139,82 |
| Mediaan | Voorbereid | 44,26 | 76,56 | 226,54 | 138,33 |

De twee metingen per versie laten spreiding zien, vooral bij de eerste
maatvoering. De winst zat grotendeels in die stap. In de aangepaste versie
kostte de verdere initialisatie (`setup`) 59 en 83 ms. Tussen terugkeer uit
de startfunctie en het getekende frame verstreek nog 58 en 57 ms.

## Spelen en geheugen

De langste frames (ms) en de FPS gelden alleen voor de drie meetvensters
van vijf seconden per spelonderdeel. De overgang zit daarbuiten. De laatste
drie kolommen tonen proces-PSS in MiB, respectievelijk in de stad, de hoogste
van drie gevechtsmetingen en de hoogste van alle losse meetpunten.

| Proef | FPS stad | Max. stad | FPS gevecht | Max. gevecht | Stad | Gevechten | Hoogste PSS |
|---|---:|---:|---:|---:|---:|---:|---:|
| ab1 | 30,09 | 34,06 | 30,12 | 46,19 | 425,47 | 443,41 | 515,47 |
| ab2 | 30,10 | 34,53 | 30,14 | 44,42 | 427,66 | 448,97 | 505,66 |
| ab3 | 30,10 | 33,77 | 30,12 | 45,64 | 423,54 | 448,43 | 511,64 |
| ab4 | 30,11 | 33,56 | 30,16 | 44,05 | 426,56 | 452,28 | 511,11 |

Geen enkel frame in deze vensters duurde langer dan 50 ms. De eerste
stadsmeting van het geheugen vindt plaats terwijl de voorbereiding nog
kan lopen. De PSS-waarden in stad en gevecht overlappen tussen de versies.
Hieruit volgt geen nauwkeurige schatting van de kosten van het lettertype.
De hoogste meting van ab1 lag bij het laden van de wereldscène. In de
andere drie proeven lag die na de menu's, bij het openen van de PvP-ruimte.
Er was geen extra meting van de opstartpiek.

## Controles en beperkingen

Alle vier de rapporten waren volledig. De strenge analyse gaf vier keer
code 2 voor `pssPeakMiB`, `drawMs` en `pvp.firstDraw`. De testlog bevat
waarschuwingen over een ongeldige UID, ontbrekende muziek en een ontbrekende
aanmelding. De vier Android-proeven bevatten geen scriptfouten.

De gerichte controles omvatten 75 Python-tests en Godot-tests voor het
geheugenbeleid, herhalingen, de chat, wilde gevechten, trainers en coöp.
De badgetest gebruikt nu de normale verversing van de tekstvelden, zodat
verwijderde badges uit de lijst verdwijnen. De proef bestrijkt drie
resoluties en vier schalen. De aanvullende 3D-proef op Vulkan Mobile
past na de wissel naar 3D het cachebeleid toe voordat de test zijn
lokale modellen registreert. Zonder die stap vielen de modellen weg
bij het opnieuw laden van de catalogus. Deze twee correcties betreffen
alleen de tests.

De normale 3D-route (`CHECK_SINGLE_MOVE=1`) slaagde. De uitgebreide
diagnose met meerdere effecten en annulering doorliep alle controles,
maar Godot meldde bij afsluiten twee resources die nog in gebruik waren
(`battle_state.gd` en `battle_hp_event_helper.gd`). Dezelfde proef met
dezelfde testcorrectie en de spelcode van `5d3b7712c` gaf dezelfde fout.
Twee seconden extra wachten na de annuleringen hielp niet. Dit verdient
apart onderzoek. De melding alleen bewijst geen oplopend geheugengebruik
tijdens het spelen. De lokale herhalingstest meldde daarnaast bij
afsluiten achtergebleven ObjectDB-instanties.

Een speler die meteen een gevecht start, kan minder winst merken. Ook de
taal en de getoonde namen bepalen welke tekens de game nog moet aanmaken.
De proef meet geen live gevecht, fysieke ARM-telefoon of sessie van 30
minuten. Meet bij een vervolg de PSS na het sluiten van elk afzonderlijk
menu om te achterhalen waar het proces boven 500 MiB komt.
